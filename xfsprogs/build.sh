#!/bin/bash
# xfsprogs 7.2.1 を musl ARM 静的でビルド (xfs_repair / mkfs.xfs / xfs_db / xfs_growfs)
#   依存: util-linux (libuuid/libblkid) + liburcu + libinih
set -euo pipefail
VER=${VER:-7.2.1}
WORK=${WORK:-/root/nb/b1}
SRC=${SRC:-$WORK/xfsprogs-$VER.tar.xz}
PREFIX=${PREFIX:-$WORK/xfs-deps}
STAGE=${STAGE:-$WORK/xfsprogs-root}
CROSS=arm-linux-musleabihf-
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

UL=$WORK/util-linux-prefix
URCU=$WORK/urcu-prefix
[ -f "$UL/lib/libuuid.a" ] || { echo "util-linux がありません (util-linux/build.sh)" >&2; exit 1; }
[ -f "$URCU/lib/liburcu.a" ] || { echo "liburcu がありません (liburcu/build.sh)" >&2; exit 1; }

# inih (libinih.a と ini.h)
if [ ! -f "$PREFIX/lib/libinih.a" ]; then
  mkdir -p "$WORK"
  [ -f "$WORK/inih-r58.tar.gz" ] || curl -fsSL -o "$WORK/inih-r58.tar.gz" "https://github.com/benhoyt/inih/archive/refs/tags/r58.tar.gz"
  rm -rf "$WORK/inih-r58" "$PREFIX"
  mkdir -p "$PREFIX/lib" "$PREFIX/include"
  tar xzf "$WORK/inih-r58.tar.gz" -C "$WORK"
  cd "$WORK/inih-r58"
  ${CROSS}gcc -O2 -fPIC -c ini.c -o ini.o
  ${CROSS}ar rcs "$PREFIX/lib/libinih.a" ini.o
  cp -f ini.h "$PREFIX/include/"
fi

mkdir -p "$WORK"
[ -f "$SRC" ] || curl -fsSL -o "$SRC" "https://www.kernel.org/pub/linux/utils/fs/xfs/xfsprogs/xfsprogs-$VER.tar.xz"

rm -rf "$WORK/xfsprogs-$VER" "$STAGE"
tar xJf "$SRC" -C "$WORK"
cd "$WORK/xfsprogs-$VER"

# OpenWrt のパッチ (subdirs / posix_memalign / mman / trans_mod_sb の int64_t 化)
for p in "$WORK"/xfs-patches/*.patch; do
  [ -f "$p" ] && patch -p1 < "$p" >/dev/null
done

export PKG_CONFIG_PATH="$UL/lib/pkgconfig:$URCU/lib/pkgconfig:$PREFIX/lib/pkgconfig"

CFLAGS_ARM="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common -DHAVE_MAP_SYNC -D_LARGEFILE64_SOURCE -I$UL/include -I$URCU/include -I$PREFIX/include"

./configure \
  --build=x86_64-linux-gnu --host=arm-linux-musleabihf \
  --prefix=/opt --sbindir=/opt/sbin \
  --disable-gettext --disable-lib64 --disable-librt --disable-scrub --disable-libicu \
  CC=${CROSS}gcc CXX=${CROSS}g++ \
  CFLAGS="$CFLAGS_ARM" \
  CXXFLAGS="$CFLAGS_ARM" \
  LDFLAGS="-static -L$UL/lib -L$URCU/lib -L$PREFIX/lib" \
  >/root/nb/b1/xfs-conf.log 2>&1 || { tail -30 /root/nb/b1/xfs-conf.log; exit 1; }

make -j1 >/root/nb/b1/xfs-make.log 2>&1 || { tail -40 /root/nb/b1/xfs-make.log; exit 1; }

rm -rf "$STAGE"
make install DESTDIR="$STAGE" >/root/nb/b1/xfs-install.log 2>&1 || { tail -30 /root/nb/b1/xfs-install.log; exit 1; }
rm -rf "$STAGE/opt/lib" "$STAGE/opt/include" "$STAGE/opt/share"
${CROSS}strip --strip-all "$STAGE/opt/sbin/"* 2>/dev/null || true

echo "=== result ==="
ls -lh "$STAGE/opt/sbin/"
qemu-arm-static "$STAGE/opt/sbin/xfs_repair" -V 2>&1 | head -2 || true
echo BUILD_OK
