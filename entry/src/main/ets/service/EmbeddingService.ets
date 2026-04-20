import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { taskpool } from '@kit.ArkTS';
import { extractInWorker } from './EmbeddingWorker';

/**
 * DINOv2 ViT-B/14 深度嵌入服务(主线程瘦身版 · TaskPool Worker 分派)
 *
 * 核心设计:
 * - 主线程完全不加载模型,也不跑推理
 * - init() 只负责从 rawfile 拷贝 .ms 到 filesDir,记录路径供 worker 使用
 * - extract() 分派到 TaskPool worker 线程
 * - worker 首次调用懒加载模型,后续调用复用
 * - 主线程不再 block,THREAD_BLOCK_3S 彻底消除
 *
 * 模型规格:
 * - 文件:rawfile/model/pot_embedding.ms(DINOv2 ViT-B/14, ~166 MB FP16)
 * - 输入:[1, 3, 518, 518] NCHW float32
 * - 输出[0]:CLS token [1, 768]
 * - 输出[1]:patch tokens [1, 1369, 768]
 * - 最终向量:1536 维 (CLS 768 + GeM pooled patches 768)
 */
export class EmbeddingService {
  private static instance: EmbeddingService | null = null;
  private initAttempted: boolean = false;
  private ready: boolean = false;
  private resolvedModelPath: string = '';  // filesDir 里 .ms 文件的绝对路径

  private static readonly MODEL_RAWFILE = 'model/pot_embedding.ms';
  private static readonly MODEL_CACHE_NAME = 'pot_embedding.ms';
  private static readonly EMBEDDING_DIM = 1536;

  static getInstance(): EmbeddingService {
    if (!EmbeddingService.instance) {
      EmbeddingService.instance = new EmbeddingService();
    }
    return EmbeddingService.instance;
  }

  isAvailable(): boolean {
    return this.ready;
  }

  embeddingDim(): number {
    return EmbeddingService.EMBEDDING_DIM;
  }

  /**
   * 初始化:从 rawfile 拷贝模型文件到 filesDir,验证文件大小合理
   * 不在主线程加载模型 — worker 在首次调用时懒加载
   */
  async init(ctx: common.UIAbilityContext | common.Context): Promise<boolean> {
    if (this.initAttempted) return this.ready;
    this.initAttempted = true;

    try {
      const filesDir = (ctx as common.UIAbilityContext).filesDir
        || (ctx as common.Context).filesDir;
      const modelPath = `${filesDir}/${EmbeddingService.MODEL_CACHE_NAME}`;

      // 如果 APP 升级后模型被替换,用文件大小判定是否重新拷贝
      let shouldCopy = !fs.accessSync(modelPath);
      if (!shouldCopy) {
        try {
          const stat = fs.statSync(modelPath);
          // DINOv2 ViT-B/14 FP16 预期 > 100 MB
          if (stat.size < 100 * 1024 * 1024) {
            console.info('EmbeddingService: detected old small model, forcing re-copy');
            shouldCopy = true;
          }
        } catch (_) {}
      }

      if (shouldCopy) {
        const resourceManager = (ctx as common.UIAbilityContext).resourceManager
          || (ctx as common.Context).resourceManager;
        if (!resourceManager) return false;
        const modelBytes = await resourceManager.getRawFileContent(EmbeddingService.MODEL_RAWFILE);
        try { fs.unlinkSync(modelPath); } catch (_) {}
        const file = fs.openSync(modelPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
        fs.writeSync(file.fd, modelBytes.buffer);
        fs.closeSync(file);
      }

      // 再次确认文件存在且足够大
      const stat = fs.statSync(modelPath);
      if (stat.size < 100 * 1024 * 1024) {
        console.warn(`EmbeddingService: model file too small (${stat.size} bytes)`);
        return false;
      }

      this.resolvedModelPath = modelPath;
      this.ready = true;
      console.info(`EmbeddingService: model file ready at ${modelPath} (${Math.round(stat.size / 1024 / 1024)} MB)`);
      return true;
    } catch (e) {
      const msg = (e as Record<string, Object>)['message'] as string || '未知';
      console.warn(`EmbeddingService: init failed. reason=${msg}`);
      this.ready = false;
      return false;
    }
  }

  /**
   * 从图片提取 1536 维嵌入向量
   *
   * 推理通过 TaskPool 分派到 worker 线程执行,主线程不 block。
   * Worker 首次调用会懒加载模型(~500ms + 加载耗时),
   * 后续调用复用已加载的模型(~3-5s 纯推理)。
   *
   * 返回 L2 归一化后的 number[],失败返回 null。
   */
  async extract(imagePath: string): Promise<number[] | null> {
    if (!this.ready || !this.resolvedModelPath) return null;

    try {
      // TaskPool.execute 把任务分派到 worker 线程
      // 参数和返回值必须是可序列化的基本类型(string / number[] 等)
      const result = await taskpool.execute(
        extractInWorker,
        imagePath,
        this.resolvedModelPath
      ) as number[] | null;
      return result;
    } catch (e) {
      const msg = (e as Record<string, Object>)['message'] as string || '未知';
      console.error(`EmbeddingService.extract (taskpool) error: ${msg}`);
      return null;
    }
  }

  /**
   * 两个 L2 归一化向量的余弦相似度(0-1)
   */
  cosineSimilarity(a: number[], b: number[]): number {
    if (!a || !b || a.length === 0 || a.length !== b.length) return 0;
    let dot = 0;
    for (let i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
    }
    return Math.max(0, Math.min(1, dot));
  }

  async release(): Promise<void> {
    this.ready = false;
    this.initAttempted = false;
    this.resolvedModelPath = '';
    // Worker 线程里的模型不主动释放,TaskPool 回收 worker 时自然清理
  }
}
