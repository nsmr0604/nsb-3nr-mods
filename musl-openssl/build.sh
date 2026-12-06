#!/bin/bash
# OpenSSL 3.5.10 (LTS) を musl ARM 共有ライブラリとしてビルドする
#
# 使い方: bash build.sh /path/to/openssl-3.5.10.tar.gz
#   出力: <work>/ssl-shared/opt/{lib,bin,etc,include}
set -euo pipefail

SRC=${1:-openssl-3.5.10.tar.gz}
WORK=${WORK:-$HOME/nb}
OUT=$WORK/ssl-shared

export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

echo "=== 展開 ==="
mkdir -p "$WORK"
cd "$WORK"
rm -rf openssl-3.5.10 "$OUT"
tar xzf "$SRC"
cd openssl-3.5.10

echo "=== Configure (shared) ==="
./Configure linux-armv4 \
  shared no-tests no-legacy \
  --prefix=/opt \
  --openssldir=/opt/etc/ssl \
  --cross-compile-prefix=arm-linux-musleabihf- \
  -O2 -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard \
  2>&1 | tail -8

echo "=== make ==="
make -j4 2>&1 | tail -6

echo "=== install (staging) ==="
make install DESTDIR="$OUT" >/dev/null

echo "=== strip ==="
arm-linux-musleabihf-strip --strip-unneeded \
  "$OUT/opt/lib/libssl.so.3" "$OUT/opt/lib/libcrypto.so.3" "$OUT/opt/bin/openssl" 2>/dev/null || true

echo "=== libatomic (GCC ランタイム) ==="
cp -Lf /root/opt/cross/arm-linux-musleabihf-cross/arm-linux-musleabihf/lib/libatomic.so.1 \
  "$OUT/opt/lib/libatomic.so.1"
arm-linux-musleabihf-strip --strip-unneeded "$OUT/opt/lib/libatomic.so.1" 2>/dev/null || true

echo "=== 結果 ==="
ls -l "$OUT/opt/lib" "$OUT/opt/bin"
echo BUILD_OK
