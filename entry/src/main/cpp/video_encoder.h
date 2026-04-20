#pragma once
#include <cstdint>
#include <string>
#include <vector>
#include <functional>

struct EncodeConfig {
    std::vector<std::string> imagePaths;
    std::string outputPath;
    std::string bgmPath;          // Optional BGM audio file (AAC)
    int32_t width = 720;
    int32_t height = 720;
    int32_t fps = 30;
    int64_t bitrate = 3000000;
    int32_t framesPerImage = 45;
    int32_t crossFadeFrames = 8;  // Cross-fade duration in frames (~267ms at 30fps)
};

using ProgressCallback = std::function<void(int32_t current, int32_t total)>;

struct EncodeResultNative {
    bool success = false;
    std::string outputPath;
    std::string errorMessage;
};

EncodeResultNative EncodeImagesToMp4(const EncodeConfig& config,
                                      ProgressCallback onProgress);
