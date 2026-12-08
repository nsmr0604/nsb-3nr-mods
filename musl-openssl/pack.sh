#!/bin/bash
# ビルド済み staging から musl-openssl.ipk を作る
#   前提: build.sh 実行済み (<work>/ssl-shared)
#   ライブラリは /opt/lib に置く (musl の検索パスに登録済み)
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HOME/nb}
STAGE=$WORK/ssl-shared
OUT=${OUT:-$HERE/../feed/bin}
ARCH=arm_cortex-a9_neon
PKG=musl-openssl
VER=3.5.10-4

[ -d "$STAGE/opt/lib" ] || { echo "staging がありません: $STAGE" >&2; exit 1; }

P=$(mktemp -d /tmp/pkg-openssl.XXXXXX)
mkdir -p "$P/data/opt/lib" "$P/data/opt/bin" "$P/data/opt/etc/ssl" "$P/control"
cp -a "$STAGE/opt/lib/"libcrypto.so* "$P/data/opt/lib/"
cp -a "$STAGE/opt/lib/"libssl.so* "$P/data/opt/lib/"
cp -a "$STAGE/opt/bin/openssl" "$P/data/opt/bin/"
cp -a "$STAGE/opt/etc/ssl/openssl.cnf" "$P/data/opt/etc/ssl/"
chmod 0755 "$P/data/opt/bin/openssl"

SZ=$(du -sk "$P/data" | awk '{print $1}')
cat > "$P/control/control" <<EOF
Package: ${PKG}
Version: ${VER}
Depends: musl-runtime, libatomic
Section: libs
Priority: optional
Maintainer: nsmr0604
Architecture: ${ARCH}
Installed-Size: ${SZ}
Description: OpenSSL 3.5.10 LTS shared libs (musl armhf, /opt/lib) + /opt/bin/openssl. Built with OpenWrt-style options (no-engine, no-comp).
EOF
cat > "$P/control/postinst" <<'EOF'
#!/bin/sh
# musl のライブラリ検索パスに /opt/lib を追加 (既存の既定パスは維持)
P=/etc/ld-musl-armhf.path
if [ ! -f "$P" ]; then
  echo "/lib:/opt/lib:/usr/local/lib:/usr/lib" > "$P"
elif ! grep -q '/opt/lib' "$P"; then
  sed -i 's#^#/opt/lib:#' "$P"
fi
[ -x /opt/bin/openssl ] && /opt/bin/openssl version 2>/dev/null | sed 's/^/musl-openssl: /'
exit 0
EOF
chmod 0755 "$P/control/postinst"
printf '/opt/etc/ssl/openssl.cnf\n' > "$P/control/conffiles"
chmod 0644 "$P/control/conffiles"

( cd "$P/data" && tar czf ../data.tar.gz . )
( cd "$P/control" && tar czf ../control.tar.gz . )
( cd "$P" && echo 2.0 > debian-binary && ar rc "${PKG}_${VER}_${ARCH}.ipk" debian-binary control.tar.gz data.tar.gz )
mkdir -p "$OUT"
cp -f "$P/${PKG}_${VER}_${ARCH}.ipk" "$OUT/"
rm -rf "$P"
rm -f "$OUT/${PKG}_3.5.10-2_${ARCH}.ipk" "$OUT/${PKG}_3.5.10-3_${ARCH}.ipk"
ls -lh "$OUT/${PKG}_${VER}_${ARCH}.ipk"
echo PACK_OK
