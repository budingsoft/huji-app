#include "video_encoder.h"
#include "seal_matcher.h"
#include "seal_matcher_v4.h"
#include <napi/native_api.h>
#include <hilog/log.h>
#include <string>
#include <vector>
#include <functional>
#include <cstring>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>

#undef LOG_TAG
#define LOG_TAG "HuJi.NAPI"

// Async work context
struct EncodeWorkData {
    // Input
    EncodeConfig config;
    napi_threadsafe_function tsfn = nullptr;

    // Output
    EncodeResultNative result;

    // Promise
    napi_deferred deferred = nullptr;
    napi_async_work work = nullptr;
};

// Progress callback from C++ → JS (runs on JS thread via threadsafe function)
static void ProgressCallJS(napi_env env, napi_value jsCb, void* context, void* data) {
    (void)context;
    if (!env || !jsCb || !data) return;

    int32_t* vals = static_cast<int32_t*>(data);
    int32_t current = vals[0];
    int32_t total = vals[1];
    delete[] vals;

    napi_value args[2];
    napi_create_int32(env, current, &args[0]);
    napi_create_int32(env, total, &args[1]);
    napi_value undefined;
    napi_get_undefined(env, &undefined);
    napi_call_function(env, undefined, jsCb, 2, args, nullptr);
}

// Execute on worker thread
static void EncodeExecute(napi_env env, void* data) {
    (void)env;
    auto* workData = static_cast<EncodeWorkData*>(data);

    ProgressCallback progressCb = nullptr;
    if (workData->tsfn) {
        progressCb = [workData](int32_t current, int32_t total) {
            int32_t* vals = new int32_t[2];
            vals[0] = current;
            vals[1] = total;
            napi_call_threadsafe_function(workData->tsfn, vals, napi_tsfn_nonblocking);
        };
    }

    workData->result = EncodeImagesToMp4(workData->config, progressCb);
}

// Complete on JS thread
static void EncodeComplete(napi_env env, napi_status status, void* data) {
    auto* workData = static_cast<EncodeWorkData*>(data);

    if (workData->tsfn) {
        napi_release_threadsafe_function(workData->tsfn, napi_tsfn_release);
    }

    // Build result object
    napi_value resultObj;
    napi_create_object(env, &resultObj);

    napi_value successVal;
    napi_get_boolean(env, workData->result.success, &successVal);
    napi_set_named_property(env, resultObj, "success", successVal);

    napi_value pathVal;
    napi_create_string_utf8(env, workData->result.outputPath.c_str(),
                             workData->result.outputPath.size(), &pathVal);
    napi_set_named_property(env, resultObj, "outputPath", pathVal);

    if (!workData->result.errorMessage.empty()) {
        napi_value errVal;
        napi_create_string_utf8(env, workData->result.errorMessage.c_str(),
                                 workData->result.errorMessage.size(), &errVal);
        napi_set_named_property(env, resultObj, "errorMessage", errVal);
    }

    if (workData->result.success) {
        napi_resolve_deferred(env, workData->deferred, resultObj);
    } else {
        // Reject with an Error object containing the message
        napi_value errMsg;
        std::string msg = workData->result.errorMessage.empty() ? "Video encoding failed" : workData->result.errorMessage;
        napi_create_string_utf8(env, msg.c_str(), msg.size(), &errMsg);
        napi_value error;
        napi_create_error(env, nullptr, errMsg, &error);
        napi_reject_deferred(env, workData->deferred, error);
    }

    napi_delete_async_work(env, workData->work);
    delete workData;
}

// Helper: get string property from JS object
static std::string GetStringProp(napi_env env, napi_value obj, const char* key) {
    napi_value val;
    if (napi_get_named_property(env, obj, key, &val) != napi_ok) return "";
    size_t len = 0;
    napi_get_value_string_utf8(env, val, nullptr, 0, &len);
    if (len == 0) return "";
    std::string str(len, '\0');
    napi_get_value_string_utf8(env, val, &str[0], len + 1, &len);
    return str;
}

