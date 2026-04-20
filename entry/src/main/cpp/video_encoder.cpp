#include "video_encoder.h"
#include "image_loader.h"
#include "color_convert.h"

#include <multimedia/player_framework/native_avcodec_videoencoder.h>
#include <multimedia/player_framework/native_avmuxer.h>
#include <multimedia/player_framework/native_avformat.h>
#include <multimedia/player_framework/native_avbuffer.h>
#include <multimedia/player_framework/native_avbuffer_info.h>
#include <multimedia/player_framework/native_avcodec_base.h>
#include <multimedia/player_framework/native_avsource.h>
#include <multimedia/player_framework/native_avdemuxer.h>
#include <hilog/log.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#include <mutex>
#include <condition_variable>
#include <queue>
#include <cstring>
#include <memory>
#include <vector>

#undef LOG_TAG
#define LOG_TAG "HuJi.VideoEncoder"

// ─── Ken Burns presets (matching PolishVideoPage.ets) ───

struct KenBurnsDir {
    float zoom;
    float panX;  // output-space pixels
    float panY;
};

static const KenBurnsDir KB_DIRS[4] = {
    { 1.08f, -16.0f,   0.0f },  // zoom in, drift right
    { 1.06f,  12.0f,  -8.0f },  // zoom in, drift left+up
    { 1.10f,   0.0f,  12.0f },  // zoom in, drift down
    { 1.05f, -12.0f, -12.0f },  // zoom in, drift right+up
};

// ─── Encoder callback context ───

struct BufferEntry {
    uint32_t index;
    OH_AVBuffer* buffer;
};

struct CodecContext {
    std::mutex mtx;
    std::condition_variable cv;
    std::queue<BufferEntry> inputQueue;
    std::queue<BufferEntry> outputQueue;
    bool hasError = false;
    std::string errorMsg;
    bool eosReceived = false;
};

static void OnError(OH_AVCodec*, int32_t errorCode, void* userData) {
    auto* ctx = static_cast<CodecContext*>(userData);
    std::lock_guard<std::mutex> lock(ctx->mtx);
    ctx->hasError = true;
    ctx->errorMsg = "Encoder error: " + std::to_string(errorCode);
    ctx->cv.notify_all();
    OH_LOG_ERROR(LOG_APP, "OnError: %{public}d", errorCode);
}

static void OnStreamChanged(OH_AVCodec*, OH_AVFormat*, void*) {
    OH_LOG_INFO(LOG_APP, "OnStreamChanged");
}

static void OnNeedInputBuffer(OH_AVCodec*, uint32_t index, OH_AVBuffer* buffer, void* userData) {
    auto* ctx = static_cast<CodecContext*>(userData);
    std::lock_guard<std::mutex> lock(ctx->mtx);
    ctx->inputQueue.push({ index, buffer });
    ctx->cv.notify_all();
}

static void OnNewOutputBuffer(OH_AVCodec*, uint32_t index, OH_AVBuffer* buffer, void* userData) {
    auto* ctx = static_cast<CodecContext*>(userData);
    std::lock_guard<std::mutex> lock(ctx->mtx);
    ctx->outputQueue.push({ index, buffer });
    ctx->cv.notify_all();
}

// ─── BGM audio helper ───

struct BgmState {
    OH_AVSource* source = nullptr;
    OH_AVDemuxer* demuxer = nullptr;
    OH_AVFormat* trackFormat = nullptr;
    int32_t srcTrackId = -1;
    int32_t muxerTrackId = -1;
    int64_t durationUs = 0;
    int64_t ptsOffsetUs = 0;
    int64_t lastWrittenUs = -1;
    int audioFd = -1;
    OH_AVBuffer* buf = nullptr;

