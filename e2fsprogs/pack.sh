#!/bin/bash
# e2fsprogs 1.47.4 の ipk
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-/root/nb/b1}
STAGE=${STAGE:-$WORK/e2fsprogs-root}
OUT=${OUT:-$HERE/../feed/bin}
PKG=e2fsprogs-modern
VER=1.47.4-1
ARCH=arm_cortex-a9_neon

[ -x "$STAGE/opt/sbin/e2fsck" ] || { echo "先に build.sh を実行してください" >&2; exit 1; }

P=$(mktemp -d /tmp/pkg-e2fs.XXXXXX)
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
Description: e2fsprogs 1.47.4 (e2fsck/mke2fs/tune2fs/resize2fs, musl static) in /opt. OpenWrt-style build.
EOF
cat > "$P/control/postinst" <<'EOF'
#!/bin/sh
/opt/sbin/e2fsck -V 2>&1 | sed -n 's/^/e2fsprogs: /p' | head -2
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