// Helper: get int32 property with default
static int32_t GetInt32Prop(napi_env env, napi_value obj, const char* key, int32_t def) {
    napi_value val;
    bool has = false;
    napi_has_named_property(env, obj, key, &has);
    if (!has) return def;
    napi_get_named_property(env, obj, key, &val);
    int32_t out = def;
    napi_get_value_int32(env, val, &out);
    return out;
}

// Helper: get int64 property with default
static int64_t GetInt64Prop(napi_env env, napi_value obj, const char* key, int64_t def) {
    napi_value val;
    bool has = false;
    napi_has_named_property(env, obj, key, &has);
    if (!has) return def;
    napi_get_named_property(env, obj, key, &val);
    int64_t out = def;
    napi_get_value_int64(env, val, &out);
    return out;
}

// Main NAPI function: encodeVideo(options, progressCallback?) -> Promise<EncodeResult>
static napi_value EncodeVideoNapi(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value args[2];
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);

    if (argc < 1) {
        napi_throw_error(env, nullptr, "encodeVideo requires at least 1 argument");
        return nullptr;
    }

    auto* workData = new EncodeWorkData();

    // Parse options
    napi_value options = args[0];
    workData->config.outputPath = GetStringProp(env, options, "outputPath");
    workData->config.width = GetInt32Prop(env, options, "width", 720);
    workData->config.height = GetInt32Prop(env, options, "height", 720);
    workData->config.fps = GetInt32Prop(env, options, "fps", 30);
    workData->config.bitrate = GetInt64Prop(env, options, "bitrate", 3000000);
    workData->config.framesPerImage = GetInt32Prop(env, options, "framesPerImage", 45);
    workData->config.crossFadeFrames = GetInt32Prop(env, options, "crossFadeFrames", 8);
    workData->config.bgmPath = GetStringProp(env, options, "bgmPath");

    // Parse imagePaths array
    napi_value pathsVal;
    napi_get_named_property(env, options, "imagePaths", &pathsVal);
    uint32_t pathCount = 0;
    napi_get_array_length(env, pathsVal, &pathCount);
    for (uint32_t i = 0; i < pathCount; i++) {
        napi_value elem;
        napi_get_element(env, pathsVal, i, &elem);
        size_t len = 0;
        napi_get_value_string_utf8(env, elem, nullptr, 0, &len);
        std::string path(len, '\0');
        napi_get_value_string_utf8(env, elem, &path[0], len + 1, &len);
        workData->config.imagePaths.push_back(path);
    }

    // Parse progress callback (optional, args[1])
    if (argc >= 2) {
        napi_valuetype type;
        napi_typeof(env, args[1], &type);
        if (type == napi_function) {
            napi_value resourceName;
            napi_create_string_utf8(env, "encodeProgress", NAPI_AUTO_LENGTH, &resourceName);
            napi_create_threadsafe_function(env, args[1], nullptr, resourceName,
                                             0, 1, nullptr, nullptr, nullptr,
                                             ProgressCallJS, &workData->tsfn);
        }
    }

    // Create Promise
    napi_value promise;
    napi_create_promise(env, &workData->deferred, &promise);

    // Create async work
    napi_value workName;
    napi_create_string_utf8(env, "encodeVideo", NAPI_AUTO_LENGTH, &workName);
    napi_create_async_work(env, nullptr, workName,
                            EncodeExecute, EncodeComplete,
                            workData, &workData->work);
    napi_queue_async_work(env, workData->work);

    return promise;
}

// ─── FastStart: move moov atom before mdat ───

struct Mp4Atom {
    uint32_t size;
    char type[5];
    int64_t offset;
};

