// OPEN-SOURCE STUB — see README.md "Proprietary Components" section.
// This file returns deterministic mock results. Production implementation
// uses a proprietary XFeat ONNX + SSIM pipeline not included in this repo.

#include "seal_matcher_v4.h"

int SealEngineInit(const std::string& /*onnxModelPath*/)
{
    // Stub: pretend ONNX model loaded successfully
    return 0;
}

void SealEngineDestroy()
{
    // Stub: nothing to clean up
}

SealFeaturesV4 SealExtractFeatures(const std::string& /*imagePath*/)
{
    SealFeaturesV4 f;
    f.keypointCount = 0;
    f.imageWidth = 0;
    f.imageHeight = 0;
    return f;
}

SealMatchResultV4 SealCompareImages(
    const std::string& /*imagePath1*/,
    const std::string& /*imagePath2*/,
    float /*ssimThreshold*/,
    int /*focalLen35mm1*/,
    int /*focalLen35mm2*/)
{
    SealMatchResultV4 r;
    r.aligned = false;
    r.ssim = 0.0f;
    r.normResidual = 0.0f;
    r.isSamePot = false;
    r.confidence = "stub-not-a-real-match";
    r.inliers = 0;
    r.texturePixels = 0;
    return r;
}

SealMatchResultV4 SealCompareWithFeatures(
    const SealFeaturesV4& /*features*/,
    const std::string& /*imagePath*/,
    float /*ssimThreshold*/)
{
    SealMatchResultV4 r;
    r.aligned = false;
    r.ssim = 0.0f;
    r.normResidual = 0.0f;
    r.isSamePot = false;
    r.confidence = "stub-not-a-real-match";
    r.inliers = 0;
    r.texturePixels = 0;
    return r;
}
