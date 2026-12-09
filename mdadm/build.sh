#!/bin/bash
# mdadm 4.3 を musl ARM 静的でビルド (OpenWrt package/utils/mdadm 相当)
set -euo pipefail
VER=${VER:-4.3}
WORK=${WORK:-/root/nb/b1}
SRC=${SRC:-$WORK/mdadm-$VER.tar.xz}
STAGE=${STAGE:-$WORK/mdadm-root}
CROSS=arm-linux-musleabihf-
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

mkdir -p "$WORK"
[ -f "$SRC" ] || curl -fsSL -o "$SRC" "https://www.kernel.org/pub/linux/utils/raid/mdadm/mdadm-$VER.tar.xz"

rm -rf "$WORK/mdadm-$VER" "$STAGE"
tar xJf "$SRC" -C "$WORK"
cd "$WORK/mdadm-$VER"

CFLAGS_ARM="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common -include limits.h -include linux/falloc.h -D_FILE_OFFSET_BITS=64 -DHAVE_STDINT_H -DNO_COROSYNC -DNO_DLM -DUSE_PTHREADS -D_LARGEFILE64_SOURCE"
CXFLAGS_ARM="-DNO_LIBUDEV"

# この機体には /run が無いので、Makefile の既定パスを /var/run に置き換える
sed -i 's#/run/mdadm#/var/run/mdadm#g' Makefile

# NO_LIBUDEV でも udev.c が libudev.h を無条件 include するためガードする
sed -i 's@^#include[[:space:]]*<libudev.h>@#ifndef NO_LIBUDEV\n#include <libudev.h>\n#endif@' udev.c

make mdadm -j1 \
  CC="${CROSS}gcc -static" \
  CXFLAGS="$CFLAGS_ARM $CXFLAGS_ARM" \
  CHECK_RUN_DIR=0 \
  >/root/nb/b1/mdadm-make.log 2>&1 || { tail -30 /root/nb/b1/mdadm-make.log; exit 1; }

rm -rf "$STAGE"
mkdir -p "$STAGE/opt/sbin"
cp -f mdadm "$STAGE/opt/sbin/"
${CROSS}strip --strip-all "$STAGE/opt/sbin/mdadm"

echo "=== result ==="
file "$STAGE/opt/sbin/mdadm"
ls -lh "$STAGE/opt/sbin/mdadm"
qemu-arm-static "$STAGE/opt/sbin/mdadm" --version 2>&1 | head -2 || true
echo BUILD_OK