static bool ApplyFastStartImpl(const std::string& path) {
    // Read entire file
    int fd = open(path.c_str(), O_RDONLY);
    if (fd < 0) return false;
    struct stat st;
    fstat(fd, &st);
    size_t fileSize = st.st_size;
    std::vector<uint8_t> data(fileSize);
    read(fd, data.data(), fileSize);
    close(fd);

    // Scan top-level atoms
    int64_t moovOff = -1, moovSz = 0;
    int64_t mdatOff = -1, mdatSz = 0;
    size_t pos = 0;
    while (pos + 8 <= fileSize) {
        uint32_t sz = (data[pos] << 24) | (data[pos+1] << 16) | (data[pos+2] << 8) | data[pos+3];
        char type[5] = { (char)data[pos+4], (char)data[pos+5], (char)data[pos+6], (char)data[pos+7], 0 };
        if (sz < 8) break;
        if (strcmp(type, "moov") == 0) { moovOff = pos; moovSz = sz; }
        if (strcmp(type, "mdat") == 0) { mdatOff = pos; mdatSz = sz; }
        pos += sz;
    }

    if (moovOff < 0 || mdatOff < 0 || moovOff < mdatOff) {
        OH_LOG_INFO(LOG_APP, "FastStart: already ok or no moov/mdat");
        return true; // Already good
    }

    OH_LOG_INFO(LOG_APP, "FastStart: moov@%{public}lld(%{public}lld) mdat@%{public}lld",
                (long long)moovOff, (long long)moovSz, (long long)mdatOff);

    // Fix stco/co64 offsets in moov (add moovSz to all chunk offsets)
    // Recursive scan of moov sub-atoms
    std::function<void(size_t, size_t)> fixOffsets = [&](size_t start, size_t end) {
        size_t p = start + 8; // skip atom header
        while (p + 8 <= end) {
            uint32_t asz = (data[p] << 24) | (data[p+1] << 16) | (data[p+2] << 8) | data[p+3];
            if (asz < 8 || p + asz > end) break;
            char atype[5] = { (char)data[p+4], (char)data[p+5], (char)data[p+6], (char)data[p+7], 0 };

            if (strcmp(atype, "stco") == 0) {
                uint32_t count = (data[p+12] << 24) | (data[p+13] << 16) | (data[p+14] << 8) | data[p+15];
                for (uint32_t i = 0; i < count; i++) {
                    size_t off = p + 16 + i * 4;
                    if (off + 4 > end) break;
                    uint32_t val = (data[off] << 24) | (data[off+1] << 16) | (data[off+2] << 8) | data[off+3];
                    val += (uint32_t)moovSz;
                    data[off] = (val >> 24) & 0xFF;
                    data[off+1] = (val >> 16) & 0xFF;
                    data[off+2] = (val >> 8) & 0xFF;
                    data[off+3] = val & 0xFF;
                }
            } else if (strcmp(atype, "co64") == 0) {
                uint32_t count = (data[p+12] << 24) | (data[p+13] << 16) | (data[p+14] << 8) | data[p+15];
                for (uint32_t i = 0; i < count; i++) {
                    size_t off = p + 16 + i * 8;
                    if (off + 8 > end) break;
                    // Add moovSz to 64-bit value
                    uint64_t val = 0;
                    for (int b = 0; b < 8; b++) val = (val << 8) | data[off + b];
                    val += moovSz;
                    for (int b = 7; b >= 0; b--) { data[off + b] = val & 0xFF; val >>= 8; }
                }
            } else if (strcmp(atype, "trak") == 0 || strcmp(atype, "mdia") == 0 ||
                       strcmp(atype, "minf") == 0 || strcmp(atype, "stbl") == 0) {
                fixOffsets(p, p + asz);
            }
            p += asz;
        }
    };
    fixOffsets(moovOff, moovOff + moovSz);

    // Write: header(before mdat) + moov(fixed) + mdat...(everything from mdatOff to moovOff)
    int outFd = open(path.c_str(), O_CREAT | O_WRONLY | O_TRUNC, 0644);
    if (outFd < 0) return false;
    write(outFd, data.data(), mdatOff);                           // ftyp + free etc
    write(outFd, data.data() + moovOff, moovSz);                  // moov (fixed offsets)
    write(outFd, data.data() + mdatOff, moovOff - mdatOff);       // mdat
    close(outFd);

    OH_LOG_INFO(LOG_APP, "FastStart: done, new size %{public}lld",
                (long long)(mdatOff + moovSz + (moovOff - mdatOff)));
    return true;
}

