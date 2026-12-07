#!/bin/bash
# Tailscale 公式 static バイナリ (arm) を ipk 化する
#
# 使い方: bash pack.sh /path/to/tailscale_1.106.4_arm.tgz
set -euo pipefail

VER=1.106.4
TGZ=${1:-tailscale_${VER}_arm.tgz}
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HOME/nb}
BIN=$WORK/tailscale-$VER
OUTDIR=${OUTDIR:-$HERE/../ipk-build/packages/tailscale}
P=$WORK/pkg-tailscale

export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

[ -f "$TGZ" ] || { echo "tarball がありません: $TGZ" >&2; exit 1; }

echo "=== 展開 + strip ==="
rm -rf "$BIN"
mkdir -p "$BIN"
tar xzf "$TGZ" -C "$BIN" --strip-components=1
for f in tailscaled tailscale; do
  arm-linux-musleabihf-strip --strip-all "$BIN/$f" 2>/dev/null || true
  echo "  $f: $(du -h "$BIN/$f" | cut -f1)"
done

echo "=== パッケージ組み立て ==="
rm -rf "$P"
mkdir -p "$P/files/opt/bin" "$P/files/etc/init.d" \
         "$P/files/opt/var/lib/tailscale" "$P/files/opt/var/log"

cp -a "$BIN/tailscaled" "$BIN/tailscale" "$P/files/opt/bin/"
chmod 0755 "$P/files/opt/bin/tailscaled" "$P/files/opt/bin/tailscale"

cat > "$P/files/etc/init.d/tailscale" <<'EOF'
#!/bin/sh /etc/rc.common
# Tailscale (binary は /opt、状態は /opt/var/lib/tailscale)
START=95
STOP=10

SOCK=/opt/var/run/tailscale.sock
PIDF=/opt/var/run/tailscaled.pid

start() {
  mkdir -p /opt/var/lib/tailscale /opt/var/run /opt/var/log
  if pidof tailscaled >/dev/null 2>&1; then
    return 0
  fi
  rm -f "$SOCK" "$PIDF"
  /opt/bin/tailscaled \
    --state=/opt/var/lib/tailscale/tailscaled.state \
    --statedir=/opt/var/lib/tailscale \
    --socket="$SOCK" \
    --port=41641 >/opt/var/log/tailscaled.log 2>&1 &
  echo $! > "$PIDF"
  i=0
  while [ $i -lt 10 ] && [ ! -S "$SOCK" ]; do
    sleep 1
    i=$((i + 1))
  done
}

stop() {
  [ -x /opt/bin/tailscale ] && /opt/bin/tailscale --socket="$SOCK" down 2>/dev/null
  [ -f "$PIDF" ] && kill "$(cat "$PIDF")" 2>/dev/null
  pkill -f '/opt/bin/tailscaled' 2>/dev/null
  sleep 1
  rm -f "$PIDF" "$SOCK"
  return 0
}

status() {
  if pidof tailscaled >/dev/null 2>&1; then
    echo "running"
    return 0
  fi
  echo "stopped"
  return 1
}
EOF
chmod 0755 "$P/files/etc/init.d/tailscale"

cat > "$P/meta" <<EOF
PKG_NAME=tailscale
PKG_VERSION=${VER}-4
PKG_ARCH=arm_cortex-a9_neon
PKG_SECTION=net
PKG_PRIORITY=optional
PKG_MAINTAINER=nsmr0604
PKG_DEPENDS=
PKG_PROVIDES=
PKG_DESC="Tailscale ${VER} (official static arm build; /opt/bin + /etc/init.d/tailscale)"
EOF

cat > "$P/postinst" <<'EOF'
#!/bin/sh
mkdir -p /opt/var/lib/tailscale /opt/var/run /opt/var/log
/opt/bin/tailscaled --version 2>/dev/null | sed 's/^/tailscale: /'
echo "start : /etc/init.d/tailscale start"
echo "login : /opt/bin/tailscale --socket=/opt/var/run/tailscale.sock up --accept-dns=false"
exit 0
EOF
chmod 0755 "$P/postinst"

cat > "$P/prerm" <<'EOF'
#!/bin/sh
pkill -f '/opt/bin/tailscaled' 2>/dev/null
exit 0
EOF
chmod 0755 "$P/prerm"

rm -rf "$P/out"
mkdir -p "$OUTDIR"
sh "$HERE/../ipk-build/mkpkg.sh" "$P" "$P/out"
cp -f "$P/out/"*.ipk "$OUTDIR/"
ls -lh "$OUTDIR"/*.ipk
echo PACK_OK
