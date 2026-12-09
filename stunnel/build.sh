#!/bin/bash
# stunnel 5.75 を musl ARM + OpenSSL 3.5.10 静的でビルド
set -euo pipefail
VER=${VER:-5.75}
WORK=${WORK:-/root/nb/b1}
SRC=${SRC:-$WORK/stunnel-$VER.tar.gz}
STAGE=${STAGE:-$WORK/stunnel-root}
SSL=${SSL:-/root/nb/inst310/opt}
CROSS=arm-linux-musleabihf-
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

mkdir -p "$WORK"
if [ ! -f "$SRC" ]; then
  for u in \
    "https://www.usenix.org.uk/mirrors/stunnel/archive/5.x/stunnel-$VER.tar.gz" \
    "https://www.stunnel.org/downloads/stunnel-$VER.tar.gz" \
    "https://github.com/mtrojnar/stunnel/archive/refs/tags/stunnel-$VER.tar.gz"; do
    curl -fsSL -o "$SRC" "$u" && break
  done
fi
[ -d "$SSL/lib" ] || { echo "OpenSSL 静的ツリーがありません: $SSL" >&2; exit 1; }

rm -rf "$WORK/stunnel-$VER" "$STAGE"
tar xzf "$SRC" -C "$WORK"
cd "$WORK/stunnel-$VER"

CFLAGS_ARM="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common"

./configure \
  --build=x86_64-linux-gnu --host=arm-linux-musleabihf \
  --prefix=/opt --bindir=/opt/bin --sysconfdir=/etc \
  --with-ssl="$SSL" --with-threads=pthread \
  --disable-libwrap --disable-systemd --disable-fips \
  CC=${CROSS}gcc CFLAGS="$CFLAGS_ARM" \
  LDFLAGS="-static -L$SSL/lib" \
  >/root/nb/b1/stunnel-conf.log 2>&1 || { tail -30 /root/nb/b1/stunnel-conf.log; exit 1; }

make -j1 >/root/nb/b1/stunnel-make.log 2>&1 || { tail -30 /root/nb/b1/stunnel-make.log; exit 1; }

rm -rf "$STAGE"
mkdir -p "$STAGE/opt/bin"
cp -f src/stunnel "$STAGE/opt/bin/" 2>/dev/null || cp -f stunnel "$STAGE/opt/bin/"
${CROSS}strip --strip-all "$STAGE/opt/bin/stunnel"

echo "=== result ==="
file "$STAGE/opt/bin/stunnel"
ls -lh "$STAGE/opt/bin/stunnel"
qemu-arm-static "$STAGE/opt/bin/stunnel" -version 2>&1 | head -3 || true
echo BUILD_OK
