#!/bin/bash
# util-linux 2.40.4 から libuuid / libblkid (静的) だけを作る
#   e2fsprogs / xfsprogs の依存用
set -euo pipefail
VER=${VER:-2.40.4}
WORK=${WORK:-/root/nb/b1}
SRC=${SRC:-$WORK/util-linux-$VER.tar.xz}
PREFIX=${PREFIX:-$WORK/util-linux-prefix}
CROSS=arm-linux-musleabihf-
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

mkdir -p "$WORK"
[ -f "$SRC" ] || curl -fsSL -o "$SRC" "https://www.kernel.org/pub/linux/utils/util-linux/v${VER%.*}/util-linux-$VER.tar.xz"

rm -rf "$WORK/util-linux-$VER" "$PREFIX"
tar xJf "$SRC" -C "$WORK"
cd "$WORK/util-linux-$VER"

./configure \
  --build=x86_64-linux-gnu --host=arm-linux-musleabihf \
  --prefix="$PREFIX" \
  --disable-shared --enable-static \
  --disable-all-programs --enable-libuuid --enable-libblkid \
  --without-python --disable-nls --disable-pam \
  --disable-systemd --disable-udev --disable-bash-completion \
  --disable-asciidoc \
  CC=${CROSS}gcc \
  CFLAGS="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common" \
  LDFLAGS="-static" \
  >/root/nb/b1/util-linux-conf.log 2>&1 || { tail -20 /root/nb/b1/util-linux-conf.log; exit 1; }

make -j1 >/root/nb/b1/util-linux-make.log 2>&1 || { tail -30 /root/nb/b1/util-linux-make.log; exit 1; }
make install >/root/nb/b1/util-linux-install.log 2>&1 || { tail -20 /root/nb/b1/util-linux-install.log; exit 1; }

echo "=== result ==="
ls -l "$PREFIX/lib/libuuid.a" "$PREFIX/lib/libblkid.a"
ls -l "$PREFIX/lib/pkgconfig/"*.pc 2>/dev/null | head
echo BUILD_OK
