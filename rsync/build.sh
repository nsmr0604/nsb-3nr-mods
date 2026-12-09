#!/bin/bash
# rsync 3.5.2 を musl ARM 静的でビルド
#   OpenWrt net/rsync 3.5.2 の configure を参考 (asm/simd 無効, bundled popt/zlib)
set -euo pipefail
VER=${VER:-3.5.2}
WORK=${WORK:-/root/nb/b1}
SRC=${SRC:-$WORK/rsync-$VER.tar.gz}
STAGE=${STAGE:-$WORK/rsync-root}
CROSS=arm-linux-musleabihf-
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

mkdir -p "$WORK"
[ -f "$SRC" ] || curl -fsSL -o "$SRC" "https://download.samba.org/pub/rsync/src/rsync-$VER.tar.gz"

rm -rf "$WORK/rsync-$VER" "$STAGE"
tar xzf "$SRC" -C "$WORK"
cd "$WORK/rsync-$VER"

CFLAGS_ARM="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common"

./configure \
  --build=x86_64-linux-gnu --host=arm-linux-musleabihf \
  --prefix=/opt --bindir=/opt/bin --sysconfdir=/etc \
  --disable-debug --disable-locale --disable-md2man \
  --disable-asm --disable-simd --disable-roll-simd \
  --disable-openssl --disable-xxhash --disable-zstd --disable-lz4 \
  --disable-idn \
  --disable-iconv --disable-iconv-open \
  --disable-acl-support --disable-xattr-support \
  --with-included-popt --with-included-zlib \
  CC=${CROSS}gcc CFLAGS="$CFLAGS_ARM" LDFLAGS="-static" \
  >/root/nb/b1/rsync-conf.log 2>&1 || { tail -20 /root/nb/b1/rsync-conf.log; exit 1; }

make -j1 >/root/nb/b1/rsync-make.log 2>&1 || { tail -30 /root/nb/b1/rsync-make.log; exit 1; }

rm -rf "$STAGE"
mkdir -p "$STAGE/opt/bin"
cp -f rsync "$STAGE/opt/bin/"
${CROSS}strip --strip-all "$STAGE/opt/bin/rsync"

echo "=== result ==="
file "$STAGE/opt/bin/rsync"
ls -lh "$STAGE/opt/bin/rsync"
qemu-arm-static "$STAGE/opt/bin/rsync" --version 2>&1 | head -2 || true
echo BUILD_OK
