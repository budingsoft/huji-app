import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { mindSporeLite } from '@kit.MindSporeLiteKit';

/**
 * 图像前景分割服务(Stage 0 — 背景去除)
 *
 * 使用 ISNet-General-Use 模型(CMZImageSearch 的 rembg session 同款),
 * 把茶壶从杂乱背景中抠出来,显著提升下游 EmbeddingService 的信噪比。
 *
 * 模型来源:rembg 官方 isnet-general-use.onnx → MindSpore Lite 2.3.0 converter → .ms
 * 规格:
 * - 输入 shape:[1, 3, 1024, 1024] NCHW float32
 * - 归一化: mean=[0.485, 0.456, 0.406], std=[1.0, 1.0, 1.0] (ISNet 特殊归一化,不除 std)
 * - 输出 shape:[1, 1, 1024, 1024] 原始 logits(需要 min-max 归一化到 [0,1] 作为 mask)
 *
 * 若 rawfile/model/segmentation.ms 不存在或加载失败:
 * - isAvailable() 返回 false
 * - segmentImage() 返回原路径(无操作降级)
 * - 上游 EmbeddingService 依然能继续工作,只是会被背景污染
 */
export class SegmentationService {
  private static instance: SegmentationService | null = null;
  private model: mindSporeLite.Model | null = null;
  private loadAttempted: boolean = false;
  private loadSuccess: boolean = false;
  private static readonly MODEL_RAWFILE = 'model/segmentation.ms';
  private static readonly MODEL_CACHE_NAME = 'segmentation.ms';
  private static readonly INPUT_SIZE = 1024;
  private static readonly MEAN: number[] = [0.485, 0.456, 0.406];
  // ISNet 不除 std(std 值为 1.0),等同于只做 mean 减法
  // private static readonly STD: number[] = [1.0, 1.0, 1.0];

  static getInstance(): SegmentationService {
    if (!SegmentationService.instance) {
      SegmentationService.instance = new SegmentationService();
    }
    return SegmentationService.instance;
  }

  isAvailable(): boolean {
    return this.loadSuccess;
  }

