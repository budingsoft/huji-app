import { image } from '@kit.ImageKit';
import { Pot, PotEmbedding } from '../model/Pot';
import { EmbeddingService } from './EmbeddingService';
import { SealFingerprintNative, SealDescriptor, SealMatchResult } from './SealFingerprintNative';

/** 匹配结果 */
export class MatchResult {
  pot: Pot;
  distance: number = 64;      // 汉明距离 0-64 (Stage 1 dHash,仅供参考)
  similarity: number = 0;     // 最终相似度百分比 0-100
  matchedAngle: string = '';  // 命中哪张角度照片
  stage: string = 'dhash';    // 'dhash' 粗筛结果 / 'embedding' 精匹配结果

  constructor(
    pot: Pot,
    distance: number,
    similarity: number,
    matchedAngle: string,
    stage: string = 'dhash'
  ) {
    this.pot = pot;
    this.distance = distance;
    this.similarity = similarity;
    this.matchedAngle = matchedAngle;
    this.stage = stage;
  }
}

/** 内部：候选指纹 */
class FpCandidate {
  hash: string;
  angle: string;

  constructor(hash: string, angle: string) {
    this.hash = hash;
    this.angle = angle;
  }
}

/**
 * 壶指纹服务（单例）
 *
 * 基于 dHash（差值哈希）实现图像指纹：
 * 1. 缩放到 9x8 灰度
 * 2. 相邻像素比较得到 64 位二进制
 * 3. 转为 16 位十六进制字符串
 * 4. 匹配时计算汉明距离（差异位数）
 *
 * 特点：
 * - 本地计算，毫秒级
 * - 对微小旋转、亮度变化不敏感
 * - 对壶身颗粒、底款纹理等"数字指纹"有较高区分度
 */
export class FingerprintService {
  private static instance: FingerprintService | null = null;

  static getInstance(): FingerprintService {
    if (!FingerprintService.instance) {
      FingerprintService.instance = new FingerprintService();
    }
    return FingerprintService.instance;
  }

  /**
   * 提取图像指纹（dHash）
   * @param imagePath 本地图片路径（file:// 或绝对路径）
   * @returns 16 字符十六进制哈希（代表 64 位）
   */
  async extractHash(imagePath: string): Promise<string> {
    let imageSource: image.ImageSource | null = null;
    let pixelMap: image.PixelMap | null = null;
    try {
      imageSource = image.createImageSource(imagePath);
      if (!imageSource) return '';

      // 缩放到 9x8（dHash 需要 9 列 8 行以便相邻像素比较）
      const decodingOptions: image.DecodingOptions = {
        desiredSize: { width: 9, height: 8 },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
      };
      pixelMap = await imageSource.createPixelMap(decodingOptions);

      // 读取像素
      const bufferSize = 9 * 8 * 4;
      const buffer = new ArrayBuffer(bufferSize);
      await pixelMap.readPixelsToBuffer(buffer);
      const pixels = new Uint8Array(buffer);

      // 灰度化
      const gray: number[] = new Array(9 * 8);
      for (let i = 0; i < 9 * 8; i++) {
        const r = pixels[i * 4];
        const g = pixels[i * 4 + 1];
        const b = pixels[i * 4 + 2];
        gray[i] = 0.299 * r + 0.587 * g + 0.114 * b;
      }

      // 相邻像素比较（dHash）：同一行 x 位置和 x+1 位置
      let bits = '';
      for (let y = 0; y < 8; y++) {
        for (let x = 0; x < 8; x++) {
          const left = gray[y * 9 + x];
          const right = gray[y * 9 + x + 1];
          bits += left > right ? '1' : '0';
        }
      }

      // 转十六进制
      let hex = '';
      for (let i = 0; i < 64; i += 4) {
        hex += parseInt(bits.substring(i, i + 4), 2).toString(16);
      }
      return hex;
    } catch (e) {
      console.error('FingerprintService.extractHash error:', JSON.stringify(e));
      return '';
    } finally {
      try { if (pixelMap) pixelMap.release(); } catch (_) {}
      try { if (imageSource) imageSource.release(); } catch (_) {}
    }
  }

  /**
   * 计算两个指纹的汉明距离（不同的位数，0-64）
   * 距离越小越相似：
   *   0-5   几乎确定同一把壶
   *   6-15  可能是同一把（光照/角度差异）
   *   16+   不是同一把
   */
  hammingDistance(hash1: string, hash2: string): number {
    if (!hash1 || !hash2 || hash1.length !== hash2.length) return 64;
    let dist = 0;
    for (let i = 0; i < hash1.length; i++) {
      const a = parseInt(hash1.charAt(i), 16);
      const b = parseInt(hash2.charAt(i), 16);
      if (isNaN(a) || isNaN(b)) return 64;
      let xor = a ^ b;
      while (xor > 0) {
        dist += xor & 1;
        xor = xor >>> 1;
      }
    }
    return dist;
  }