static napi_value ApplyFastStartNapi(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value args[1];
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    if (argc < 1) {
        napi_throw_error(env, nullptr, "applyFastStart requires filePath argument");
        return nullptr;
    }
    std::string path = GetStringProp(env, args[0], nullptr);
    // GetStringProp expects object+key, need direct string extraction
    size_t len = 0;
    napi_get_value_string_utf8(env, args[0], nullptr, 0, &len);
    std::string filePath(len, '\0');
    napi_get_value_string_utf8(env, args[0], &filePath[0], len + 1, &len);

    bool ok = ApplyFastStartImpl(filePath);
    if (!ok) {
        napi_throw_error(env, nullptr, "FastStart failed");
    }
    napi_value undefined;
    napi_get_undefined(env, &undefined);
    return undefined;
}

// ─── Seal Fingerprint NAPI ───

struct SealExtractWork {
    std::string imagePath;
    SealDescriptorData result;
    napi_deferred deferred = nullptr;
    napi_async_work work = nullptr;
};

static void SealExtractExecute(napi_env env, void* data) {
    (void)env;
    auto* w = static_cast<SealExtractWork*>(data);
    w->result = ExtractSealFingerprint(w->imagePath);
}

static void SealExtractComplete(napi_env env, napi_status status, void* data) {
    auto* w = static_cast<SealExtractWork*>(data);

    napi_value resultObj;
    napi_create_object(env, &resultObj);

    // keypointCount
    napi_value kpCount;
    napi_create_int32(env, w->result.keypointCount, &kpCount);
    napi_set_named_property(env, resultObj, "keypointCount", kpCount);

    // imageWidth, imageHeight
    napi_value imgW, imgH;
    napi_create_int32(env, w->result.imageWidth, &imgW);
    napi_create_int32(env, w->result.imageHeight, &imgH);
    napi_set_named_property(env, resultObj, "imageWidth", imgW);
    napi_set_named_property(env, resultObj, "imageHeight", imgH);

    // keypointsFlat → Float32Array
    if (!w->result.keypointsFlat.empty()) {
        size_t byteLen = w->result.keypointsFlat.size() * sizeof(float);
        void* bufData = nullptr;
        napi_value arrayBuffer;
        napi_create_arraybuffer(env, byteLen, &bufData, &arrayBuffer);
        memcpy(bufData, w->result.keypointsFlat.data(), byteLen);
        napi_value typedArray;
        napi_create_typedarray(env, napi_float32_array, w->result.keypointsFlat.size(),
                               arrayBuffer, 0, &typedArray);
        napi_set_named_property(env, resultObj, "keypointsFlat", typedArray);
    }

    // descriptorsFlat → Float32Array
    if (!w->result.descriptorsFlat.empty()) {
        size_t byteLen = w->result.descriptorsFlat.size() * sizeof(float);
        void* bufData = nullptr;
        napi_value arrayBuffer;
        napi_create_arraybuffer(env, byteLen, &bufData, &arrayBuffer);
        memcpy(bufData, w->result.descriptorsFlat.data(), byteLen);
        napi_value typedArray;
        napi_create_typedarray(env, napi_float32_array, w->result.descriptorsFlat.size(),
                               arrayBuffer, 0, &typedArray);
        napi_set_named_property(env, resultObj, "descriptorsFlat", typedArray);
    }

    napi_resolve_deferred(env, w->deferred, resultObj);
    napi_delete_async_work(env, w->work);
    delete w;
}

// extractSealFingerprint(imagePath: string): Promise<SealDescriptor>
static napi_value ExtractSealFingerprintNapi(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value args[1];
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);

    if (argc < 1) {
        napi_throw_error(env, nullptr, "extractSealFingerprint requires imagePath");
        return nullptr;
    }

    size_t len = 0;
    napi_get_value_string_utf8(env, args[0], nullptr, 0, &len);
    std::string path(len, '\0');
    napi_get_value_string_utf8(env, args[0], &path[0], len + 1, &len);

    auto* w = new SealExtractWork();
    w->imagePath = path;

    napi_value promise;
    napi_create_promise(env, &w->deferred, &promise);

    napi_value workName;
    napi_create_string_utf8(env, "extractSealFingerprint", NAPI_AUTO_LENGTH, &workName);
    napi_create_async_work(env, nullptr, workName,
                           SealExtractExecute, SealExtractComplete, w, &w->work);
    napi_queue_async_work(env, w->work);

    return promise;
}

