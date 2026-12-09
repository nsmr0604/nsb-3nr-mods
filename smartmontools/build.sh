#!/bin/bash
# smartmontools 7.5 を musl ARM 静的でビルド (smartctl / smartd)
#   OpenWrt utils/smartmontools 7.5 の configure を参考
set -euo pipefail
VER=${VER:-7.5}
WORK=${WORK:-/root/nb/b1}
SRC=${SRC:-$WORK/smartmontools-$VER.tar.gz}
STAGE=${STAGE:-$WORK/smartmontools-root}
CROSS=arm-linux-musleabihf-
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

mkdir -p "$WORK"
[ -f "$SRC" ] || curl -fsSL -o "$SRC" "https://downloads.sourceforge.net/project/smartmontools/smartmontools/$VER/smartmontools-$VER.tar.gz"

rm -rf "$WORK/smartmontools-$VER" "$STAGE"
tar xzf "$SRC" -C "$WORK"
cd "$WORK/smartmontools-$VER"

CFLAGS_ARM="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common"
CXXFLAGS_ARM="$CFLAGS_ARM -fno-rtti"

./configure \
  --build=x86_64-linux-gnu --host=arm-linux-musleabihf \
  --prefix=/opt --sbindir=/opt/sbin --sysconfdir=/etc \
  --disable-nls \
  --disable-fast-lebe \
  --without-gnupg \
  --without-libcap-ng \
  --without-libsystemd \
  --with-cxx11-regex=yes \
  --with-systemdsystemunitdir=no \
  --with-selinux=no \
  CC=${CROSS}gcc CXX=${CROSS}g++ \
  CFLAGS="$CFLAGS_ARM" CXXFLAGS="$CXXFLAGS_ARM" \
  LDFLAGS="-static" \
  >/root/nb/b1/smart-conf.log 2>&1 || { tail -20 /root/nb/b1/smart-conf.log; exit 1; }

make -j1 >/root/nb/b1/smart-make.log 2>&1 || { tail -30 /root/nb/b1/smart-make.log; exit 1; }

rm -rf "$STAGE"
mkdir -p "$STAGE/opt/sbin"
cp -f smartctl smartd "$STAGE/opt/sbin/"
${CROSS}strip --strip-all "$STAGE/opt/sbin/smartctl" "$STAGE/opt/sbin/smartd"

echo "=== result ==="
file "$STAGE/opt/sbin/smartctl"
ls -lh "$STAGE/opt/sbin/"
qemu-arm-static "$STAGE/opt/sbin/smartctl" -V 2>&1 | head -3 || true
echo BUILD_OK