  /** 从 rawfile 加载 isnet 分割模型 */
  async init(ctx: common.UIAbilityContext | common.Context): Promise<boolean> {
    if (this.loadAttempted) return this.loadSuccess;
    this.loadAttempted = true;

    try {
      const filesDir = (ctx as common.UIAbilityContext).filesDir
        || (ctx as common.Context).filesDir;
      const modelPath = `${filesDir}/${SegmentationService.MODEL_CACHE_NAME}`;

      if (!fs.accessSync(modelPath)) {
        const resourceManager = (ctx as common.UIAbilityContext).resourceManager
          || (ctx as common.Context).resourceManager;
        if (!resourceManager) return false;
        const modelBytes = await resourceManager.getRawFileContent(SegmentationService.MODEL_RAWFILE);
        const file = fs.openSync(modelPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
        fs.writeSync(file.fd, modelBytes.buffer);
        fs.closeSync(file);
      }

      const context: mindSporeLite.Context = {
        target: ['cpu'],
        cpu: { threadNum: 2, threadAffinityMode: 0 }
      };
      this.model = await mindSporeLite.loadModelFromFile(modelPath, context);
      this.loadSuccess = true;
      console.info('SegmentationService: isnet model loaded successfully');
      return true;
    } catch (e) {
      const msg = (e as Record<string, Object>)['message'] as string || '未知';
      console.warn(`SegmentationService: model unavailable. reason=${msg}`);
      this.loadSuccess = false;
      this.model = null;
      return false;
    }
  }

  /**
   * 对图片做前景分割,抠图后另存为一张 PNG(白色背景),返回新路径
   * 若服务不可用或分割失败,返回原路径(调用方无感知降级)
   */
  async segmentImage(imagePath: string): Promise<string> {
    if (!this.loadSuccess || !this.model) return imagePath;

    let srcSource: image.ImageSource | null = null;
    let srcPixelMap: image.PixelMap | null = null;
    let packer: image.ImagePacker | null = null;

    try {
      // 1. 解码原图(获取真实尺寸)
      srcSource = image.createImageSource(imagePath);
      if (!srcSource) return imagePath;
      const info = await srcSource.getImageInfo();
      const origW = info.size.width;
      const origH = info.size.height;

      // 2. 解码并缩放到 1024x1024(模型需要固定输入)
      const decodingOptions: image.DecodingOptions = {
        desiredSize: {
          width: SegmentationService.INPUT_SIZE,
          height: SegmentationService.INPUT_SIZE
        },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888
      };
      srcPixelMap = await srcSource.createPixelMap(decodingOptions);

      // 3. 读 pixels 到 buffer
      const hw = SegmentationService.INPUT_SIZE * SegmentationService.INPUT_SIZE;
      const pxBuffer = new ArrayBuffer(hw * 4);
      await srcPixelMap.readPixelsToBuffer(pxBuffer);
      const pixels = new Uint8Array(pxBuffer);

      // 4. 预处理: RGB → NCHW float32, ISNet 归一化
      const input = new Float32Array(1 * 3 * hw);
      const mean = SegmentationService.MEAN;
      for (let i = 0; i < hw; i++) {
        const r = pixels[i * 4] / 255.0;
        const g = pixels[i * 4 + 1] / 255.0;
        const b = pixels[i * 4 + 2] / 255.0;
        input[0 * hw + i] = r - mean[0];
        input[1 * hw + i] = g - mean[1];
        input[2 * hw + i] = b - mean[2];
      }

      // 5. 推理
      const inputs = this.model.getInputs();
      if (!inputs || inputs.length === 0) return imagePath;
      inputs[0].setData(input.buffer);
      const outputs: mindSporeLite.MSTensor[] = await this.model.predict(inputs);
      if (!outputs || outputs.length === 0) return imagePath;

      // 6. 读 mask,min-max 归一化到 [0,1]
      const maskBuf = outputs[0].getData();
      const maskRaw = new Float32Array(maskBuf);
      let mi = Number.POSITIVE_INFINITY;
      let ma = Number.NEGATIVE_INFINITY;
      for (let i = 0; i < hw; i++) {
        const v = maskRaw[i];
        if (v < mi) mi = v;
        if (v > ma) ma = v;
      }
      const range = ma - mi;
      const mask = new Float32Array(hw);
      if (range > 1e-6) {
        for (let i = 0; i < hw; i++) {
          mask[i] = (maskRaw[i] - mi) / range;
        }
      } else {
        // 分割失败(全部相同值),返回原图
        return imagePath;
      }

      // 7. 把 mask 应用到 1024x1024 缩放后的图上(白色背景合成)
      const outPixels = new Uint8Array(hw * 4);
      for (let i = 0; i < hw; i++) {
        const alpha = mask[i];  // 0-1
        const invA = 1 - alpha;
        outPixels[i * 4]     = Math.round(pixels[i * 4] * alpha + 255 * invA);     // R
        outPixels[i * 4 + 1] = Math.round(pixels[i * 4 + 1] * alpha + 255 * invA); // G
        outPixels[i * 4 + 2] = Math.round(pixels[i * 4 + 2] * alpha + 255 * invA); // B
        outPixels[i * 4 + 3] = 255;                                                  // A (不透明)
      }

      // 8. 创建新 PixelMap 并编码为 PNG 保存
      const createOpts: image.InitializationOptions = {
        size: { width: SegmentationService.INPUT_SIZE, height: SegmentationService.INPUT_SIZE },
        pixelFormat: image.PixelMapFormat.RGBA_8888,
        editable: true,
        alphaType: image.AlphaType.OPAQUE
      };
      const outPixelMap = await image.createPixelMap(outPixels.buffer, createOpts);

      packer = image.createImagePacker();
      const packOpts: image.PackingOption = { format: 'image/jpeg', quality: 92 };
      const outBuffer = await packer.packing(outPixelMap, packOpts);

      // 9. 写到沙箱 tempDir,路径基于原路径派生
      const ctx = getContext(this) as common.UIAbilityContext;
      const tempDir = `${ctx.tempDir}/seg`;
      try { fs.mkdirSync(tempDir, true); } catch (_) {}
      const baseName = imagePath.substring(imagePath.lastIndexOf('/') + 1).replace(/\.[^.]+$/, '');
      const outPath = `${tempDir}/${baseName}_seg_${Date.now()}.jpg`;
      const outFile = fs.openSync(outPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
      fs.writeSync(outFile.fd, outBuffer);
      fs.closeSync(outFile);
      outPixelMap.release();

      // 屏蔽 unused var 警告
      void origW;
      void origH;

      return 'file://' + outPath;
    } catch (e) {
      const msg = (e as Record<string, Object>)['message'] as string || '未知';
      console.error(`SegmentationService.segmentImage error: ${msg}`);
      return imagePath;
    } finally {
      try { if (srcPixelMap) srcPixelMap.release(); } catch (_) {}
      try { if (srcSource) srcSource.release(); } catch (_) {}
      try { if (packer) packer.release(); } catch (_) {}
    }
  }

  async release(): Promise<void> {
    if (this.model) {
      this.model = null;
    }
    this.loadSuccess = false;
    this.loadAttempted = false;
  }
}
