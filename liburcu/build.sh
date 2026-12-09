#!/bin/bash
# userspace-rcu (liburcu) を静的ビルド (xfsprogs 依存)
set -euo pipefail
VER=${VER:-0.14.1}
WORK=${WORK:-/root/nb/b1}
SRC=${SRC:-$WORK/userspace-rcu-$VER.tar.bz2}
PREFIX=${PREFIX:-$WORK/urcu-prefix}
CROSS=arm-linux-musleabihf-
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

mkdir -p "$WORK"
[ -f "$SRC" ] || curl -fsSL -o "$SRC" "https://www.lttng.org/files/urcu/userspace-rcu-$VER.tar.bz2"

rm -rf "$WORK/userspace-rcu-$VER" "$PREFIX"
tar xjf "$SRC" -C "$WORK"
cd "$WORK/userspace-rcu-$VER"

./configure \
  --build=x86_64-linux-gnu --host=arm-linux-musleabihf \
  --prefix="$PREFIX" \
  --disable-shared --enable-static \
  CC=${CROSS}gcc \
  CFLAGS="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard" \
  LDFLAGS="-static" \
  >/root/nb/b1/urcu-conf.log 2>&1 || { tail -20 /root/nb/b1/urcu-conf.log; exit 1; }

make -j1 >/root/nb/b1/urcu-make.log 2>&1 || { tail -30 /root/nb/b1/urcu-make.log; exit 1; }
make install >/root/nb/b1/urcu-install.log 2>&1 || { tail -20 /root/nb/b1/urcu-install.log; exit 1; }

echo "=== result ==="
ls -l "$PREFIX/lib/liburcu.a" "$PREFIX/lib/liburcu-common.a" 2>/dev/null
ls "$PREFIX/lib/pkgconfig/"*.pc 2>/dev/null | head
echo BUILD_OK
