#!/bin/bash
# OpenSSL 3.5.10 (LTS) を musl ARM 向けにビルドする
#   OpenWrt の package/libs/openssl を参考にしたオプション:
#     shared no-tests no-legacy no-engine
#     -fPIC / -Wl,--as-needed / cortex-a9 + neon
#
# 使い方: bash build.sh [/path/to/openssl-3.5.10.tar.gz]
#   出力: <work>/ssl-shared/opt   (ipk 用: .so + bin + cnf)
#         <work>/inst310/opt     (静的リンク用: .a + include)
set -euo pipefail

SRC=${1:-openssl-3.5.10.tar.gz}
WORK=${WORK:-$HOME/nb}
OUT=$WORK/ssl-shared
STATIC=$WORK/inst310

export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH
CROSS=arm-linux-musleabihf-

echo "=== 展開 ==="
mkdir -p "$WORK"
cd "$WORK"
[ -f "$SRC" ] || { echo "ソースがありません: $SRC" >&2; exit 1; }
rm -rf openssl-3.5.10 "$OUT" "$STATIC"
tar xzf "$SRC"
cd openssl-3.5.10

echo "=== Configure (shared, OpenWrt 相当) ==="
./Configure linux-armv4 \
  shared no-tests no-legacy no-engine \
  --prefix=/opt \
  --openssldir=/opt/etc/ssl \
  --cross-compile-prefix=arm-linux-musleabihf- \
  -O2 -pipe -fPIC -fno-common \
  -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard \
  2>&1 | tail -8

echo "=== make ==="
make -j1 2>&1 | tail -6

echo "=== install (shared staging) ==="
make install_sw install_ssldirs DESTDIR="$OUT" >/dev/null

echo "=== install (static tree) ==="
make install_sw DESTDIR="$STATIC" >/dev/null

echo "=== strip ==="
for d in "$OUT" "$STATIC"; do
  arm-linux-musleabihf-strip --strip-unneeded \
    "$d/opt/lib/libssl.so.3" "$d/opt/lib/libcrypto.so.3" "$d/opt/bin/openssl" 2>/dev/null || true
done

echo "=== 結果 ==="
ls -l "$OUT/opt/lib" "$OUT/opt/bin"
ls -l "$STATIC/opt/lib/libssl.a" "$STATIC/opt/lib/libcrypto.a" "$STATIC/opt/lib/libz.a" 2>/dev/null || true
echo BUILD_OK
