#define STB_IMAGE_IMPLEMENTATION
#define STBI_ONLY_JPEG
#define STBI_ONLY_PNG
#define STBI_NO_STDIO
#include "stb_image.h"
#include "image_loader.h"

#include <hilog/log.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#include <vector>

#undef LOG_TAG
#define LOG_TAG "HuJi.ImageLoader"

RawImage LoadImage(const std::string& filePath, int32_t targetWidth, int32_t targetHeight) {
    RawImage result{};

    int fd = open(filePath.c_str(), O_RDONLY);
    if (fd < 0) {
        OH_LOG_ERROR(LOG_APP, "Failed to open: %{public}s", filePath.c_str());
        return result;
    }

    struct stat st;
    if (fstat(fd, &st) != 0 || st.st_size <= 0) {
        close(fd);
        return result;
    }

    std::vector<uint8_t> fileData(st.st_size);
    ssize_t bytesRead = read(fd, fileData.data(), st.st_size);
    close(fd);
    if (bytesRead != st.st_size) return result;

    // Decode JPEG/PNG to RGBA
    int w = 0, h = 0, channels = 0;
    unsigned char* pixels = stbi_load_from_memory(
        fileData.data(), static_cast<int>(fileData.size()),
        &w, &h, &channels, 4  // force RGBA output
    );
    if (!pixels) {
        OH_LOG_ERROR(LOG_APP, "stbi decode failed: %{public}s", filePath.c_str());
        return result;
    }

    OH_LOG_INFO(LOG_APP, "Decoded %{public}dx%{public}d ch=%{public}d: %{public}s",
                w, h, channels, filePath.c_str());

    // Return raw RGBA (scaling and NV12 conversion done by libyuv later)
    result.rgba.assign(pixels, pixels + w * h * 4);
    result.width = w;
    result.height = h;
    stbi_image_free(pixels);
    return result;
}