// compareSealFingerprints(descA, descB): MatchResult (同步，数据已在内存)
static napi_value CompareSealFingerprintsNapi(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value args[2];
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);

    if (argc < 2) {
        napi_throw_error(env, nullptr, "compareSealFingerprints requires 2 descriptors");
        return nullptr;
    }

    auto readDesc = [&](napi_value obj) -> SealDescriptorData {
        SealDescriptorData d;
        d.keypointCount = GetInt32Prop(env, obj, "keypointCount", 0);
        d.imageWidth = GetInt32Prop(env, obj, "imageWidth", 0);
        d.imageHeight = GetInt32Prop(env, obj, "imageHeight", 0);

        // keypointsFlat
        napi_value kpVal;
        napi_get_named_property(env, obj, "keypointsFlat", &kpVal);
        napi_typedarray_type type;
        size_t kpLen = 0;
        void* kpData = nullptr;
        napi_value kpBuf;
        size_t kpOffset;
        napi_status st = napi_get_typedarray_info(env, kpVal, &type, &kpLen, &kpData, &kpBuf, &kpOffset);
        if (st == napi_ok && kpData && kpLen > 0) {
            float* ptr = static_cast<float*>(kpData);
            d.keypointsFlat.assign(ptr, ptr + kpLen);
        }

        // descriptorsFlat
        napi_value desVal;
        napi_get_named_property(env, obj, "descriptorsFlat", &desVal);
        size_t desLen = 0;
        void* desData = nullptr;
        napi_value desBuf;
        size_t desOffset;
        st = napi_get_typedarray_info(env, desVal, &type, &desLen, &desData, &desBuf, &desOffset);
        if (st == napi_ok && desData && desLen > 0) {
            float* ptr = static_cast<float*>(desData);
            d.descriptorsFlat.assign(ptr, ptr + desLen);
        }

        return d;
    };

    SealDescriptorData descA = readDesc(args[0]);
    SealDescriptorData descB = readDesc(args[1]);

    SealMatchResult match = CompareSealFingerprints(descA, descB);

    // 构建返回对象
    napi_value resultObj;
    napi_create_object(env, &resultObj);

    napi_value v;
    napi_create_int32(env, match.ratioPass, &v);
    napi_set_named_property(env, resultObj, "ratioPass", v);

    napi_create_int32(env, match.ransacInliers, &v);
    napi_set_named_property(env, resultObj, "ransacInliers", v);

    napi_create_int32(env, match.totalKeypoints, &v);
    napi_set_named_property(env, resultObj, "totalKeypoints", v);

    napi_get_boolean(env, match.isSamePot, &v);
    napi_set_named_property(env, resultObj, "isSamePot", v);

    napi_create_string_utf8(env, match.confidence.c_str(), match.confidence.size(), &v);
    napi_set_named_property(env, resultObj, "confidence", v);

    return resultObj;
}

// ─── Seal Fingerprint v4 (XFeat + SSIM) NAPI ───

// sealEngineInit(paramPath: string): number (同步, 应用启动时调用一次)
static napi_value SealEngineInitNapi(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value args[1];
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    if (argc < 1) {
        napi_throw_error(env, nullptr, "sealEngineInit requires paramPath");
        return nullptr;
    }
    size_t len = 0;
    napi_get_value_string_utf8(env, args[0], nullptr, 0, &len);
    std::string path(len, '\0');
    napi_get_value_string_utf8(env, args[0], &path[0], len + 1, &len);

    int ret = SealEngineInit(path);

    napi_value result;
    napi_create_int32(env, ret, &result);
    return result;
}

// sealCompareV4 异步工作上下文
struct SealCompareV4Work {
    std::string path1;
    std::string path2;
    float threshold;
    int focalLen35mm1 = 0;
    int focalLen35mm2 = 0;
    SealMatchResultV4 result;
    napi_deferred deferred = nullptr;
    napi_async_work work = nullptr;
};

