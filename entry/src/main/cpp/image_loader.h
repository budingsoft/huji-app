#pragma once
#include <cstdint>
#include <string>
#include <vector>

struct RawImage {
    std::vector<uint8_t> rgba;  // RGBA pixel data
    int32_t width = 0;
    int32_t height = 0;
};

RawImage LoadImage(const std::string& filePath, int32_t targetWidth, int32_t targetHeight);
