#!/bin/bash
# quickjs-ng を musl ARM 向けに「動的」ビルドして ipk にする
#  - libc は /lib/ld-musl-armhf.so.1 (musl-runtime) に動的リンク
#  - libatomic は libatomic パッケージ (/opt/lib) から動的リンク
#  - OpenWrt の lang/quickjs に合わせ -D_GNU_SOURCE を付与、ARM 向けに最適化
set -euo pipefail

VER=0.18.0
TAG=v${VER}
PKGVER=6
CROSS=/root/opt/cross/arm-linux-musleabihf-cross/bin/arm-linux-musleabihf-
SRC=${SRC:-/root/opt/quickjs-ng/quickjs-${TAG}}
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${OUT:-$HERE/../feed/bin}
PKG=quickjs-ng
ARCH=arm_cortex-a9_neon
CFLAGS_ARM="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common -D_GNU_SOURCE -D_FILE_OFFSET_BITS=64"

[ -x "${CROSS}gcc" ] || { echo "cross gcc がありません" >&2; exit 1; }

if [ ! -d "$SRC" ]; then
  mkdir -p "$(dirname "$SRC")"
  curl -sSL -o /tmp/qjs-ng.tar.gz "https://api.github.com/repos/quickjs-ng/quickjs/tarball/${TAG}"
  mkdir -p "$SRC"
  tar xzf /tmp/qjs-ng.tar.gz -C "$SRC" --strip-components=1
fi

cd "$SRC"
# std/os/bjson を既定でグローバルにする (upstream は --std 指定が必要)
sed -i 's/int load_std = 0;/int load_std = 1;/' qjs.c
rm -rf build-dyn
cmake -B build-dyn \
  -DCMAKE_SYSTEM_NAME=Linux \
  -DCMAKE_SYSTEM_PROCESSOR=arm \
  -DCMAKE_C_COMPILER="${CROSS}gcc" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_FLAGS="$CFLAGS_ARM" \
  -DCMAKE_C_STANDARD_LIBRARIES="-latomic" \
  -DQJS_BUILD_EXAMPLES=OFF
cmake --build build-dyn -j1
"${CROSS}strip" build-dyn/qjs build-dyn/qjsc
readelf -l build-dyn/qjs | grep -A1 INTERP
readelf -d build-dyn/qjs | grep NEEDED

W=$(mktemp -d /tmp/pkg-qjs.XXXXXX)
mkdir -p "$W/data/opt/bin" "$W/control"
cp build-dyn/qjs build-dyn/qjsc "$W/data/opt/bin/"
chmod 0755 "$W/data/opt/bin/qjs" "$W/data/opt/bin/qjsc"
SZ=$(du -sk "$W/data" | awk '{print $1}')

cat > "$W/control/control" <<EOF
Package: ${PKG}
Version: ${VER}-${PKGVER}
Depends: musl-runtime, libatomic
Source: https://github.com/quickjs-ng/quickjs
Section: utils
Priority: optional
Maintainer: nsmr0604
Architecture: ${ARCH}
Installed-Size: ${SZ}
Description: QuickJS-ng ${VER} (dynamic musl ARM, /opt/bin). std/os/bjson enabled by default.
EOF
cat > "$W/control/postinst" <<'EOF'
#!/bin/sh
/opt/bin/qjs --version 2>/dev/null | sed 's/^/quickjs-ng: /'
exit 0
EOF
chmod 0755 "$W/control/postinst"
( cd "$W/data" && tar czf ../data.tar.gz . )
( cd "$W/control" && tar czf ../control.tar.gz ./control ./postinst )
( cd "$W" && echo 2.0 > debian-binary && ar rc "${PKG}_${VER}-${PKGVER}_${ARCH}.ipk" debian-binary control.tar.gz data.tar.gz )
mkdir -p "$OUT"
cp "$W/${PKG}_${VER}-${PKGVER}_${ARCH}.ipk" "$OUT/"
rm -rf "$W"
rm -f "$OUT/${PKG}_${VER}-5_${ARCH}.ipk"
ls -l "$OUT/${PKG}_${VER}-${PKGVER}_${ARCH}.ipk"
