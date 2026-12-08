#!/bin/bash
# GCC の libatomic を単独パッケージにする (OpenWrt の libatomic 相当)
#   /opt/bin/qjs, /opt/bin/python3 などが libatomic.so.1 を必要とする。
#   以前は musl-openssl に同梱していたが、依存関係を明確にするため分離。
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${OUT:-$HERE/../feed/bin}
ARCH=arm_cortex-a9_neon
PKG=libatomic
VER=1.0-1
CROSSLIB=/root/opt/cross/arm-linux-musleabihf-cross/arm-linux-musleabihf/lib
STRIP=/root/opt/cross/arm-linux-musleabihf-cross/bin/arm-linux-musleabihf-strip

P=$(mktemp -d /tmp/pkg-libatomic.XXXXXX)
mkdir -p "$P/data/opt/lib" "$P/control"
cp -Lf "$CROSSLIB/libatomic.so.1" "$P/data/opt/lib/"
"$STRIP" --strip-unneeded "$P/data/opt/lib/libatomic.so.1" 2>/dev/null || true
chmod 0644 "$P/data/opt/lib/libatomic.so.1"

SZ=$(du -sk "$P/data" | awk '{print $1}')
cat > "$P/control/control" <<EOF
Package: ${PKG}
Version: ${VER}
Depends: musl-runtime
Section: libs
Priority: optional
Maintainer: nsmr0604
Architecture: ${ARCH}
Installed-Size: ${SZ}
Description: GCC 11.2.1 libatomic runtime (musl armhf) in /opt/lib; needed by quickjs-ng and python3.
EOF
cat > "$P/control/postinst" <<'EOF'
#!/bin/sh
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
