#pragma once
#include <cstdint>
#include <cstring>
#include <cmath>
#include <algorithm>
#include <libyuv.h>

/**
 * 居中裁切（Cover 模式）+ Ken Burns（缩放+平移）→ 输出到 RGBA 缓冲
 *
 * @param zoom   额外缩放倍率，1.0 = 无，>1.0 = 放大（裁更小区域）
 * @param panX   输出空间下的水平偏移像素（正值 = 画面右移 → 裁切区左移）
 * @param panY   输出空间下的垂直偏移像素（正值 = 画面下移 → 裁切区上移）
 */
inline void CropScaleToRGBA(const uint8_t* rgba, int32_t srcW, int32_t srcH,
                             uint8_t* out, int32_t dstW, int32_t dstH,
                             float zoom = 1.0f, float panX = 0.0f, float panY = 0.0f) {
    // Cover: use max scale to fill destination
    float scaleX = static_cast<float>(dstW) / srcW;
    float scaleY = static_cast<float>(dstH) / srcH;
    float scale = std::max(scaleX, scaleY) * zoom;

    // Source crop region
    int32_t cropW = static_cast<int32_t>(std::ceil(static_cast<float>(dstW) / scale));
    int32_t cropH = static_cast<int32_t>(std::ceil(static_cast<float>(dstH) / scale));
    cropW = std::min(cropW, srcW) & ~1;
    cropH = std::min(cropH, srcH) & ~1;
    if (cropW < 2) cropW = 2;
    if (cropH < 2) cropH = 2;

    // Center + Ken Burns pan (convert output-space pixels to source-space)
    float srcPanX = panX / scale;
    float srcPanY = panY / scale;
    int32_t cropX = static_cast<int32_t>((srcW - cropW) / 2.0f - srcPanX);
    int32_t cropY = static_cast<int32_t>((srcH - cropH) / 2.0f - srcPanY);

    // Clamp to source bounds
    cropX = std::max(0, std::min(cropX, srcW - cropW)) & ~1;
    cropY = std::max(0, std::min(cropY, srcH - cropH)) & ~1;

    const uint8_t* croppedSrc = rgba + (cropY * srcW + cropX) * 4;

    libyuv::ARGBScale(
        croppedSrc, srcW * 4, cropW, cropH,
        out, dstW * 4, dstW, dstH,
        libyuv::kFilterBilinear
    );
}

/**
 * 混合两幅 RGBA 图像（交叉淡入淡出）
 * out = (1 - alpha) * imgA + alpha * imgB
 */
inline void BlendRGBA(const uint8_t* imgA, const uint8_t* imgB,
                       uint8_t* out, int32_t width, int32_t height, float alpha) {
    int32_t total = width * height * 4;
    float a = std::max(0.0f, std::min(1.0f, alpha));
    float b = 1.0f - a;
    for (int32_t i = 0; i < total; i++) {
        out[i] = static_cast<uint8_t>(b * imgA[i] + a * imgB[i]);
    }
}

/**
 * RGBA → NV12 写入编码器 stride 对齐 buffer
 */
inline void RGBAToNV12(const uint8_t* rgba, int32_t w, int32_t h,
                        uint8_t* dst, int32_t stride, int32_t sliceH) {
    uint8_t* yPlane = dst;
    uint8_t* uvPlane = dst + stride * sliceH;
    libyuv::ABGRToNV12(
        rgba, w * 4,
        yPlane, stride,
        uvPlane, stride,
        w, h
    );
}

/**
 * 一步到位：居中裁切 + Ken Burns + 转 NV12 写入编码器 buffer
 * 非过渡帧使用此函数（省一次 RGBA 中间拷贝）
 */
inline void ConvertAndFillEncoder(const uint8_t* rgba, int32_t srcW, int32_t srcH,
                                    uint8_t* dst, int32_t dstW, int32_t dstH,
                                    int32_t stride, int32_t sliceH,
                                    float zoom = 1.0f, float panX = 0.0f, float panY = 0.0f) {
    // Fill buffer: Y=16 (black), UV=128 (neutral)
    uint8_t* yPlane = dst;
    uint8_t* uvPlane = dst + stride * sliceH;
    memset(yPlane, 16, stride * sliceH);
    memset(uvPlane, 128, stride * sliceH / 2);

    // Crop + scale to temp RGBA
    uint8_t* scaled = new uint8_t[dstW * dstH * 4];
    CropScaleToRGBA(rgba, srcW, srcH, scaled, dstW, dstH, zoom, panX, panY);

    // Convert to NV12
    RGBAToNV12(scaled, dstW, dstH, dst, stride, sliceH);
    delete[] scaled;
}
