#!/bin/bash
# mdadm 4.3 の ipk
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-/root/nb/b1}
STAGE=${STAGE:-$WORK/mdadm-root}
OUT=${OUT:-$HERE/../feed/bin}
PKG=mdadm-modern
VER=4.3-1
ARCH=arm_cortex-a9_neon

[ -x "$STAGE/opt/sbin/mdadm" ] || { echo "先に build.sh を実行してください" >&2; exit 1; }

P=$(mktemp -d /tmp/pkg-mdadm.XXXXXX)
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
Description: mdadm 4.3 (musl static) in /opt/sbin. OpenWrt package/utils/mdadm equivalent.
EOF
cat > "$P/control/postinst" <<'EOF'
#!/bin/sh
/opt/sbin/mdadm --version 2>/dev/null | sed -n '1s/^/mdadm: /p'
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