  /**
   * 相似度百分比（0-100）
   */
  similarity(hash1: string, hash2: string): number {
    const dist = this.hammingDistance(hash1, hash2);
    return Math.max(0, Math.round((64 - dist) * 100 / 64));
  }

  /**
   * 二级匹配 pipeline(纯底款架构):
   *
   * Stage 1: dHash 汉明距离粗筛 top 20 候选
   * Stage 2: DINOv2 精匹配
   *   - 查询图(底款近照)→ EmbeddingService.extract 直接抽(不分割)
   *   - 和每个候选壶的 pot.embeddings[0](底款向量)做余弦
   *   - 底款近拍背景占比低,无需前置分割,反而避免 JPEG 重编码损失
   *
   * onProgress 回调:每个阶段开始时调用一次,供 UI 更新 loading 文案
   * 若 EmbeddingService 不可用或候选壶没 embeddings,自动降级为纯 dHash。
   */
  async findBestTwoStage(
    imagePath: string,
    pots: Pot[],
    topN: number = 3,
    onProgress?: (stage: string) => Promise<void>
  ): Promise<MatchResult[]> {
    const yield_ = async (stage: string): Promise<void> => {
      if (onProgress) {
        await onProgress(stage);
      }
    };

    // === Stage 1: dHash 粗筛 ===
    await yield_('粗筛候选…');
    const coarseTopK = Math.max(20, topN * 3);
    const coarse = await this.findBest(imagePath, pots, coarseTopK);
    if (coarse.length === 0) return [];

    // === Stage 2 准备 ===
    const embedSvc = EmbeddingService.getInstance();
    if (!embedSvc.isAvailable()) {
      return coarse.slice(0, topN).map(r => {
        r.stage = 'dhash';
        return r;
      });
    }

    // 抽查询向量(DINOv2 推理,耗时 3-5 秒)
    await yield_('提取深度特征…');
    const queryEmb = await embedSvc.extract(imagePath);
    if (!queryEmb) {
      return coarse.slice(0, topN).map(r => {
        r.stage = 'dhash';
        return r;
      });
    }

    // === Stage 2 匹配 ===
    await yield_('余弦相似度比对…');
    const refined: MatchResult[] = [];

    for (const candidate of coarse) {
      const storedEmbs: PotEmbedding[] = candidate.pot.embeddings || [];
      if (storedEmbs.length === 0) {
        candidate.stage = 'dhash';
        refined.push(candidate);
        continue;
      }

      let bestSim = 0;
      let bestAngle = '';

      for (const stored of storedEmbs) {
        if (!stored.vector || stored.vector.length === 0) continue;
        if (queryEmb.length !== stored.vector.length) continue;

        const sim = embedSvc.cosineSimilarity(queryEmb, stored.vector);
        if (sim > bestSim) {
          bestSim = sim;
          bestAngle = stored.angle;
        }
      }

      if (bestSim === 0) {
        candidate.stage = 'dhash';
        refined.push(candidate);
      } else {
        const simPct = Math.round(Math.min(1, bestSim) * 100);
        refined.push(new MatchResult(
          candidate.pot,
          candidate.distance,
          simPct,
          bestAngle,
          'embedding'
        ));
      }
    }

    refined.sort((a, b) => b.similarity - a.similarity);
    return refined.slice(0, topN);
  }

  /**
   * 批量重建所有壶的底款 embedding
   *
   * 纯底款识别架构:只对 angle==='seal' 的照片直接抽特征(不分割)
   * 返回 [成功壶数, 总壶数]
   */
  async rebuildEmbeddings(pots: Pot[]): Promise<[number, number]> {
    const embedSvc = EmbeddingService.getInstance();
    if (!embedSvc.isAvailable()) return [0, pots.length];

    let successPots = 0;
    for (const pot of pots) {
      if (!pot.photos || pot.photos.length === 0) continue;

      const sealPhoto = pot.photos.find(p => p.angle === 'seal' && p.path);
      if (!sealPhoto) continue;

      const vec = await embedSvc.extract(sealPhoto.path);
      if (vec && vec.length > 0) {
        pot.embeddings = [PotEmbedding.create('seal', vec)];
        successPots++;
      }
    }
    return [successPots, pots.length];
  }