    bool open(const std::string& path) {
        audioFd = ::open(path.c_str(), O_RDONLY);
        if (audioFd < 0) return false;

        struct stat st;
        if (fstat(audioFd, &st) != 0) { close(); return false; }

        source = OH_AVSource_CreateWithFD(audioFd, 0, st.st_size);
        if (!source) { close(); return false; }

        demuxer = OH_AVDemuxer_CreateWithSource(source);
        if (!demuxer) { close(); return false; }

        // Find audio track
        OH_AVFormat* srcFmt = OH_AVSource_GetSourceFormat(source);
        int32_t trackCount = 0;
        OH_AVFormat_GetIntValue(srcFmt, OH_MD_KEY_TRACK_COUNT, &trackCount);
        OH_AVFormat_Destroy(srcFmt);

        for (int32_t i = 0; i < trackCount; i++) {
            OH_AVFormat* tf = OH_AVSource_GetTrackFormat(source, i);
            const char* mime = nullptr;
            OH_AVFormat_GetStringValue(tf, OH_MD_KEY_CODEC_MIME, &mime);
            if (mime && strstr(mime, "audio")) {
                srcTrackId = i;
                trackFormat = tf;
                OH_AVDemuxer_SelectTrackByID(demuxer, i);
                // Get duration
                int64_t dur = 0;
                OH_AVFormat_GetLongValue(tf, OH_MD_KEY_DURATION, &dur);
                durationUs = dur;
                OH_LOG_INFO(LOG_APP, "BGM: track %{public}d, duration %{public}lld us",
                            i, (long long)dur);
                break;
            }
            OH_AVFormat_Destroy(tf);
        }
        if (srcTrackId < 0) { close(); return false; }

        buf = OH_AVBuffer_Create(65536);
        if (!buf) { close(); return false; }

        return true;
    }

    // Write audio samples up to videoPtsUs into the muxer
    void writeUpTo(OH_AVMuxer* muxer, int64_t videoPtsUs) {
        if (!demuxer || !buf || muxerTrackId < 0) return;

        while (lastWrittenUs < videoPtsUs) {
            OH_AVErrCode err = OH_AVDemuxer_ReadSampleBuffer(demuxer, srcTrackId, buf);
            if (err != AV_ERR_OK) {
                // End of audio — loop: seek to start and adjust offset
                ptsOffsetUs += durationUs;
                OH_AVDemuxer_SeekToTime(demuxer, 0, OH_AVSeekMode::SEEK_MODE_CLOSEST_SYNC);
                continue;
            }

            OH_AVCodecBufferAttr attr;
            OH_AVBuffer_GetBufferAttr(buf, &attr);

            if (attr.flags & AVCODEC_BUFFER_FLAGS_EOS) {
                // Audio EOS — loop
                ptsOffsetUs += durationUs;
                OH_AVDemuxer_SeekToTime(demuxer, 0, OH_AVSeekMode::SEEK_MODE_CLOSEST_SYNC);
                continue;
            }

            // Adjust PTS for looping
            attr.pts += ptsOffsetUs;
            OH_AVBuffer_SetBufferAttr(buf, &attr);

            OH_AVMuxer_WriteSampleBuffer(muxer, static_cast<uint32_t>(muxerTrackId), buf);
            lastWrittenUs = attr.pts;

            // Don't over-read — stop once we've passed the video PTS
            if (attr.pts >= videoPtsUs) break;
        }
    }

    void close() {
        if (buf) { OH_AVBuffer_Destroy(buf); buf = nullptr; }
        if (demuxer) { OH_AVDemuxer_Destroy(demuxer); demuxer = nullptr; }
        if (source) { OH_AVSource_Destroy(source); source = nullptr; }
        if (trackFormat) { OH_AVFormat_Destroy(trackFormat); trackFormat = nullptr; }
        if (audioFd >= 0) { ::close(audioFd); audioFd = -1; }
        srcTrackId = -1;
        muxerTrackId = -1;
    }
};

// ─── Main encoder ───

