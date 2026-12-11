#!/usr/bin/env bash
set -euo pipefail

prefix=/opt/fluent-bit-static
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
jobs=${BUILD_JOBS:-$(nproc)}

fetch() {
    curl -fsSL --retry 3 --output source.tar.gz "$1"
    printf '%s  source.tar.gz\n' "$2" | sha256sum --check
    tar -xzf source.tar.gz
}

zlib=1.4
fetch "https://github.com/madler/zlib/releases/download/v$zlib/zlib-$zlib.tar.gz" \
    02dd159783677a749c04adbdd02b55b8a2bcc7e054f51b76b549199a916ad584
(
    cd "zlib-$zlib"
    ./configure --static --prefix="$prefix"
    make -j"$jobs"
    make install
)

zstd=1.6.0
fetch "https://github.com/meta/zstd/releases/download/v$zstd/zstd-$zstd.tar.gz" \
    2ba599ae2a257976278e7e71e998433a387bfd18aa7b78678229fd5d84f5e9b8
cmake -S "zstd-$zstd/build/cmake" -B zstd-build \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix" -DCMAKE_INSTALL_LIBDIR=lib \
    -DZSTD_BUILD_SHARED=OFF -DZSTD_BUILD_STATIC=ON \
    -DZSTD_BUILD_PROGRAMS=OFF -DZSTD_BUILD_TESTS=OFF -DZSTD_BUILD_CONTRIB=OFF
cmake --build zstd-build --parallel "$jobs"
cmake --install zstd-build

openssl=4.1.1
fetch "https://github.com/openssl/openssl/releases/download/openssl-$openssl/openssl-$openssl.tar.gz" \
    cb6a1080edd2f71fd0cf785d57df479fe67998aa166151f407cb50e50db8fc62
(
    cd "openssl-$openssl"
    ./Configure linux-x86_64 no-shared no-module no-tests \
        --prefix="$prefix" --libdir=lib
    make -j"$jobs"
    make install_sw
)

# LuaJIT 2.1 uses rolling releases; pin the verified upstream commit.
luajit=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180
fetch "https://codeload.github.com/LuaJIT/LuaJIT/tar.gz/$luajit" \
    f3d3ac2702e8fac5e7db30d8ac8092e5180113f769d6f5ae0ac88d1f79c2ae9e
(
    cd "LuaJIT-$luajit"
    make -j"$jobs" BUILDMODE=static PREFIX="$prefix"
    make install BUILDMODE=static PREFIX="$prefix"
)
