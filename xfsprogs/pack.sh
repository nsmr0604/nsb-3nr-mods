#!/bin/bash
# xfsprogs 7.2.1 (xfs_repair/mkfs.xfs/xfs_db/xfs_growfs) の ipk
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-/root/nb/b1}
STAGE=${STAGE:-$WORK/xfsprogs-root}
OUT=${OUT:-$HERE/../feed/bin}
PKG=xfsprogs-modern
VER=7.2.1-1
ARCH=arm_cortex-a9_neon

[ -x "$STAGE/opt/sbin/xfs_repair" ] || { echo "先に build.sh を実行してください" >&2; exit 1; }

P=$(mktemp -d /tmp/pkg-xfs.XXXXXX)
mkdir -p "$P/data" "$P/control"
cp -a "$STAGE/opt" "$P/data/"
SZ=$(du -sk "$P/data" | awk '{print $1}')
cat > "$P/control/control" <<EOF
Package: ${PKG}
Version: ${VER}
Depends: musl-runtime
Section: utils
Priority: optional
Maintainer: nsmr0604
Architecture: ${ARCH}
Installed-Size: ${SZ}
Description: xfsprogs 7.2.1 (musl static) in /opt/sbin: xfs_repair/mkfs.xfs/xfs_db/xfs_growfs. OpenWrt utils/xfsprogs equivalent.
EOF
cat > "$P/control/postinst" <<'EOF'
#!/bin/sh
/opt/sbin/xfs_repair -V 2>&1 | sed -n '1s/^/xfsprogs: /p'
exit 0
EOF
chmod 0755 "$P/control/postinst"
( cd "$P/data" && tar czf ../data.tar.gz . )
( cd "$P/control" && tar czf ../control.tar.gz . )
( cd "$P" && echo 2.0 > debian-binary && ar rc "${PKG}_${VER}_${ARCH}.ipk" debian-binary control.tar.gz data.tar.gz )
mkdir -p "$OUT"
cp -f "$P/${PKG}_${VER}_${ARCH}.ipk" "$OUT/"
rm -rf "$P"
ls -lh "$OUT/${PKG}_${VER}_${ARCH}.ipk"
echo PACK_OK