EncodeResultNative EncodeImagesToMp4(const EncodeConfig& config, ProgressCallback onProgress) {
    EncodeResultNative result;
    result.outputPath = config.outputPath;

    if (config.imagePaths.empty()) {
        result.errorMessage = "No images";
        return result;
    }

    OH_LOG_INFO(LOG_APP, "=== Start: %{public}zu imgs, %{public}dx%{public}d, crossFade=%{public}d ===",
                config.imagePaths.size(), config.width, config.height, config.crossFadeFrames);

    auto ctx = std::make_shared<CodecContext>();

    // --- Output file ---
    int outFd = open(config.outputPath.c_str(), O_CREAT | O_RDWR | O_TRUNC, 0644);
    if (outFd < 0) { result.errorMessage = "Cannot create file"; return result; }

    // --- Muxer ---
    OH_AVMuxer* muxer = OH_AVMuxer_Create(outFd, AV_OUTPUT_FORMAT_MPEG_4);
    if (!muxer) { close(outFd); result.errorMessage = "Muxer create fail"; return result; }

    // --- BGM (optional) ---
    BgmState bgm;
    bool hasBgm = false;
    if (!config.bgmPath.empty()) {
        hasBgm = bgm.open(config.bgmPath);
        OH_LOG_INFO(LOG_APP, "BGM open: %{public}s", hasBgm ? "OK" : "FAIL");
    }

    // --- Encoder ---
    OH_AVCodec* encoder = OH_VideoEncoder_CreateByMime(OH_AVCODEC_MIMETYPE_VIDEO_AVC);
    if (!encoder) {
        OH_AVMuxer_Destroy(muxer); close(outFd); bgm.close();
        result.errorMessage = "Encoder create fail"; return result;
    }

    // Configure
    OH_AVFormat* fmt = OH_AVFormat_Create();
    OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_WIDTH, config.width);
    OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_HEIGHT, config.height);
    OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_PIXEL_FORMAT, AV_PIXEL_FORMAT_NV12);
    OH_AVFormat_SetDoubleValue(fmt, OH_MD_KEY_FRAME_RATE, static_cast<double>(config.fps));
    OH_AVFormat_SetLongValue(fmt, OH_MD_KEY_BITRATE, config.bitrate);
    OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_I_FRAME_INTERVAL, 2000);  // 每2秒一个关键帧
    OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_VIDEO_ENCODE_BITRATE_MODE, 0); // CBR
    OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_PROFILE, 4); // High profile（微信朋友圈兼容）

    OH_AVErrCode err = OH_VideoEncoder_Configure(encoder, fmt);
    OH_AVFormat_Destroy(fmt);
    if (err != AV_ERR_OK) {
        OH_VideoEncoder_Destroy(encoder); OH_AVMuxer_Destroy(muxer); close(outFd); bgm.close();
        result.errorMessage = "Configure fail: " + std::to_string(err); return result;
    }

    // Callbacks
    OH_AVCodecCallback cb;
    memset(&cb, 0, sizeof(cb));
    cb.onError = OnError;
    cb.onStreamChanged = OnStreamChanged;
    cb.onNeedInputBuffer = OnNeedInputBuffer;
    cb.onNewOutputBuffer = OnNewOutputBuffer;
    OH_VideoEncoder_RegisterCallback(encoder, cb, ctx.get());

    // Prepare + Start
    err = OH_VideoEncoder_Prepare(encoder);
    if (err != AV_ERR_OK) {
        OH_VideoEncoder_Destroy(encoder); OH_AVMuxer_Destroy(muxer); close(outFd); bgm.close();
        result.errorMessage = "Prepare fail: " + std::to_string(err); return result;
    }
    err = OH_VideoEncoder_Start(encoder);
    if (err != AV_ERR_OK) {
        OH_VideoEncoder_Destroy(encoder); OH_AVMuxer_Destroy(muxer); close(outFd); bgm.close();
        result.errorMessage = "Start fail: " + std::to_string(err); return result;
    }

    // Get stride/sliceHeight
    int32_t stride = config.width;
    int32_t sliceHeight = config.height;
    {
        OH_AVFormat* inputFmt = OH_VideoEncoder_GetInputDescription(encoder);
        if (inputFmt) {
            int32_t s = 0, sh = 0;
            if (OH_AVFormat_GetIntValue(inputFmt, OH_MD_KEY_VIDEO_STRIDE, &s) && s > 0) stride = s;
            if (OH_AVFormat_GetIntValue(inputFmt, OH_MD_KEY_VIDEO_SLICE_HEIGHT, &sh) && sh > 0) sliceHeight = sh;
            OH_AVFormat_Destroy(inputFmt);
        }
        OH_LOG_INFO(LOG_APP, "Stride=%{public}d SliceH=%{public}d", stride, sliceHeight);
    }
    int32_t encoderBufSize = stride * sliceHeight * 3 / 2;

    // --- Encoding loop ---
    int32_t videoTrackId = -1;
    bool muxerStarted = false;
    int32_t totalImages = static_cast<int32_t>(config.imagePaths.size());
    int64_t frameIndex = 0;
    bool encodingOk = true;
    int32_t crossFade = std::min(config.crossFadeFrames, config.framesPerImage / 2);

    // Pre-allocate RGBA buffers for cross-fade blending
    int32_t rgbaSize = config.width * config.height * 4;
    std::vector<uint8_t> rgbaA(rgbaSize);
    std::vector<uint8_t> rgbaB(rgbaSize);
    std::vector<uint8_t> rgbaBlend(rgbaSize);

    auto waitInput = [&]() -> BufferEntry {
        std::unique_lock<std::mutex> lock(ctx->mtx);
        ctx->cv.wait_for(lock, std::chrono::seconds(5), [&]() {
            return !ctx->inputQueue.empty() || ctx->hasError;
        });
        if (ctx->hasError || ctx->inputQueue.empty()) return { 0, nullptr };
        BufferEntry e = ctx->inputQueue.front();
        ctx->inputQueue.pop();
        return e;
    };

    auto drainOutput = [&]() {
        while (true) {
            BufferEntry outEntry = { 0, nullptr };
            {
                std::lock_guard<std::mutex> lock(ctx->mtx);
                if (ctx->outputQueue.empty()) break;
                outEntry = ctx->outputQueue.front();
                ctx->outputQueue.pop();
            }
            if (!outEntry.buffer) {
                OH_VideoEncoder_FreeOutputBuffer(encoder, outEntry.index);
                continue;
            }

            OH_AVCodecBufferAttr attr;
            OH_AVBuffer_GetBufferAttr(outEntry.buffer, &attr);

            if (attr.flags & AVCODEC_BUFFER_FLAGS_EOS) {
                OH_VideoEncoder_FreeOutputBuffer(encoder, outEntry.index);
                std::lock_guard<std::mutex> lock(ctx->mtx);
                ctx->eosReceived = true;
                return;
            }

            // Start muxer on first valid output
            if (!muxerStarted && attr.size > 0) {
                OH_AVFormat* outFmt = OH_VideoEncoder_GetOutputDescription(encoder);
                if (outFmt) {
                    OH_AVFormat_SetStringValue(outFmt, OH_MD_KEY_CODEC_MIME, OH_AVCODEC_MIMETYPE_VIDEO_AVC);
                    OH_AVMuxer_AddTrack(muxer, &videoTrackId, outFmt);
                    OH_AVFormat_Destroy(outFmt);

                    // Add BGM audio track if available
                    if (hasBgm && bgm.trackFormat) {
                        OH_AVMuxer_AddTrack(muxer, &bgm.muxerTrackId, bgm.trackFormat);
                        OH_LOG_INFO(LOG_APP, "BGM track added: %{public}d", bgm.muxerTrackId);
                    }

                    if (videoTrackId >= 0) {
                        OH_AVErrCode startErr = OH_AVMuxer_Start(muxer);
                        muxerStarted = (startErr == AV_ERR_OK);
                        OH_LOG_INFO(LOG_APP, "Muxer Start: %{public}d (video=%{public}d audio=%{public}d)",
                                    startErr, videoTrackId, bgm.muxerTrackId);
                    }
                }
            }

            if (muxerStarted && videoTrackId >= 0 && attr.size > 0) {
                OH_AVMuxer_WriteSampleBuffer(muxer, static_cast<uint32_t>(videoTrackId), outEntry.buffer);

                // Write BGM audio samples up to this video PTS
                if (hasBgm && bgm.muxerTrackId >= 0) {
                    bgm.writeUpTo(muxer, attr.pts);
                }
            }

            OH_VideoEncoder_FreeOutputBuffer(encoder, outEntry.index);
        }
    };

    // --- Feed frames with Ken Burns + cross-fade ---
    for (int32_t imgIdx = 0; imgIdx < totalImages && !ctx->hasError; imgIdx++) {
        if (onProgress) onProgress(imgIdx + 1, totalImages);

        // Load current image
        RawImage img = LoadImage(config.imagePaths[imgIdx], config.width, config.height);
        if (img.rgba.empty()) {
            OH_LOG_WARN(LOG_APP, "Skip img %{public}d", imgIdx);
            continue;
        }

        // Pre-load next image for cross-fade (if not last)
        RawImage nextImg;
        bool hasNext = (imgIdx + 1 < totalImages);
        if (hasNext && crossFade > 0) {
            nextImg = LoadImage(config.imagePaths[imgIdx + 1], config.width, config.height);
        }

        // Ken Burns direction for this image
        const KenBurnsDir& kb = KB_DIRS[imgIdx % 4];
        const KenBurnsDir& kbNext = KB_DIRS[(imgIdx + 1) % 4];

        OH_LOG_INFO(LOG_APP, "Img %{public}d/%{public}d: %{public}dx%{public}d kb.zoom=%.2f",
                    imgIdx + 1, totalImages, img.width, img.height, kb.zoom);

        for (int32_t f = 0; f < config.framesPerImage && !ctx->hasError; f++) {
            bool isLastFrame = (imgIdx == totalImages - 1) && (f == config.framesPerImage - 1);
            int64_t pts = frameIndex * 1000000LL / config.fps;

            // Ken Burns interpolation
            float t = (config.framesPerImage > 1) ?
                      static_cast<float>(f) / (config.framesPerImage - 1) : 0.0f;
            float curZoom = 1.0f + (kb.zoom - 1.0f) * t;
            float curPanX = kb.panX * t;
            float curPanY = kb.panY * t;

            // Is this a cross-fade frame?
            bool isCrossFade = hasNext && crossFade > 0 &&
                               f >= (config.framesPerImage - crossFade) &&
                               !nextImg.rgba.empty();

            BufferEntry in = waitInput();
            if (!in.buffer) {
                OH_LOG_ERROR(LOG_APP, "Input buffer timeout");
                encodingOk = false; break;
            }

            uint8_t* addr = OH_AVBuffer_GetAddr(in.buffer);
            int32_t cap = OH_AVBuffer_GetCapacity(in.buffer);
            if (cap > encoderBufSize) encoderBufSize = cap;

            // Fill buffer black first
            memset(addr, 16, stride * sliceHeight);
            memset(addr + stride * sliceHeight, 128, stride * sliceHeight / 2);

            if (isCrossFade) {
                // Cross-fade: blend current image (with Ken Burns) and next image (at start)
                float fadeAlpha = static_cast<float>(f - (config.framesPerImage - crossFade)) / crossFade;

                CropScaleToRGBA(img.rgba.data(), img.width, img.height,
                                rgbaA.data(), config.width, config.height,
                                curZoom, curPanX, curPanY);

                CropScaleToRGBA(nextImg.rgba.data(), nextImg.width, nextImg.height,
                                rgbaB.data(), config.width, config.height,
                                1.0f, 0.0f, 0.0f);

                BlendRGBA(rgbaA.data(), rgbaB.data(),
                          rgbaBlend.data(), config.width, config.height, fadeAlpha);

                RGBAToNV12(rgbaBlend.data(), config.width, config.height,
                           addr, stride, sliceHeight);
            } else {
                // Normal frame with Ken Burns
                ConvertAndFillEncoder(img.rgba.data(), img.width, img.height,
                                       addr, config.width, config.height,
                                       stride, sliceHeight,
                                       curZoom, curPanX, curPanY);
            }

            OH_AVCodecBufferAttr inAttr;
            memset(&inAttr, 0, sizeof(inAttr));
            inAttr.pts = pts;
            inAttr.size = encoderBufSize;
            inAttr.offset = 0;
            inAttr.flags = isLastFrame ? AVCODEC_BUFFER_FLAGS_EOS : AVCODEC_BUFFER_FLAGS_NONE;
            OH_AVBuffer_SetBufferAttr(in.buffer, &inAttr);
            OH_VideoEncoder_PushInputBuffer(encoder, in.index);
            frameIndex++;

            drainOutput();
        }

        if (!encodingOk) break;
    }

    // Signal EOS if needed
    if (encodingOk && !ctx->eosReceived && !ctx->hasError) {
        OH_VideoEncoder_NotifyEndOfStream(encoder);
    }

    OH_LOG_INFO(LOG_APP, "Draining: %{public}lld frames", (long long)frameIndex);

    // Drain until EOS or timeout
    for (int i = 0; i < 300 && !ctx->eosReceived && !ctx->hasError; i++) {
        {
            std::unique_lock<std::mutex> lock(ctx->mtx);
            ctx->cv.wait_for(lock, std::chrono::milliseconds(50));
        }
        drainOutput();
    }

    // Cleanup
    OH_VideoEncoder_Stop(encoder);
    OH_VideoEncoder_Destroy(encoder);

    if (muxerStarted) OH_AVMuxer_Stop(muxer);
    OH_AVMuxer_Destroy(muxer);
    close(outFd);
    bgm.close();

    if (ctx->hasError) {
        result.errorMessage = ctx->errorMsg;
    } else if (!muxerStarted) {
        result.errorMessage = "No encoded output produced";
    } else {
        result.success = true;
    }

    OH_LOG_INFO(LOG_APP, "=== Done: %{public}s ===", result.success ? "SUCCESS" : result.errorMessage.c_str());
    return result;
}
