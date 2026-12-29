#!/usr/bin/env bash
# 只构建渲染所需的编码器、MP4 封装和像素转换。
set -euo pipefail
prefix="$PWD/deps/media"
sources="$prefix/source"
export PKG_CONFIG_PATH="$prefix/lib/pkgconfig"
mkdir -p "$sources"
jobs=${JOBS:-4}

fetch() {
    local repo=$1 rev=$2 name=${1##*/}
    local archive="$sources/$name.tar.gz"
    if [[ ! -f "$archive" ]]; then
        curl -fLsS --retry 3 "https://codeload.github.com/$repo/tar.gz/$rev" -o "$archive.tmp"
        mv "$archive.tmp" "$archive"
    fi
    echo "$3  $archive" | shasum -a 256 -c -
    mkdir -p "deps/$name"
    tar -xzf "$archive" --strip-components=1 -C "deps/$name"
}

if [[ $(uname) == Darwin ]]; then
    platform=(--enable-videotoolbox --enable-encoder=h264_videotoolbox)
    output=(-dynamiclib -o src/video/dakumi_video.dylib)
else
    platform=(--enable-ffnvcodec --enable-nvenc --enable-encoder=h264_nvenc)
    output=(-shared -Wl,-z,defs,--exclude-libs,ALL -o src/video/dakumi_video.so)
fi
if [[ ! -f "$prefix/complete" ]]; then
    fetch mirror/x264 31e19f92f00c7003fa115047ce50978bc98c3a0d d053c9d86988d6bc78237ca5205865c5ddf99c98ef4cd9927eec8f6d388f6dd9
    fetch FFmpeg/FFmpeg f46e514491172d15bd74b4abb1814cd2f05a763e 1fa39b5a6ae9ac02c2cf280ec5cc8321a0dd0b9ab34b6c73133cafccaf5dfa79
    if [[ $(uname) == Linux ]]; then
        fetch FFmpeg/nv-codec-headers c69278340ab1d5559c7d7bf0edf615dc33ddbba7 0d06ccc7410671e8ea075f29abb7c1f6c793574d8c768dc1bc96b142797b6628
        make -C deps/nv-codec-headers PREFIX="$prefix" install
    fi
    x264_flags=(--disable-opencl)
    if [[ $(uname -m) == x86_64 ]] && ! command -v nasm >/dev/null; then
        x264_flags+=(--disable-asm)
        platform+=(--disable-x86asm)
    fi
    (cd deps/x264
     ./configure --prefix="$prefix" --enable-static --enable-pic --disable-cli "${x264_flags[@]}"
     make -j"$jobs"
     make install)
    (cd deps/FFmpeg
     ./configure --prefix="$prefix" --disable-everything --disable-autodetect \
         --disable-network --disable-doc --disable-debug --disable-programs \
         --disable-avdevice --disable-avfilter --disable-swresample --disable-postproc \
         --enable-pic --enable-static --disable-shared --enable-pthreads \
         --pkg-config-flags=--static --enable-gpl --enable-libx264 \
         --enable-encoder=libx264,aac --enable-muxer=mp4 --enable-protocol=file "${platform[@]}"
     if [[ $(uname) == Darwin ]]; then
         grep -q '^#define CONFIG_H264_VIDEOTOOLBOX_ENCODER 1' config_components.h
     else
         grep -q '^#define CONFIG_H264_NVENC_ENCODER 1' config_components.h
     fi
     make -j"$jobs"
     make install)
    cp deps/FFmpeg/COPYING.GPLv2 "$sources/"
    touch "$prefix/complete"
fi
cc -O3 -fPIC -I"$prefix/include" src/video/encoder.c "${output[@]}" \
    $(pkg-config --static --libs libavformat libavcodec libswscale libavutil)
