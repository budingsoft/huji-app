import { mindSporeLite } from '@kit.MindSporeLiteKit';
import { image } from '@kit.ImageKit';

/**
 * DINOv2 ViT-B/14 特征提取 · TaskPool Worker 版本
 *
 * 架构意图:
 * 主线程调用 taskpool.execute(extractInWorker, imagePath, modelPath)
 * → 任务被分派到一个独立 worker 线程执行
 * → mindSporeLite.predict() 的 3-5 秒同步 block 发生在 worker 线程,不阻塞主线程
 *
 * 限制:ArkTS @Concurrent 函数禁止模块级变量,只能用函数参数 / 局部变量 / 导入变量。
 * 这意味着不能在 worker 线程内缓存模型 — 每次调用都要重新加载。
 * 好在 MindSpore Lite 的模型加载是 mmap 的,文件系统页缓存命中后加载非常快(<500ms)。
 *
 * 维度:
 * - 输入:[1, 3, 518, 518] NCHW float32(ImageNet mean/std)
 * - 输出[0]:CLS token [1, 768]
 * - 输出[1]:patch tokens [1, 1369, 768]
 * - 返回:1536 维 L2 归一化向量(CLS + GeM pooled patches 拼接)
 */

/**
 * TaskPool 入口:从图片文件提取 1536 维 embedding
 * 所有状态都是函数内局部变量,符合 @Concurrent 限制
 */
@Concurrent
export async function extractInWorker(
  imagePath: string,
  modelPath: string
): Promise<number[] | null> {
  // === 局部常量(替代模块级 const,规避 @Concurrent 限制)===
  const INPUT_SIZE = 518;
  const MEAN: number[] = [0.485, 0.456, 0.406];
  const STD: number[] = [0.229, 0.224, 0.225];
  const DIM = 768;

  let imgSource: image.ImageSource | null = null;
  let smallPixelMap: image.PixelMap | null = null;
  let model: mindSporeLite.Model | null = null;

  try {
    // === 1. 加载模型(局部变量,每次调用都要加载)===
    // 文件系统页缓存命中时加载 ~300-500ms,冷启动 ~1s
    const mslCtx: mindSporeLite.Context = {
      target: ['cpu'],
      cpu: { threadNum: 4, threadAffinityMode: 0 }
    };
    model = await mindSporeLite.loadModelFromFile(modelPath, mslCtx);
    if (!model) return null;

    // === 2. 解码原图,获取尺寸 ===
    imgSource = image.createImageSource(imagePath);
    if (!imgSource) return null;
    const info = await imgSource.getImageInfo();
    const origW = info.size.width;
    const origH = info.size.height;
    if (origW === 0 || origH === 0) return null;

    // === 3. pad_to_square 等比缩放目标尺寸 ===
    const scale = INPUT_SIZE / Math.max(origW, origH);
    let newW = Math.round(origW * scale);
    let newH = Math.round(origH * scale);
    if (newW > INPUT_SIZE) newW = INPUT_SIZE;
    if (newH > INPUT_SIZE) newH = INPUT_SIZE;

    const decodingOptions: image.DecodingOptions = {
      desiredSize: { width: newW, height: newH },
      desiredPixelFormat: image.PixelMapFormat.RGBA_8888
    };
    smallPixelMap = await imgSource.createPixelMap(decodingOptions);

    const smallBytes = newW * newH * 4;
    const smallBuf = new ArrayBuffer(smallBytes);
    await smallPixelMap.readPixelsToBuffer(smallBuf);
    const smallPixels = new Uint8Array(smallBuf);

    // === 4. 粘贴到 518x518 白色画布 ===
    const hw = INPUT_SIZE * INPUT_SIZE;
    const canvas = new Uint8Array(hw * 4);
    for (let i = 0; i < hw; i++) {
      canvas[i * 4] = 255;
      canvas[i * 4 + 1] = 255;
      canvas[i * 4 + 2] = 255;
      canvas[i * 4 + 3] = 255;
    }
    const offX = Math.floor((INPUT_SIZE - newW) / 2);
    const offY = Math.floor((INPUT_SIZE - newH) / 2);
    for (let y = 0; y < newH; y++) {
      for (let x = 0; x < newW; x++) {
        const srcIdx = (y * newW + x) * 4;
        const dstIdx = ((y + offY) * INPUT_SIZE + (x + offX)) * 4;
        canvas[dstIdx] = smallPixels[srcIdx];
        canvas[dstIdx + 1] = smallPixels[srcIdx + 1];
        canvas[dstIdx + 2] = smallPixels[srcIdx + 2];
        canvas[dstIdx + 3] = 255;
      }
    }

    // === 5. 归一化 → NCHW float32 ===
    const input = new Float32Array(1 * 3 * hw);
    for (let i = 0; i < hw; i++) {
      const r = canvas[i * 4] / 255.0;
      const g = canvas[i * 4 + 1] / 255.0;
      const b = canvas[i * 4 + 2] / 255.0;
      input[0 * hw + i] = (r - MEAN[0]) / STD[0];
      input[1 * hw + i] = (g - MEAN[1]) / STD[1];
      input[2 * hw + i] = (b - MEAN[2]) / STD[2];
    }

    // === 6. 推理(这里的 predict 同步 block ~4 秒,但在 worker 线程,主线程不受影响)===
    const inputs = model.getInputs();
    if (!inputs || inputs.length === 0) return null;
    inputs[0].setData(input.buffer);
    const outputs: mindSporeLite.MSTensor[] = await model.predict(inputs);
    if (!outputs || outputs.length < 2) return null;

    // === 7. 按长度区分 CLS(小) 和 patches(大)===
    const out0Floats = new Float32Array(outputs[0].getData());
    const out1Floats = new Float32Array(outputs[1].getData());
    let clsFloats: Float32Array;
    let patchFloats: Float32Array;
    if (out0Floats.length < out1Floats.length) {
      clsFloats = out0Floats;
      patchFloats = out1Floats;
    } else {
      clsFloats = out1Floats;
      patchFloats = out0Floats;
    }

    // 实际 patch 数根据输出动态算(防御:如果模型改了)
    const patchCount = Math.floor(patchFloats.length / DIM);
    if (patchCount === 0) return null;

    // === 8. GeM pool patch tokens (p=3) ===
    const gem = new Float32Array(DIM);
    for (let d = 0; d < DIM; d++) {
      let sum = 0;
      for (let n = 0; n < patchCount; n++) {
        let v = patchFloats[n * DIM + d];
        if (v < 1e-6) v = 1e-6;
        sum += v * v * v;
      }
      gem[d] = Math.cbrt(sum / patchCount);
    }

    // === 9. 拼接 CLS + GeM ===
    const finalDim = DIM * 2;
    const feat = new Float32Array(finalDim);
    for (let i = 0; i < DIM; i++) {
      feat[i] = clsFloats[i];
      feat[i + DIM] = gem[i];
    }

    // === 10. L2 归一化 ===
    let norm = 0;
    for (let i = 0; i < finalDim; i++) norm += feat[i] * feat[i];
    norm = Math.sqrt(norm);
    if (norm < 1e-8) return null;

    const result: number[] = new Array(finalDim);
    for (let i = 0; i < finalDim; i++) {
      result[i] = feat[i] / norm;
    }
    return result;
  } catch (e) {
    const msg = (e as Record<string, Object>)['message'] as string || '未知';
    console.error(`EmbeddingWorker.extractInWorker error: ${msg}`);
    return null;
  } finally {
    try { if (smallPixelMap) smallPixelMap.release(); } catch (_) {}
    try { if (imgSource) imgSource.release(); } catch (_) {}
  }
}
