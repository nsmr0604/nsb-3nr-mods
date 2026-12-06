#!/bin/bash
# ビルド済み nginx から musl-nginx.ipk を作る
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HOME/nb}
P=$WORK/pkg-musl-nginx
OUTDIR=${OUTDIR:-$HERE/../ipk-build/packages/musl-nginx}
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

[ -x "$WORK/nginx-1.28.0/objs/nginx" ] || { echo "nginx がビルドされていません" >&2; exit 1; }

rm -rf "$P"
mkdir -p "$P/files/opt/sbin" "$P/files/opt/etc/init.d"

cp -a "$WORK/nginx-1.28.0/objs/nginx" "$P/files/opt/sbin/nginx"
arm-linux-musleabihf-strip --strip-unneeded "$P/files/opt/sbin/nginx" 2>/dev/null || true
chmod 0755 "$P/files/opt/sbin/nginx"

cat > "$P/files/opt/sbin/nginx-switch" <<'EOF'
#!/bin/sh
# nginx-switch <system|opt>
case "$1" in
  system) BIN=/usr/sbin/nginx ;;
  opt)    BIN=/opt/sbin/nginx ;;
  *) echo "usage: nginx-switch system|opt" >&2; exit 2 ;;
esac
[ -x "$BIN" ] || { echo "not found: $BIN" >&2; exit 1; }

if [ -f /tmp/nginx/pid ]; then
  PID=$(cat /tmp/nginx/pid 2>/dev/null)
  [ -n "$PID" ] && kill "$PID" 2>/dev/null
  i=0
  while [ -f /tmp/nginx/pid ] && [ $i -lt 10 ]; do sleep 1; i=$((i + 1)); done
fi

mkdir -p /tmp/nginx/proxy /tmp/nginx/fastcgi-temp
if ! "$BIN"; then
  echo "start failed: $BIN" >&2
  if [ "$BIN" != /usr/sbin/nginx ] && [ -x /usr/sbin/nginx ]; then
    echo "fallback: /usr/sbin/nginx" >&2
    /usr/sbin/nginx
  fi
  exit 1
fi
echo "started: $BIN"
"$BIN" -v 2>&1
EOF
chmod 0755 "$P/files/opt/sbin/nginx-switch"

cat > "$P/files/opt/etc/init.d/nginx-opt" <<'EOF'
#!/bin/sh /etc/rc.common
START=80

start() {
  mkdir -p /tmp/nginx/proxy /tmp/nginx/fastcgi-temp
  /opt/sbin/nginx
}

stop() { /opt/sbin/nginx -s quit; }
reload() { /opt/sbin/nginx -s reload; }
EOF
chmod 0755 "$P/files/opt/etc/init.d/nginx-opt"

cat > "$P/meta" <<'EOF'
PKG_NAME=musl-nginx
PKG_VERSION=1.28.0-1
PKG_ARCH=arm_cortex-a9_neon
PKG_SECTION=net
PKG_PRIORITY=optional
PKG_MAINTAINER=nsmr0604
PKG_DEPENDS=musl-openssl
PKG_PROVIDES=
PKG_DESC="nginx 1.28.0 for /opt (dynamic OpenSSL 3.5 shared; config shared with /etc/nginx)"
EOF

cat > "$P/postinst" <<'EOF'
#!/bin/sh
if [ -x /opt/sbin/nginx ]; then
  /opt/sbin/nginx -v 2>&1 | sed 's/^/musl-nginx: /'
fi
echo "switch: /opt/sbin/nginx-switch system|opt"
exit 0
EOF
chmod 0755 "$P/postinst"

rm -rf "$P/out"
mkdir -p "$OUTDIR"
sh "$HERE/../ipk-build/mkpkg.sh" "$P" "$P/out"
cp -f "$P/out/"*.ipk "$OUTDIR/"
ls -lh "$OUTDIR"/*.ipk
echo PACK_OK
