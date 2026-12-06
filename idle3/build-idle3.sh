#!/bin/bash
# idle3-tools 0.9.1 を musl ARM 静的でビルド → ipk 化
set -euo pipefail
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH
CROSS=arm-linux-musleabihf-
W=/root/nb
SRC=/mnt/v/NAS/analysis/idle3
cd "$W"

echo "=== 展開 ==="
rm -rf "$W/idle3-tools-0.9.1"
tar xzf "$SRC/idle3-tools-0.9.1.tgz" -C "$W"
cd "$W/idle3-tools-0.9.1"
ls

echo "=== ビルド (静的) ==="
make clean >/dev/null 2>&1 || true
make CC=${CROSS}gcc CFLAGS="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard" LDFLAGS="-static -s" 2>&1 | tail -8

echo "=== 確認 ==="
file idle3ctl
ls -l idle3ctl
qemu-arm-static ./idle3ctl -V

echo "=== パッケージ ==="
P=/root/pkg-idle3-tools
rm -rf "$P"
mkdir -p "$P/files/usr/sbin"
cp -f idle3ctl "$P/files/usr/sbin/idle3ctl"
chmod 0755 "$P/files/usr/sbin/idle3ctl"
cat > "$P/meta" <<'EOF'
PKG_NAME=idle3-tools
PKG_VERSION=0.9.1-1
PKG_ARCH=arm_cortex-a9_neon
PKG_SECTION=utils
PKG_PRIORITY=optional
PKG_MAINTAINER=nsmr0604
PKG_DEPENDS=
PKG_PROVIDES=
PKG_DESC="idle3ctl (idle3-tools 0.9.1, musl static): read/disable WD IntelliPark idle3 timer. Read-only use recommended."
EOF
rm -rf "$P/out"
sh /mnt/v/NAS/ipk-build/mkpkg.sh "$P" "$P/out"
mkdir -p /mnt/v/NAS/ipk-build/packages/idle3-tools
cp -f "$P/out/"*.ipk /mnt/v/NAS/ipk-build/packages/idle3-tools/
ls -lh /mnt/v/NAS/ipk-build/packages/idle3-tools/*.ipk
echo BUILD_IDLE3_OK
