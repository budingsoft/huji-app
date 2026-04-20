/**
 * 包浆延时视频导出服务
 *
 * 1. exportFramesToGallery — JPEG 序列导出到系统相册
 * 2. exportToMp4 — Native C++ VideoEncoder(H.264) + AVMuxer → MP4
 */
import { common, abilityAccessCtrl, Permissions, Want, wantConstant } from '@kit.AbilityKit';
import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { drawing, common2D } from '@kit.ArkGraphics2D';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import videoEncoder from 'libvideoencoder.so';
import { EncodeResult } from 'libvideoencoder.so';
import { PotRecord } from '../model/Record';
import { Pot } from '../model/Pot';
import { HuJiUtils } from '../common/Utils';

const TAG = 'HuJi.VideoExport';
const DOMAIN = 0x0004;

export interface ExportProgress {
  current: number;
  total: number;
  message: string;
}

export class VideoExportService {

  /** 运行时申请相册读写权限 */
  static async requestMediaPermissions(ctx: common.UIAbilityContext): Promise<boolean> {
    const permissions: Permissions[] = [
      'ohos.permission.WRITE_IMAGEVIDEO',
      'ohos.permission.READ_IMAGEVIDEO'
    ];
    const atManager = abilityAccessCtrl.createAtManager();
    try {
      const result = await atManager.requestPermissionsFromUser(ctx, permissions);
      return result.authResults.every((r: number) => r === 0);
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'permission request failed: ' + JSON.stringify(e));
      return false;
    }
  }

  /**
   * 把所有打卡照片导出到系统相册
   * @returns 成功导出的张数
   */
  static async exportFramesToGallery(
    ctx: common.UIAbilityContext,
    pot: Pot,
    records: PotRecord[],
    onProgress?: (p: ExportProgress) => void
  ): Promise<number> {
    if (!records || records.length === 0) return 0;

    const granted = await VideoExportService.requestMediaPermissions(ctx);
    if (!granted) {
      throw new Error('需要相册访问权限才能导出，请在设置中授权');
    }

    const helper = photoAccessHelper.getPhotoAccessHelper(ctx);
    let success = 0;

    for (let i = 0; i < records.length; i++) {
      const rec = records[i];
      onProgress?.({ current: i + 1, total: records.length, message: `导出第 ${i + 1} 张` });

      try {
        let pixelMap: image.PixelMap | null = null;
        if (rec.imagePath) {
          const path = rec.imagePath.startsWith('file://') ? rec.imagePath.substring(7) : rec.imagePath;
          if (fs.accessSync(path)) {
            const file = await fs.open(path, fs.OpenMode.READ_ONLY);
            const src = image.createImageSource(file.fd);
            pixelMap = await src.createPixelMap();
            await fs.close(file);
            src.release();
          }
        }
        if (!pixelMap) continue;

        const packer = image.createImagePacker();
        const opts: image.PackingOption = { format: 'image/jpeg', quality: 92 };
        const buffer = await packer.packing(pixelMap, opts);
        packer.release();
        pixelMap.release();

        const uri = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, 'jpg', {
          subtype: photoAccessHelper.PhotoSubtype.DEFAULT
        });
        const writeFile = await fs.open(uri, fs.OpenMode.WRITE_ONLY);
        await fs.write(writeFile.fd, buffer);
        await fs.close(writeFile);
        success++;
      } catch (e) {
        const err = e as Error;
        hilog.warn(DOMAIN, TAG, `frame ${i} failed: ${err.message}`);
      }
    }
    return success;
  }

  /**
   * 预渲染帧：加载图片 → center-crop → 绘制文字水印 → 保存临时 JPEG
   */
  static async prepareFramesWithOverlay(
    ctx: common.UIAbilityContext,
    pot: Pot,
    records: PotRecord[],
    width: number,
    height: number,
    onProgress?: (p: ExportProgress) => void
  ): Promise<string[]> {
    const tempPaths: string[] = [];
    const total = records.length;

    for (let i = 0; i < records.length; i++) {
      const rec = records[i];
      if (!rec.imagePath) continue;

      const path = rec.imagePath.startsWith('file://') ? rec.imagePath.substring(7) : rec.imagePath;
      if (!fs.accessSync(path)) continue;

      onProgress?.({ current: i + 1, total, message: `准备第 ${i + 1}/${total} 帧...` });

      try {
        // 加载图片为可编辑的 PixelMap
        const file = await fs.open(path, fs.OpenMode.READ_ONLY);
        const src = image.createImageSource(file.fd);
        const decodingOpts: image.DecodingOptions = {
          editable: true,
          desiredPixelFormat: image.PixelMapFormat.RGBA_8888
        };
        const pixelMap = await src.createPixelMap(decodingOpts);
        await fs.close(file);
        src.release();

        // Center-crop 到目标宽高比
        const info = await pixelMap.getImageInfo();
        const srcW = info.size.width;
        const srcH = info.size.height;
        const targetRatio = width / height;
        const srcRatio = srcW / srcH;

        if (srcRatio > targetRatio + 0.01) {
          // 源图更宽：裁两边
          const cropW = Math.floor(srcH * targetRatio);
          const cropX = Math.floor((srcW - cropW) / 2);
          await pixelMap.crop({ x: cropX, y: 0, size: { width: cropW, height: srcH } });
        } else if (srcRatio < targetRatio - 0.01) {
          // 源图更高：裁上下
          const cropH = Math.floor(srcW / targetRatio);
          const cropY = Math.floor((srcH - cropH) / 2);
          await pixelMap.crop({ x: 0, y: cropY, size: { width: srcW, height: cropH } });
        }

        // 缩放到目标分辨率
        const croppedInfo = await pixelMap.getImageInfo();
        const scaleX = width / croppedInfo.size.width;
        const scaleY = height / croppedInfo.size.height;
        await pixelMap.scale(scaleX, scaleY);

        // 在 PixelMap 上绘制文字水印
        VideoExportService.drawOverlay(pixelMap, width, height, pot, rec, i, total);

        // 保存为临时 JPEG
        const packer = image.createImagePacker();
        const buffer = await packer.packing(pixelMap, { format: 'image/jpeg', quality: 95 });
        packer.release();
        pixelMap.release();

        const tempPath = `${ctx.cacheDir}/frame_overlay_${i}.jpg`;
        const outFile = await fs.open(tempPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
        await fs.write(outFile.fd, buffer);
        await fs.close(outFile);
        tempPaths.push(tempPath);
      } catch (e) {
        const err = e as Error;
        hilog.warn(DOMAIN, TAG, `prepareFrame ${i} failed: ${err.message}`);
      }
    }
    return tempPaths;
  }

  /** 在 PixelMap 上绘制日期水印 + 笔记/用茶 + 壶名 + 品牌 */
  private static drawOverlay(
    pixelMap: image.PixelMap,
    w: number, h: number,
    pot: Pot,
    rec: PotRecord,
    index: number,
    total: number
  ): void {
    const canvas = new drawing.Canvas(pixelMap);

    // 判断是否有额外内容（笔记/用茶）决定卡片高度
    const hasTea = rec.tea.length > 0;
    const hasNote = rec.note.length > 0;
    const extraLines = (hasTea ? 1 : 0) + (hasNote ? 1 : 0);
    const cardHeight = 92 + extraLines * 26;
    const maskHeight = cardHeight + 32;

    // ── 底部半透明遮罩 ──
    const maskBrush = new drawing.Brush();
    const maskColor: common2D.Color = { alpha: 100, red: 0, green: 0, blue: 0 };
    maskBrush.setColor(maskColor);
    canvas.attachBrush(maskBrush);
    canvas.drawRect(0, h - maskHeight, w, h);
    canvas.detachBrush();

    // ── 左下：日期卡片 ──
    const cardBrush = new drawing.Brush();
    const cardColor: common2D.Color = { alpha: 140, red: 0, green: 0, blue: 0 };
    cardBrush.setColor(cardColor);
    canvas.attachBrush(cardBrush);
    const cardRight = hasNote ? 380 : 270;
    const cardRect: common2D.Rect = { left: 16, top: h - cardHeight - 16, right: cardRight, bottom: h - 16 };
    const roundRect = new drawing.RoundRect(cardRect, 12, 12);
    canvas.drawRoundRect(roundRect);
    canvas.detachBrush();

    let textY = h - cardHeight;

    // 日期文字（粗体白色）
    const dateFont = new drawing.Font();
    dateFont.setSize(34);
    dateFont.enableEmbolden(true);
    const dateBrush = new drawing.Brush();
    const dateColor: common2D.Color = { alpha: 242, red: 255, green: 255, blue: 255 };
    dateBrush.setColor(dateColor);
    canvas.attachBrush(dateBrush);
    const dateStr = HuJiUtils.formatDateDot(rec.createdAt);
    const dateBlob = drawing.TextBlob.makeFromString(dateStr, dateFont, drawing.TextEncoding.TEXT_ENCODING_UTF8);
    canvas.drawTextBlob(dateBlob, 32, textY);
    canvas.detachBrush();
    textY += 30;

    // 天数 + 用茶（同一行）
    const dayFont = new drawing.Font();
    dayFont.setSize(22);
    const dayBrush = new drawing.Brush();
    const dayColor: common2D.Color = { alpha: 178, red: 255, green: 255, blue: 255 };
    dayBrush.setColor(dayColor);
    canvas.attachBrush(dayBrush);
    const dayStr = `第 ${index + 1} / ${total} 天` + (hasTea ? `  ·  ${rec.tea}` : '');
    const dayBlob = drawing.TextBlob.makeFromString(dayStr, dayFont, drawing.TextEncoding.TEXT_ENCODING_UTF8);
    canvas.drawTextBlob(dayBlob, 32, textY);
    canvas.detachBrush();
    textY += 26;

    // 笔记摘要（截取前 18 字）
    if (hasNote) {
      const noteFont = new drawing.Font();
      noteFont.setSize(18);
      const noteBrush = new drawing.Brush();
      const noteColor: common2D.Color = { alpha: 140, red: 255, green: 255, blue: 255 };
      noteBrush.setColor(noteColor);
      canvas.attachBrush(noteBrush);
      const noteStr = rec.note.length > 18 ? rec.note.substring(0, 18) + '...' : rec.note;
      const noteBlob = drawing.TextBlob.makeFromString(noteStr, noteFont, drawing.TextEncoding.TEXT_ENCODING_UTF8);
      canvas.drawTextBlob(noteBlob, 32, textY);
      canvas.detachBrush();
    }

    // ── 右下：壶名 + 品牌 ──
    const nameFont = new drawing.Font();
    nameFont.setSize(24);
    nameFont.enableEmbolden(true);
    const nameBrush = new drawing.Brush();
    const nameColor: common2D.Color = { alpha: 204, red: 255, green: 255, blue: 255 };
    nameBrush.setColor(nameColor);
    canvas.attachBrush(nameBrush);
    const potInfo = pot.shape && pot.clay ? `${pot.name} · ${pot.shape} · ${pot.clay}` : pot.name;
    const nameBlob = drawing.TextBlob.makeFromString(potInfo, nameFont, drawing.TextEncoding.TEXT_ENCODING_UTF8);
    const nameWidth = nameFont.measureText(potInfo, drawing.TextEncoding.TEXT_ENCODING_UTF8);
    canvas.drawTextBlob(nameBlob, w - nameWidth - 24, h - 52);
    canvas.detachBrush();

    // 品牌水印（烫金色）
    const wmFont = new drawing.Font();
    wmFont.setSize(16);
    const wmBrush = new drawing.Brush();
    const wmColor: common2D.Color = { alpha: 128, red: 212, green: 175, blue: 122 };
    wmBrush.setColor(wmColor);
    canvas.attachBrush(wmBrush);
    const wmStr = '壶记 · HuJi';
    const wmBlob = drawing.TextBlob.makeFromString(wmStr, wmFont, drawing.TextEncoding.TEXT_ENCODING_UTF8);
    const wmWidth = wmFont.measureText(wmStr, drawing.TextEncoding.TEXT_ENCODING_UTF8);
    canvas.drawTextBlob(wmBlob, w - wmWidth - 24, h - 26);
    canvas.detachBrush();
  }

  /**
   * 导出 MP4 视频 — 预渲染帧（文字水印）+ Native C++ 编码
   */
  static async exportToMp4(
    ctx: common.UIAbilityContext,
    pot: Pot,
    records: PotRecord[],
    onProgress?: (p: ExportProgress) => void,
    bgmKey: string = 'default'
  ): Promise<string> {
    if (!records || records.length === 0) {
      throw new Error('没有可导出的照片');
    }

    const videoW = 720;
    const videoH = 720;

    // Phase 1: 预渲染帧（center-crop + 文字水印）
    onProgress?.({ current: 0, total: records.length, message: '准备帧...' });
    const preparedPaths = await VideoExportService.prepareFramesWithOverlay(
      ctx, pot, records, videoW, videoH, onProgress
    );

    if (preparedPaths.length === 0) {
      throw new Error('没有有效的照片可以导出');
    }

    // Phase 2: 准备 BGM（根据选择决定是否加载）
    let bgmPath = '';
    if (bgmKey !== 'none') {
      try {
        const rawfileName = bgmKey === 'default' ? 'bgm/default.aac' : bgmKey;
        const resManager = ctx.resourceManager;
        const bgmData = await resManager.getRawFileContent(rawfileName);
        if (bgmData && bgmData.byteLength > 0) {
          bgmPath = `${ctx.cacheDir}/bgm_temp.aac`;
          const bgmFile = await fs.open(bgmPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
          await fs.write(bgmFile.fd, bgmData.buffer);
          await fs.close(bgmFile);
          hilog.info(DOMAIN, TAG, 'BGM prepared: %{public}d bytes', bgmData.byteLength);
        }
      } catch (_e) {
        hilog.info(DOMAIN, TAG, 'No BGM file, proceeding without audio');
      }
    }

    // Phase 3: 调用 Native C++ 编码器（Ken Burns + 交叉淡入 + BGM）
    const safeName = pot.name.replace(/[\\/:*?"<>|]/g, '_');
    const outputPath = `${ctx.cacheDir}/${safeName}_timelapse_${Date.now()}.mp4`;

    onProgress?.({ current: 0, total: preparedPaths.length, message: '开始编码视频...' });

    const result: EncodeResult = await videoEncoder.encodeVideo(
      {
        imagePaths: preparedPaths,
        outputPath: outputPath,
        width: videoW,
        height: videoH,
        fps: 30,
        bitrate: 3000000,
        framesPerImage: 45,
        bgmPath: bgmPath,
        crossFadeFrames: 8
      },
      (current: number, total: number) => {
        onProgress?.({
          current: current,
          total: total,
          message: `编码第 ${current}/${total} 张图片...`
        });
      }
    );

    // Phase 4: 保存第一帧作为缩略图（≤20KB），然后清理临时帧
    const thumbPath = `${ctx.filesDir}/share_thumb.jpg`;
    try {
      if (preparedPaths.length > 0 && fs.accessSync(preparedPaths[0])) {
        const thumbFile = await fs.open(preparedPaths[0], fs.OpenMode.READ_ONLY);
        const thumbSrc = image.createImageSource(thumbFile.fd);
        const thumbPix = await thumbSrc.createPixelMap({ editable: true });
        await fs.close(thumbFile);
        thumbSrc.release();
        // 缩放到 200x200 保证足够小
        const thumbInfo = await thumbPix.getImageInfo();
        const thumbSc = 200 / Math.max(thumbInfo.size.width, thumbInfo.size.height);
        if (thumbSc < 1) await thumbPix.scale(thumbSc, thumbSc);
        // 渐进压缩到 ≤20KB
        const packer = image.createImagePacker();
        let quality = 60;
        let thumbBuf: ArrayBuffer = await packer.packing(thumbPix, { format: 'image/jpeg', quality });
        while (thumbBuf.byteLength > 20 * 1024 && quality > 10) {
          quality -= 10;
          thumbBuf = await packer.packing(thumbPix, { format: 'image/jpeg', quality });
        }
        packer.release();
        thumbPix.release();
        if (fs.accessSync(thumbPath)) fs.unlinkSync(thumbPath);
        const tf = await fs.open(thumbPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
        await fs.write(tf.fd, thumbBuf);
        await fs.close(tf);
        hilog.info(DOMAIN, TAG, 'Thumbnail saved: %{public}d bytes, quality=%{public}d', thumbBuf.byteLength, quality);
      }
    } catch (_te) {
      hilog.warn(DOMAIN, TAG, 'Thumbnail generation failed (non-fatal)');
    }

    for (const p of preparedPaths) {
      try { fs.unlinkSync(p); } catch (_e) { /* ignore */ }
    }

    if (!result.success) {
      throw new Error(result.errorMessage || '视频编码失败');
    }

    // Phase 5: faststart — 用 Native C++ 把 moov atom 移到文件开头
    onProgress?.({ current: 0, total: 1, message: '优化视频格式...' });
    try {
      videoEncoder.applyFastStart(result.outputPath);
      hilog.info(DOMAIN, TAG, 'FastStart applied via native');
    } catch (fsErr) {
      const fse = fsErr as Error;
      hilog.warn(DOMAIN, TAG, 'FastStart failed (non-fatal): %{public}s', fse.message);
    }

    // Phase 6: 保存到系统相册，返回相册 URI（用于分享）
    let galleryUri = '';
    try {
      galleryUri = await VideoExportService.saveVideoToGallery(ctx, result.outputPath);
      hilog.info(0x0001, 'HuJi.VideoExport', 'Saved to gallery: %{public}s', galleryUri);
    } catch (saveErr) {
      const se = saveErr as Error;
      hilog.warn(0x0001, 'HuJi.VideoExport', 'Save to gallery failed: %{public}s', se.message);
    }

    // 返回格式："galleryUri|cachePath" 或仅 "cachePath"
    return galleryUri ? `${galleryUri}|${result.outputPath}` : result.outputPath;
  }

  /**
   * FastStart: 把 MP4 的 moov atom 移到 mdat 前面
   * 微信/朋友圈等应用需要 moov 在前才能正确预览和播放视频
   */
  static async applyFastStart(mp4Path: string): Promise<void> {
    const srcFile = await fs.open(mp4Path, fs.OpenMode.READ_ONLY);
    const stat = await fs.stat(mp4Path);
    const fileSize = stat.size;

    // 读取整个文件到 ArrayBuffer
    const buf = new ArrayBuffer(fileSize);
    await fs.read(srcFile.fd, buf);
    await fs.close(srcFile);

    const view = new DataView(buf);

    // 扫描顶层 atom，找 moov 和 mdat
    let moovOffset = -1, moovSize = 0;
    let mdatOffset = -1, mdatSize = 0;
    let pos = 0;
    while (pos < fileSize - 8) {
      const atomSize = view.getUint32(pos);
      const a = view.getUint8(pos + 4);
      const b = view.getUint8(pos + 5);
      const c = view.getUint8(pos + 6);
      const d = view.getUint8(pos + 7);
      const name = String.fromCharCode(a, b, c, d);
      if (name === 'moov') { moovOffset = pos; moovSize = atomSize; }
      if (name === 'mdat') { mdatOffset = pos; mdatSize = atomSize; }
      if (atomSize < 8) break;
      pos += atomSize;
    }

    // 如果 moov 已经在 mdat 前面，不需要处理
    if (moovOffset < 0 || mdatOffset < 0 || moovOffset < mdatOffset) {
      hilog.info(DOMAIN, TAG, 'FastStart: moov already before mdat, skip');
      return;
    }

    hilog.info(DOMAIN, TAG, 'FastStart: moov@%{public}d(%{public}d) mdat@%{public}d(%{public}d)',
      moovOffset, moovSize, mdatOffset, mdatSize);

    // 读取各部分
    const headerEnd = mdatOffset; // ftyp + free 等在 mdat 之前的内容
    const header = new Uint8Array(buf, 0, headerEnd);
    const moovData = new Uint8Array(buf, moovOffset, moovSize);
    const mdatData = new Uint8Array(buf, mdatOffset, moovOffset - mdatOffset); // mdat 到 moov 之间

    // moov 中的 chunk offset 需要调整（加上 moovSize 的偏移）
    // 简化处理：修改 moov 中所有 stco/co64 的偏移值
    const moovBuf = new ArrayBuffer(moovSize);
    const moovArr = new Uint8Array(moovBuf);
    moovArr.set(moovData);
    const moovView = new DataView(moovBuf);
    VideoExportService.fixChunkOffsets(moovView, 0, moovSize, moovSize);

    // 重新写入：header + moov(fixed) + mdat...
    const outFile = await fs.open(mp4Path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    await fs.write(outFile.fd, buf.slice(0, headerEnd));
    await fs.write(outFile.fd, moovBuf);
    await fs.write(outFile.fd, buf.slice(mdatOffset, moovOffset));
    await fs.close(outFile);
  }

  /** 递归扫描 moov 内部，找到 stco/co64 并调整偏移 */
  private static fixChunkOffsets(view: DataView, start: number, end: number, delta: number): void {
    let pos = start + 8; // 跳过 moov 自身的 size+type
    while (pos < end - 8) {
      const atomSize = view.getUint32(pos);
      if (atomSize < 8 || pos + atomSize > end) break;
      const a = view.getUint8(pos + 4);
      const b = view.getUint8(pos + 5);
      const c = view.getUint8(pos + 6);
      const d = view.getUint8(pos + 7);
      const name = String.fromCharCode(a, b, c, d);

      if (name === 'stco') {
        // stco: version(1) + flags(3) + entry_count(4) + offsets(4 each)
        const entryCount = view.getUint32(pos + 12);
        for (let i = 0; i < entryCount; i++) {
          const off = pos + 16 + i * 4;
          if (off + 4 <= end) {
            view.setUint32(off, view.getUint32(off) + delta);
          }
        }
      } else if (name === 'co64') {
        // co64: version(1) + flags(3) + entry_count(4) + offsets(8 each)
        const entryCount = view.getUint32(pos + 12);
        for (let i = 0; i < entryCount; i++) {
          const off = pos + 16 + i * 8;
          if (off + 8 <= end) {
            // 简化：只处理低 32 位（文件 < 4GB）
            const hi = view.getUint32(off);
            const lo = view.getUint32(off + 4);
            const newVal = lo + delta;
            view.setUint32(off, hi);
            view.setUint32(off + 4, newVal);
          }
        }
      } else if (name === 'trak' || name === 'mdia' || name === 'minf' || name === 'stbl') {
        // 递归进入容器 atom
        VideoExportService.fixChunkOffsets(view, pos, pos + atomSize, delta);
      }
      pos += atomSize;
    }
  }

  /** 把沙箱里的 MP4 文件保存到系统相册，返回相册 asset URI */
  static async saveVideoToGallery(ctx: common.UIAbilityContext, mp4Path: string): Promise<string> {
    const granted = await VideoExportService.requestMediaPermissions(ctx);
    if (!granted) return '';

    const helper = photoAccessHelper.getPhotoAccessHelper(ctx);
    const assetUri = await helper.createAsset(photoAccessHelper.PhotoType.VIDEO, 'mp4', {
      subtype: photoAccessHelper.PhotoSubtype.DEFAULT
    });
    hilog.info(DOMAIN, TAG, 'Gallery createAsset URI: %{public}s', assetUri);
    const srcFile = await fs.open(mp4Path, fs.OpenMode.READ_ONLY);
    const dstFile = await fs.open(assetUri, fs.OpenMode.WRITE_ONLY);
    await fs.copyFile(srcFile.fd, dstFile.fd);
    await fs.close(srcFile);
    await fs.close(dstFile);
    hilog.info(DOMAIN, TAG, 'Gallery video saved, URI: %{public}s', assetUri);
    return assetUri;
  }

  /**
   * 系统分享面板 — 拉起微信/朋友圈等应用
   *
   * 沙箱文件先复制到 cacheDir（跨应用可读），
   * 通过 fileUri 生成标准 URI，
   * 用 Want 拉起系统分享面板。
   */
  /**
   * 系统分享面板 — 通过 Share Kit 拉起系统分享（支持微信/朋友圈等）
   */
  static async shareFile(ctx: common.UIAbilityContext, filePath: string, mimeType: string = 'image/jpeg'): Promise<void> {
    try {
      // 确保文件在 cache 目录（跨应用可读）
      const fileName = filePath.substring(filePath.lastIndexOf('/') + 1);
      let sharePath = filePath;
      if (!filePath.includes('/cache/') && !filePath.startsWith('file://media/')) {
        const cachePath = `${ctx.cacheDir}/${fileName}`;
        if (filePath !== cachePath) {
          if (fs.accessSync(cachePath)) fs.unlinkSync(cachePath);
          const srcFile = await fs.open(filePath, fs.OpenMode.READ_ONLY);
          const dstFile = await fs.open(cachePath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE);
          await fs.copyFile(srcFile.fd, dstFile.fd);
          await fs.close(srcFile);
          await fs.close(dstFile);
        }
        sharePath = cachePath;
      }

      const shareUri = filePath.startsWith('file://') ? filePath : fileUri.getUriFromPath(sharePath);

      // 根据 mimeType 选择 UTD 类型（官方文档推荐用字符串）
      const utdType = mimeType.startsWith('video') ? 'general.video' : 'general.image';

      // Share Kit 系统分享面板
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: utdType,
        uri: shareUri,
        title: '壶记 · 包浆延时',
        description: '紫砂壶包浆延时视频'
      });
      const controller = new systemShare.ShareController(shareData);
      controller.show(ctx, {
        previewMode: systemShare.SharePreviewMode.DEFAULT,
        selectionMode: systemShare.SelectionMode.SINGLE
      });
    } catch (e) {
      const err = e as Error;
      hilog.warn(DOMAIN, TAG, 'share failed: ' + err.message);
      throw new Error('分享失败: ' + err.message);
    }
  }

  /**
   * 分享系统相册中的视频 — 直接使用 photoAccessHelper 的 URI
   * 微信等应用可以通过媒体库权限读取该文件
   */
  /**
   * 分享视频 — 用缓存 mp4 文件的 file:// URI + 字符串 UTD 'general.video'
   * 官方文档：utd 用字符串而非枚举，uri 用 file:// 完整路径
   */
  /**
   * 分享视频 — 用 Want + FLAG_AUTH_READ_URI_PERMISSION 授权沙箱文件给目标应用
   * Share Kit 无法正确授权沙箱文件，所以用 Want 方式 + 读权限 flag
   */
  static async shareGalleryVideo(ctx: common.UIAbilityContext, videoPath: string): Promise<void> {
    try {
      // 把文件放到 filesDir（el2/base/files）才能被其他应用通过 URI 读取
      const fileName = 'huji_share_video.mp4';
      const sharePath = `${ctx.filesDir}/${fileName}`;

      const srcPath = videoPath.startsWith('file://') ? videoPath.substring(7) : videoPath;

      if (srcPath !== sharePath) {
        if (fs.accessSync(sharePath)) fs.unlinkSync(sharePath);
        const src = await fs.open(srcPath, fs.OpenMode.READ_ONLY);
        const dst = await fs.open(sharePath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
        await fs.copyFile(src.fd, dst.fd);
        await fs.close(src);
        await fs.close(dst);
      }

      const videoUri = fileUri.getUriFromPath(sharePath);
      hilog.info(DOMAIN, TAG, 'shareVideo filesDir uri: %{public}s', videoUri);

      // 读取预生成的缩略图（≤20KB）
      let thumbUri = '';
      let thumbData: Uint8Array | undefined = undefined;
      const thumbPath = `${ctx.filesDir}/share_thumb.jpg`;
      try {
        if (fs.accessSync(thumbPath)) {
          // 读取为 Uint8Array
          const thumbFile = await fs.open(thumbPath, fs.OpenMode.READ_ONLY);
          const thumbStat = await fs.stat(thumbPath);
          const buf = new ArrayBuffer(thumbStat.size);
          await fs.read(thumbFile.fd, buf);
          await fs.close(thumbFile);
          thumbData = new Uint8Array(buf);
          thumbUri = fileUri.getUriFromPath(thumbPath);
          hilog.info(DOMAIN, TAG, 'Thumbnail loaded: %{public}d bytes, uri: %{public}s', thumbData.byteLength, thumbUri);
        }
      } catch (_te) { /* 缩略图读取失败不影响分享 */ }

      // Share Kit — title 带 .mp4，thumbnail + thumbnailUri 双保险
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: 'general.video',
        uri: videoUri,
        title: '壶记_包浆延时.mp4',
        description: '紫砂壶包浆延时视频',
        thumbnail: thumbData,
        thumbnailUri: thumbUri || undefined
      });
      const controller = new systemShare.ShareController(shareData);
      controller.show(ctx, {
        previewMode: systemShare.SharePreviewMode.DETAIL,
        selectionMode: systemShare.SelectionMode.SINGLE
      });
    } catch (e) {
      const err = e as Error;
      hilog.warn(DOMAIN, TAG, 'shareVideo via Want failed: %{public}s', err.message);
      throw new Error('分享失败: ' + err.message);
    }
  }

  /**
   * 批量分享多张照片
   * 适合把整个包浆延时影集一次性发到微信
   */
  static async shareMultipleImages(
    ctx: common.UIAbilityContext,
    pot: Pot,
    records: PotRecord[]
  ): Promise<void> {
    // 收集有效照片并复制到 cache
    const uris: string[] = [];
    const safeName = pot.name.replace(/[\\/:*?"<>|]/g, '_');

    for (let i = 0; i < records.length; i++) {
      const rec = records[i];
      if (!rec.imagePath) continue;
      const path = rec.imagePath.startsWith('file://') ? rec.imagePath.substring(7) : rec.imagePath;
      if (!fs.accessSync(path)) continue;

      const cachePath = `${ctx.cacheDir}/${safeName}_${i + 1}.jpg`;
      const srcFile = await fs.open(path, fs.OpenMode.READ_ONLY);
      const dstFile = await fs.open(cachePath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE);
      await fs.copyFile(srcFile.fd, dstFile.fd);
      await fs.close(srcFile);
      await fs.close(dstFile);
      uris.push(fileUri.getUriFromPath(cachePath));
    }

    if (uris.length === 0) {
      throw new Error('没有可分享的照片');
    }

    // 使用 Share Kit 批量分享
    const shareData: systemShare.SharedData = new systemShare.SharedData({
      utd: 'general.image',
      uri: uris[0],
      title: `${pot.name} · 包浆延时`
    });
    for (let i = 1; i < uris.length; i++) {
      shareData.addRecord({ utd: 'general.image', uri: uris[i] });
    }
    const controller = new systemShare.ShareController(shareData);
    controller.show(ctx, {
      previewMode: systemShare.SharePreviewMode.DEFAULT,
      selectionMode: systemShare.SelectionMode.SINGLE
    });
  }
}
