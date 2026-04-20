#pragma once
#include <string>
#include <vector>

/**
 * 底款颗粒纹理指纹 v3 — SIFT 双维度匹配 (旧版, 保留兼容)
 * v4 见 seal_matcher_v4.h (XFeat + SSIM)
 */

struct SealDescriptorData {
    int keypointCount;
    std::vector<float> keypointsFlat;     // [x,y,size,angle] × N
    std::vector<float> descriptorsFlat;   // 128 × N
    int imageWidth;
    int imageHeight;
};

struct SealMatchResult {
    int ratioPass;
    int ransacInliers;
    int totalKeypoints;
    bool isSamePot;
    std::string confidence;
};

SealDescriptorData ExtractSealFingerprint(
    const std::string& imagePath,
    int maxFeatures = 3000,
    int targetWidth = 800
);

SealMatchResult CompareSealFingerprints(
    const SealDescriptorData& a,
    const SealDescriptorData& b,
    float ratioThresh = 0.7f,
    float ransacThresh = 5.0f
);