static void SealCompareV4Execute(napi_env env, void* data) {
    (void)env;
    auto* w = static_cast<SealCompareV4Work*>(data);
    w->result = SealCompareImages(w->path1, w->path2, w->threshold,
                                   w->focalLen35mm1, w->focalLen35mm2);
}

static void SealCompareV4Complete(napi_env env, napi_status status, void* data) {
    auto* w = static_cast<SealCompareV4Work*>(data);
    napi_value obj;
    napi_create_object(env, &obj);

    napi_value v;
    napi_get_boolean(env, w->result.aligned, &v);
    napi_set_named_property(env, obj, "aligned", v);

    napi_create_double(env, w->result.ssim, &v);
    napi_set_named_property(env, obj, "ssim", v);

    napi_create_double(env, w->result.normResidual, &v);
    napi_set_named_property(env, obj, "normResidual", v);

    napi_get_boolean(env, w->result.isSamePot, &v);
    napi_set_named_property(env, obj, "isSamePot", v);

    napi_create_string_utf8(env, w->result.confidence.c_str(),
                             w->result.confidence.size(), &v);
    napi_set_named_property(env, obj, "confidence", v);

    napi_create_int32(env, w->result.inliers, &v);
    napi_set_named_property(env, obj, "inliers", v);

    napi_create_int32(env, w->result.texturePixels, &v);
    napi_set_named_property(env, obj, "texturePixels", v);

    napi_resolve_deferred(env, w->deferred, obj);
    napi_delete_async_work(env, w->work);
    delete w;
}

// sealCompareV4(path1, path2, threshold?, focalLen35mm1?, focalLen35mm2?): Promise<SealMatchResultV4>
static napi_value SealCompareV4Napi(napi_env env, napi_callback_info info) {
    size_t argc = 5;
    napi_value args[5];
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    if (argc < 2) {
        napi_throw_error(env, nullptr, "sealCompareV4 requires path1 and path2");
        return nullptr;
    }

    auto getString = [&](napi_value val) -> std::string {
        size_t len = 0;
        napi_get_value_string_utf8(env, val, nullptr, 0, &len);
        std::string s(len, '\0');
        napi_get_value_string_utf8(env, val, &s[0], len + 1, &len);
        return s;
    };

    auto* w = new SealCompareV4Work();
    w->path1 = getString(args[0]);
    w->path2 = getString(args[1]);
    w->threshold = 0.48f;
    if (argc >= 3) {
        napi_get_value_double(env, args[2], (double*)&w->threshold);
    }
    if (argc >= 4) {
        int32_t v = 0;
        napi_get_value_int32(env, args[3], &v);
        w->focalLen35mm1 = v;
    }
    if (argc >= 5) {
        int32_t v = 0;
        napi_get_value_int32(env, args[4], &v);
        w->focalLen35mm2 = v;
    }

    napi_value promise;
    napi_create_promise(env, &w->deferred, &promise);

    napi_value workName;
    napi_create_string_utf8(env, "sealCompareV4", NAPI_AUTO_LENGTH, &workName);
    napi_create_async_work(env, nullptr, workName,
                           SealCompareV4Execute, SealCompareV4Complete, w, &w->work);
    napi_queue_async_work(env, w->work);
    return promise;
}

// Module init
static napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor desc[] = {
        {"encodeVideo", nullptr, EncodeVideoNapi, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"applyFastStart", nullptr, ApplyFastStartNapi, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"extractSealFingerprint", nullptr, ExtractSealFingerprintNapi, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"compareSealFingerprints", nullptr, CompareSealFingerprintsNapi, nullptr, nullptr, nullptr, napi_default, nullptr},
        // v4 API
        {"sealEngineInit", nullptr, SealEngineInitNapi, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"sealCompareV4", nullptr, SealCompareV4Napi, nullptr, nullptr, nullptr, napi_default, nullptr},
    };
    napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
    return exports;
}

static napi_module g_module = {
    .nm_version = 1,
    .nm_flags = 0,
    .nm_filename = nullptr,
    .nm_register_func = Init,
    .nm_modname = "videoencoder",
    .nm_priv = nullptr,
    .reserved = {0}
};

extern "C" __attribute__((constructor)) void RegisterModule(void) {
    napi_module_register(&g_module);
}
