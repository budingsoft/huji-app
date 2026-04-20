cmake_minimum_required(VERSION 3.5.0)
project(videoencoder)

set(NATIVERENDER_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR})

# Force output to cmake build dir (NOT intermediates) to avoid hvigor copy-to-self bug
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/lib)

# Collect libyuv sources
file(GLOB LIBYUV_SOURCES "${NATIVERENDER_ROOT_PATH}/libyuv/source/*.cc")

add_library(videoencoder SHARED
    napi_init.cpp
    video_encoder.cpp
    image_loader.cpp
    seal_matcher.cpp
    seal_matcher_v4.cpp
    ${LIBYUV_SOURCES}
)

target_include_directories(videoencoder PUBLIC
    ${NATIVERENDER_ROOT_PATH}
    ${NATIVERENDER_ROOT_PATH}/libyuv/include
)

# Disable all SIMD optimizations to avoid OHOS clang incompatibility
# Pure C fallback is fast enough for 720x720
target_compile_definitions(videoencoder PRIVATE
    LIBYUV_DISABLE_NEON
    LIBYUV_DISABLE_SVE
    LIBYUV_DISABLE_LSX
    LIBYUV_DISABLE_LASX
    LIBYUV_DISABLE_RVV
    LIBYUV_DISABLE_SME
)

# ─── OpenCV for Seal Fingerprint (条件编译) ───
set(OPENCV_OHOS_DIR "${NATIVERENDER_ROOT_PATH}/third_party/opencv_ohos")
if(EXISTS "${OPENCV_OHOS_DIR}/include/opencv4/opencv2/core.hpp")
    message(STATUS "OpenCV found at ${OPENCV_OHOS_DIR}")
    target_compile_definitions(videoencoder PRIVATE HUJI_HAS_OPENCV)
    target_include_directories(videoencoder PRIVATE "${OPENCV_OHOS_DIR}/include/opencv4")

    # 静态链接顺序很重要：features2d → calib3d → flann → imgcodecs → imgproc → core → 3rdparty
    target_link_libraries(videoencoder PRIVATE
        "${OPENCV_OHOS_DIR}/lib/libopencv_features2d.a"
        "${OPENCV_OHOS_DIR}/lib/libopencv_calib3d.a"
        "${OPENCV_OHOS_DIR}/lib/libopencv_flann.a"
        "${OPENCV_OHOS_DIR}/lib/libopencv_imgcodecs.a"
        "${OPENCV_OHOS_DIR}/lib/libopencv_imgproc.a"
        "${OPENCV_OHOS_DIR}/lib/libopencv_core.a"
        "${OPENCV_OHOS_DIR}/lib/opencv4/3rdparty/liblibjpeg-turbo.a"
        "${OPENCV_OHOS_DIR}/lib/opencv4/3rdparty/liblibopenjp2.a"
        "${OPENCV_OHOS_DIR}/lib/opencv4/3rdparty/libtegra_hal.a"
        "${OPENCV_OHOS_DIR}/lib/opencv4/3rdparty/libzlib.a"
    )
else()
    message(STATUS "OpenCV NOT found, seal fingerprint will use stub implementation")
endif()

# ─── ncnn for Seal Fingerprint v4 (条件编译) ───
set(NCNN_OHOS_DIR "${NATIVERENDER_ROOT_PATH}/third_party/ncnn_ohos")
if(EXISTS "${NCNN_OHOS_DIR}/lib/libncnn.a")
    message(STATUS "ncnn found at ${NCNN_OHOS_DIR}")
    target_compile_definitions(videoencoder PRIVATE HUJI_HAS_NCNN)
    target_include_directories(videoencoder PRIVATE "${NCNN_OHOS_DIR}/include")
    target_link_libraries(videoencoder PRIVATE "${NCNN_OHOS_DIR}/lib/libncnn.a")
else()
    message(STATUS "ncnn NOT found, seal v4 will use stub implementation")
endif()

target_link_libraries(videoencoder PUBLIC
    libace_napi.z.so
    libhilog_ndk.z.so
    libnative_media_core.so
    libnative_media_codecbase.so
    libnative_media_venc.so
    libnative_media_avmuxer.so
    libnative_media_avsource.so
    libnative_media_avdemuxer.so
)
