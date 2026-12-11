#!/usr/bin/env bash
set -euo pipefail

variant=${1:-no-lua}
version=${2:-5.2.1}
prefix=/opt/fluent-bit-static
output=$(realpath -m "${OUTPUT_DIR:-$PWD}")

case "$variant" in
    no-lua) lua=OFF; suffix=static ;;
    luajit) lua=ON; suffix=static-luajit ;;
    *) echo "Usage: $0 [no-lua|luajit] [version]" >&2; exit 1 ;;
esac
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Invalid Fluent Bit version: $version" >&2
    exit 1
fi
if [[ $(uname -m) != x86_64 ]]; then
    echo "The release build requires an x86_64 environment" >&2
    exit 1
fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
curl -fsSL --retry 3 "https://codeload.github.com/fluent/fluent-bit/tar.gz/refs/tags/v$version" \
    --output fluent-bit.tar.gz
tar -xzf fluent-bit.tar.gz

# Restrict pkg-config to the static dependencies so host libraries cannot leak in.
export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig"
unset PKG_CONFIG_PATH
for lib in zlib libzstd openssl; do
    pkg-config --exists "$lib"
done
if [[ $lua == ON ]]; then
    pkg-config --exists luajit
fi

cmake -S "fluent-bit-$version" -B build \
    -DCMAKE_BUILD_TYPE=Release \
    -DFLB_RELEASE=ON \
    -DFLB_DEBUG=OFF \
    -DFLB_SHARED_LIB=OFF \
    -DFLB_TRACE=ON \
    -DFLB_IN_SYSTEMD=OFF \
    -DFLB_CONFIG_YAML=OFF \
    -DFLB_WASM=OFF \
    -DFLB_LUAJIT="$lua" \
    -DFLB_PREFER_SYSTEM_LIB_LUAJIT=ON \
    -DFLB_PREFER_SYSTEM_LIB_ZSTD=ON \
    -DOPENSSL_ROOT_DIR="$prefix" \
    -DOPENSSL_USE_STATIC_LIBS=ON \
    -DZLIB_ROOT="$prefix" \
    -DZLIB_USE_STATIC_LIBS=ON \
    -DCMAKE_PREFIX_PATH="$prefix" \
    -DCMAKE_LIBRARY_PATH="$prefix/lib" \
    -DBUILD_SHARED_LIBS=OFF \
    -DWITH_CURL=OFF \
    -DWITH_PLUGINS=OFF \
    -DCMAKE_EXE_LINKER_FLAGS="-static -static-libgcc -L$prefix/lib -Wl,-Map=fluent-bit.map" \
    -DCMAKE_C_FLAGS="-fcommon"
cmake --build build --target fluent-bit-bin --parallel "${BUILD_JOBS:-$(nproc)}"

binary=build/bin/fluent-bit
elf=$(readelf -lWd "$binary")
if grep -Eq '\b(INTERP|NEEDED)\b' <<< "$elf"; then
    echo "Fluent Bit has a runtime ELF dependency" >&2
    exit 1
fi
for lib in libz.a libzstd.a libssl.a libcrypto.a; do
    grep -m1 -F "$prefix/lib/$lib(" build/src/fluent-bit.map
done
if [[ $lua == ON ]]; then
    grep -m1 -F "$prefix/lib/libluajit-5.1.a(" build/src/fluent-bit.map
fi
"$binary" --version

mkdir -p "$output" fluent-bit-linux-x86_64
cp "$binary" fluent-bit-linux-x86_64/
archive="fluent-bit-$version-linux-x86_64-$suffix.tar.gz"
tar -czf "$output/$archive" fluent-bit-linux-x86_64
cd "$output"
sha256sum "$archive" > "$archive.sha256"
sha512sum "$archive" > "$archive.sha512"
