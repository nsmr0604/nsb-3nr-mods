#!/bin/bash
# stunnel 5.75 の ipk
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-/root/nb/b1}
STAGE=${STAGE:-$WORK/stunnel-root}
OUT=${OUT:-$HERE/../feed/bin}
PKG=stunnel-modern
VER=5.75-1
ARCH=arm_cortex-a9_neon

[ -x "$STAGE/opt/bin/stunnel" ] || { echo "先に build.sh を実行してください" >&2; exit 1; }

P=$(mktemp -d /tmp/pkg-stunnel.XXXXXX)
mkdir -p "$P/data" "$P/control"
cp -a "$STAGE/opt" "$P/data/"
SZ=$(du -sk "$P/data" | awk '{print $1}')
cat > "$P/control/control" <<EOF
Package: ${PKG}
Version: ${VER}
Depends: musl-runtime, musl-openssl
Section: net
Priority: optional
Maintainer: nsmr0604
Architecture: ${ARCH}
Installed-Size: ${SZ}
Description: stunnel 5.75 (musl + OpenSSL 3.5.10) in /opt/bin. TLS terminator; OpenWrt net/stunnel equivalent.
EOF
cat > "$P/control/postinst" <<'EOF'
#!/bin/sh
/opt/bin/stunnel -version 2>&1 | sed -n '1s/^/stunnel: /p'
echo "config: /etc/stunnel/stunnel.conf (既存のまま)"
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
