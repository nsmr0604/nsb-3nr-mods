#!/bin/bash
# ビルド済み nginx を ipk にパッケージする (WSL 内でモードを正しく保つ)
set -euo pipefail

PKGSRC=/mnt/v/NAS/ipk-build/packages/nginx
WORK=/root/pkg-nginx
mkdir -p "$WORK"
rm -rf "$WORK"/*
cp -a "$PKGSRC"/. "$WORK"/

# バイナリを配置
cp /root/nb/nginx-1.28.0/objs/nginx "$WORK/files/usr/sbin/nginx"

# モードを整える (drvfs は 0777 になるため)
chmod 0755 "$WORK/files/usr/sbin/nginx" "$WORK/files/etc/init.d/nginx" "$WORK/postinst"
chmod 0644 "$WORK/files/etc/nginx/"* "$WORK/meta" "$WORK/conffiles"
[ -f "$WORK/preinst" ] && chmod 0755 "$WORK/preinst" || true

echo "=== パッケージ内容 ==="
find "$WORK/files" -type f | sed "s|$WORK/||" | sort
ls -l "$WORK/files/usr/sbin/nginx"

echo "=== mkpkg ==="
rm -rf "$WORK/out"
sh /mnt/v/NAS/ipk-build/mkpkg.sh "$WORK" "$WORK/out"

echo "=== 成果物 ==="
ls -l "$WORK/out"
cp "$WORK/out"/*.ipk /mnt/v/NAS/ipk-build/packages/nginx/ 2>/dev/null || true
ls -l /mnt/v/NAS/ipk-build/packages/nginx/*.ipk
