#pragma once

/**
 * 底款颗粒纹理指纹 v4 — XFeat ONNX + SSIM 残差
 *
 * 两阶段架构:
 *   Stage 1: XFeat ONNX 推理 → 特征提取 → 互最近邻匹配 → RANSAC → homography
 *   Stage 2: warp 对齐 → 排除印章区域 → 颗粒区 SSIM → 判定
 *
 * 依赖:
 *   - ONNX Runtime C API (推理 xfeat_backbone.onnx, 0.1MB)
 *   - OpenCV (RANSAC, warpPerspective, SSIM 计算)
 *
 * 验证: 305 组测试, 99.7% 准确率, 零误判
 */

#include <string>
#include <vector>

struct SealMatchResultV4 {
    bool aligned;          // 对齐是否成功
    float ssim;            // 颗粒区 SSIM (0~1, ≥0.48 判同壶)
    float normResidual;    // 归一化残差 (<0.11 辅助判据)
    bool isSamePot;        // 是否同壶
    std::string confidence; // high / medium / low
    int inliers;           // RANSAC 内点数
    int texturePixels;     // 有效颗粒区像素数
};

struct SealFeaturesV4 {
    std::vector<float> keypoints;    // [N*2] (x,y) pairs
    std::vector<float> descriptors;  // [N*64] L2-normalized
    int keypointCount;
    int imageWidth;
    int imageHeight;
};

/**
 * 初始化引擎 (加载 ONNX 模型)
 * @param onnxModelPath  xfeat_backbone.onnx 的路径
 * @return 0 成功, -1 失败
 */
int SealEngineInit(const std::string& onnxModelPath);

/**
 * 释放引擎资源
 */
void SealEngineDestroy();

/**
 * 提取底款特征 (入库时调用)
 * @param imagePath  底款照片路径
 * @return 特征数据
 */
SealFeaturesV4 SealExtractFeatures(const std::string& imagePath);

/**
 * 比较两张底款照片 (查询时调用)
 *
 * 自动尺度补偿:
 *   - 若提供 EXIF 等效焦距 (focalLen35mm1/2), 用焦距比预补偿视野差异
 *   - 否则走两轮对齐: 第一轮获取 scale, 第二轮补偿后重新对齐
 *   - scale 偏大时放大远拍图 (V2策略), 保持近拍图分辨率不损失
 *
 * @param imagePath1  参考图路径
 * @param imagePath2  查询图路径
 * @param ssimThreshold  SSIM 判定阈值 (默认 0.48)
 * @param focalLen35mm1  参考图等效焦距 (0=未知)
 * @param focalLen35mm2  查询图等效焦距 (0=未知)
 * @return 匹配结果
 */
SealMatchResultV4 SealCompareImages(
    const std::string& imagePath1,
    const std::string& imagePath2,
    float ssimThreshold = 0.48f,
    int focalLen35mm1 = 0,
    int focalLen35mm2 = 0
);

/**
 * 比较特征 vs 图片 (库中已有特征, 查询新图)
 * @param features  已提取的参考特征
 * @param imagePath  查询图路径
 * @param ssimThreshold  SSIM 判定阈值
 * @return 匹配结果
 */
SealMatchResultV4 SealCompareWithFeatures(
    const SealFeaturesV4& features,
    const std::string& imagePath,
    float ssimThreshold = 0.48f
);
