/**
 * 底款颗粒纹理指纹 — NAPI 原生桥接层
 *
 * 通过 C++ OpenCV SIFT+FLANN+RANSAC 实现底款颗粒匹配。
 * 同壶不同拍摄: 70-225 RANSAC 内点
 * 不同壶同印章: 0-8 内点
 *
 * 用法:
 *   const desc = await SealFingerprintNative.extract(imagePath);
 *   const result = SealFingerprintNative.compare(descA, descB);
 *   if (result.isSamePot) { ... }
 */

import nativeModule from 'libvideoencoder.so';
import { util } from '@kit.ArkTS';

/** 序列化的 SIFT 描述子 */
export interface SealDescriptor {
  keypointCount: number;
  imageWidth: number;
  imageHeight: number;
  keypointsFlat: Float32Array;     // [x,y,size,angle] × N
  descriptorsFlat: Float32Array;   // 128 × N
}

/** 匹配结果 (v3 SIFT) */
export interface SealMatchResult {
  ratioPass: number;
  ransacInliers: number;
  totalKeypoints: number;
  isSamePot: boolean;
  confidence: string;
}

/** v4 匹配结果 (XFeat + SSIM) */
export interface SealMatchResultV4 {
  aligned: boolean;
  ssim: number;            // 颗粒区 SSIM (0~1, ≥0.48 = 同壶)
  normResidual: number;
  isSamePot: boolean;
  confidence: string;      // 'high' | 'medium' | 'low'
  inliers: number;
  texturePixels: number;
}

/** 序列化中间格式 */
interface SealSerializedData {
  kc: number;
  iw: number;
  ih: number;
  kp: string;
  ds: string;
}

export class SealFingerprintNative {
  /**
   * 从底款照片提取颗粒纹理指纹
   * 异步执行（C++ worker 线程），不阻塞 UI
   * @param imagePath 沙箱内图片路径
   * @returns SIFT 描述子（2000 关键点 × 128 维）
   */
  static async extract(imagePath: string): Promise<SealDescriptor> {
    const result: SealDescriptor = await nativeModule.extractSealFingerprint(imagePath);
    return result;
  }

  /**
   * 比较两个底款指纹
   * 同步执行（纯内存计算，约 50-100ms）
   * @returns 匹配结果
   */
  static compare(descA: SealDescriptor, descB: SealDescriptor): SealMatchResult {
    return nativeModule.compareSealFingerprints(descA, descB);
  }

  /**
   * 检查原生模块是否支持 SIFT（OpenCV 是否编译进去了）
   */
  static isAvailable(): boolean {
    try {
      // 用空路径调用，如果返回 keypointCount=0 且 confidence!='unavailable' 说明可用
      // 但更简单的方式是检查函数是否存在
      return typeof nativeModule.extractSealFingerprint === 'function';
    } catch (_) {
      return false;
    }
  }

  /**
   * 将 SealDescriptor 序列化为可存储的 JSON
   * （Float32Array 转为 Base64）
   */
  static serialize(desc: SealDescriptor): string {
    const kpB64 = SealFingerprintNative.float32ToBase64(desc.keypointsFlat);
    const desB64 = SealFingerprintNative.float32ToBase64(desc.descriptorsFlat);
    return `{"kc":${desc.keypointCount},"iw":${desc.imageWidth},"ih":${desc.imageHeight},"kp":"${kpB64}","ds":"${desB64}"}`;
  }

  /**
   * 从 JSON 反序列化 SealDescriptor
   */
  static deserialize(json: string): SealDescriptor {
    const parsed = JSON.parse(json) as SealSerializedData;
    const result: SealDescriptor = {
      keypointCount: parsed.kc,
      imageWidth: parsed.iw,
      imageHeight: parsed.ih,
      keypointsFlat: SealFingerprintNative.base64ToFloat32(parsed.kp),
      descriptorsFlat: SealFingerprintNative.base64ToFloat32(parsed.ds),
    };
    return result;
  }

  private static float32ToBase64(arr: Float32Array): string {
    if (!arr || arr.length === 0) return '';
    const bytes = new Uint8Array(arr.buffer, arr.byteOffset, arr.byteLength);
    const helper = new util.Base64Helper();
    return helper.encodeToStringSync(bytes);
  }

  private static base64ToFloat32(b64: string): Float32Array {
    if (!b64) return new Float32Array(0);
    const helper = new util.Base64Helper();
    const bytes = helper.decodeSync(b64);
    return new Float32Array(bytes.buffer);
  }

  // ─── v4 API (XFeat + SSIM) ───

  /**
   * 初始化 v4 引擎 (加载 ncnn 模型)
   * 应用启动时调用一次，传入 xfeat.ncnn.param 的沙箱路径
   * @returns 0=成功, -1=失败
   */
  static initV4(paramPath: string): number {
    return nativeModule.sealEngineInit(paramPath);
  }

  /**
   * v4 比较: XFeat 对齐 + SSIM 颗粒残差
   *
   * 自动尺度补偿:
   *   - 提供 EXIF 等效焦距时, 用焦距比预补偿 (速度快一倍)
   *   - 未提供时, 走两轮对齐自动检测 scale
   *
   * @param path1 参考图沙箱路径
   * @param path2 查询图沙箱路径
   * @param threshold SSIM 阈值 (默认 0.48)
   * @param focalLen35mm1 参考图等效焦距 (0=未知, 由 EXIF FocalLengthIn35mmFilm 获取)
   * @param focalLen35mm2 查询图等效焦距 (0=未知)
   */
  static async compareV4(path1: string, path2: string,
    threshold: number = 0.48,
    focalLen35mm1: number = 0,
    focalLen35mm2: number = 0): Promise<SealMatchResultV4> {
    return await nativeModule.sealCompareV4(path1, path2, threshold,
      focalLen35mm1, focalLen35mm2);
  }

  /**
   * 检查 v4 引擎是否可用
   */
  static isV4Available(): boolean {
    try {
      return typeof nativeModule.sealEngineInit === 'function';
    } catch (_) {
      return false;
    }
  }
}
