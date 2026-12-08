#!/bin/bash
# Python の拡張用依存 (libffi / sqlite / xz / bzip2) を musl ARM 向けにビルド
set -euo pipefail
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH
CROSS=arm-linux-musleabihf-
PFX=/root/opt/pydeps
SRC=/root/opt/pydeps-src
mkdir -p "$PFX" "$SRC"
cd "$SRC"

# libffi
if [ ! -d libffi-3.4.6 ]; then
  curl -sSL -o libffi.tar.gz https://github.com/libffi/libffi/releases/download/v3.4.6/libffi-3.4.6.tar.gz
  tar xzf libffi.tar.gz
fi
cd libffi-3.4.6
./configure --host=${CROSS%?} --build=x86_64-linux-gnu --prefix="$PFX" \
  --disable-static --enable-shared >/tmp/ffi-conf.log 2>&1
make -j2 >/tmp/ffi-make.log 2>&1
make install >/tmp/ffi-inst.log 2>&1
cd "$SRC"

# sqlite
if [ ! -d sqlite-autoconf-3500400 ]; then
  curl -sSL -o sqlite.tar.gz https://sqlite.org/2025/sqlite-autoconf-3500400.tar.gz || \
  curl -sSL -o sqlite.tar.gz https://sqlite.org/2024/sqlite-autoconf-3460100.tar.gz
  tar xzf sqlite.tar.gz
fi
SQ=$(ls -d sqlite-autoconf-* | head -1)
cd "$SQ"
./configure --host=${CROSS%?} --build=x86_64-linux-gnu --prefix="$PFX" \
  --disable-static --enable-shared >/tmp/sqlite-conf.log 2>&1
make -j2 >/tmp/sqlite-make.log 2>&1
make install >/tmp/sqlite-inst.log 2>&1
cd "$SRC"

# xz (liblzma)
if [ ! -d xz-5.6.4 ]; then
  curl -sSL -o xz.tar.gz https://tukaani.org/xz/xz-5.6.4.tar.gz
  tar xzf xz.tar.gz
fi
cd xz-5.6.4
./configure --host=${CROSS%?} --build=x86_64-linux-gnu --prefix="$PFX" \
  --disable-static --enable-shared --disable-xz --disable-xzdec \
  --disable-lzmadec --disable-lzmainfo --disable-scripts >/tmp/xz-conf.log 2>&1
make -j2 >/tmp/xz-make.log 2>&1
make install >/tmp/xz-inst.log 2>&1
cd "$SRC"

# bzip2
if [ ! -d bzip2-1.0.8 ]; then
  curl -sSL -o bzip2.tar.gz https://sourceware.org/pub/bzip2/bzip2-1.0.8.tar.gz
  tar xzf bzip2.tar.gz
fi
cd bzip2-1.0.8
make -f Makefile-libbz2_so CC=${CROSS}gcc AR=${CROSS}ar RANLIB=${CROSS}ranlib \
  CFLAGS="-Wall -Winline -O2 -fPIC -D_FILE_OFFSET_BITS=64" >/tmp/bz-make.log 2>&1
mkdir -p "$PFX/lib" "$PFX/include"
cp -L libbz2.so.1.0.8 "$PFX/lib/" 2>/dev/null || cp -L libbz2.so.1.0 "$PFX/lib/"
ln -sf libbz2.so.1.0.8 "$PFX/lib/libbz2.so.1.0" 2>/dev/null || true
ln -sf libbz2.so.1.0 "$PFX/lib/libbz2.so" 2>/dev/null || true
cp bzlib.h "$PFX/include/"

echo "=== result ==="
ls "$PFX/lib" | head -12
ls "$PFX/include" | head -8