  /**
   * Stage 1 dHash 粗筛(公开接口保留,既作为 findBestTwoStage 的内部阶段,也可独立使用)
   * 遍历每把壶的所有 photos，取最小汉明距离
   * 底款照片匹配加权（距离减 2）
   */
  async findBest(imagePath: string, pots: Pot[], topN: number = 3): Promise<MatchResult[]> {
    const targetHash = await this.extractHash(imagePath);
    if (!targetHash) return [];

    const results: MatchResult[] = [];
    for (const pot of pots) {
      // 收集该壶所有可能的指纹
      const candidates: FpCandidate[] = [];
      for (const photo of pot.photos) {
        if (photo.fingerprint) {
          candidates.push(new FpCandidate(photo.fingerprint, photo.angle));
        }
      }
      // 兜底：primaryFingerprint 或 fingerprint
      if (candidates.length === 0) {
        const fp = pot.primaryFingerprint || pot.fingerprint;
        if (fp) {
          candidates.push(new FpCandidate(fp, 'unknown'));
        }
      }
      if (candidates.length === 0) continue;

      // 取所有照片中的最小距离
      let minDist = 64;
      let matchAngle = '';
      for (const c of candidates) {
        let d = this.hammingDistance(targetHash, c.hash);
        // 底款照片加权：距离 - 2（让底款匹配更优先，但不改变原始距离值）
        let weightedD = d;
        if (c.angle === 'seal') weightedD = Math.max(0, d - 2);
        if (weightedD < minDist) {
          minDist = weightedD;
          matchAngle = c.angle;
        }
      }

      const sim = Math.max(0, Math.round((64 - minDist) * 100 / 64));
      results.push(new MatchResult(pot, minDist, sim, matchAngle));
    }

    results.sort((a, b) => a.distance - b.distance);
    return results.slice(0, topN);
  }

  // ==================== v2: SIFT + RANSAC 颗粒纹理匹配 ====================

  /** 检查 SIFT 原生模块是否可用 */
  isSiftAvailable(): boolean {
    return SealFingerprintNative.isAvailable();
  }

  /**
   * 提取底款颗粒纹理 SIFT 指纹
   * @param sealImagePath 底款照片路径
   * @returns 序列化后的描述子 JSON（存入 Pot.sealDescriptor）
   */
  async extractSealSift(sealImagePath: string): Promise<string> {
    if (!this.isSiftAvailable()) {
      return '';
    }
    try {
      const desc: SealDescriptor = await SealFingerprintNative.extract(sealImagePath);
      if (desc.keypointCount === 0) return '';
      console.info(`HuJi.FP: SIFT extracted ${desc.keypointCount} keypoints`);
      return SealFingerprintNative.serialize(desc);
    } catch (e) {
      console.error('HuJi.FP: SIFT extract error: ' + JSON.stringify(e));
      return '';
    }
  }

  /**
   * 三级匹配 Pipeline（v2 最终版）
   * Stage 1: dHash 粗筛 → Stage 2: DINOv2 精排 → Stage 3: SIFT 颗粒验证
   */
  async findBestThreeStage(
    imagePath: string,
    pots: Pot[],
    topN: number = 3,
    onProgress?: (stage: string) => Promise<void>
  ): Promise<MatchResult[]> {
    // Stage 1+2: 现有二级匹配
    const twoStageResults = await this.findBestTwoStage(imagePath, pots, topN * 2, onProgress);

    if (!this.isSiftAvailable() || twoStageResults.length === 0) {
      return twoStageResults.slice(0, topN);
    }

    // Stage 3: SIFT 颗粒纹理精排
    if (onProgress) await onProgress('颗粒纹理精排…');

    let queryDesc: SealDescriptor | null = null;
    try {
      queryDesc = await SealFingerprintNative.extract(imagePath);
    } catch (_) {}

    if (!queryDesc || queryDesc.keypointCount < 10) {
      return twoStageResults.slice(0, topN);
    }

    for (const mr of twoStageResults) {
      const sealData = mr.pot.sealDescriptor;
      if (!sealData) continue;

      try {
        const potDesc = SealFingerprintNative.deserialize(sealData);
        const siftMatch: SealMatchResult = SealFingerprintNative.compare(queryDesc, potDesc);

        if (siftMatch.ransacInliers >= 30) {
          // SIFT 确认同壶：加分
          mr.similarity = Math.min(100, mr.similarity + siftMatch.ransacInliers / 5);
          mr.stage = 'sift';
        } else if (siftMatch.ransacInliers < 10 && mr.similarity > 80) {
          // 整图相似但颗粒不匹配 → 可能同批次不同壶，降分
          mr.similarity = Math.max(0, mr.similarity - 30);
          mr.stage = 'sift-rejected';
        }
      } catch (_) {}
    }

    twoStageResults.sort((a, b) => b.similarity - a.similarity);
    return twoStageResults.slice(0, topN);
  }
}
