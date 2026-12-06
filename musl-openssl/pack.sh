#!/bin/bash
# ビルド済み staging から musl-openssl.ipk を作る
#   前提: build.sh 実行済み (<work>/ssl-shared)
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HOME/nb}
STAGE=$WORK/ssl-shared
P=$WORK/pkg-musl-openssl
OUTDIR=${OUTDIR:-$HERE/../ipk-build/packages/musl-openssl}

[ -d "$STAGE/opt/lib" ] || { echo "staging がありません: $STAGE" >&2; exit 1; }

rm -rf "$P"
mkdir -p "$P/files/usr/local/lib" "$P/files/opt/bin" "$P/files/opt/etc/ssl"

cp -a "$STAGE/opt/lib/"libcrypto.so* "$P/files/usr/local/lib/"
cp -a "$STAGE/opt/lib/"libssl.so* "$P/files/usr/local/lib/"
cp -a "$STAGE/opt/lib/"libatomic.so.1 "$P/files/usr/local/lib/"
cp -a "$STAGE/opt/bin/openssl" "$P/files/opt/bin/openssl"
cp -a "$STAGE/opt/etc/ssl/openssl.cnf" "$P/files/opt/etc/ssl/openssl.cnf"

printf '/opt/etc/ssl/openssl.cnf\n' > "$P/conffiles"

cat > "$P/meta" <<'EOF'
PKG_NAME=musl-openssl
PKG_VERSION=3.5.10-1
PKG_ARCH=arm_cortex-a9_neon
PKG_SECTION=libs
PKG_PRIORITY=optional
PKG_MAINTAINER=nsmr0604
PKG_DEPENDS=musl-runtime
PKG_PROVIDES=
PKG_DESC="OpenSSL 3.5.10 (LTS) shared libs for musl (/usr/local/lib) + /opt/bin/openssl"
EOF

cat > "$P/postinst" <<'EOF'
#!/bin/sh
if [ -x /opt/bin/openssl ]; then
  /opt/bin/openssl version 2>/dev/null | sed 's/^/musl-openssl: /'
fi
exit 0
EOF
chmod 0755 "$P/postinst"

rm -rf "$P/out"
mkdir -p "$OUTDIR"
sh "$HERE/../ipk-build/mkpkg.sh" "$P" "$P/out"
cp -f "$P/out/"*.ipk "$OUTDIR/"
ls -lh "$OUTDIR"/*.ipk
echo PACK_OK
