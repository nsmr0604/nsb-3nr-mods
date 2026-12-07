#!/bin/bash
# Tailscale 公式 static バイナリ (arm) を ipk 化する
# /opt 非依存: bin=/usr/bin,/usr/sbin、状態=/etc/tailscale、run/log=/var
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
mkdir -p "$P/files/usr/bin" "$P/files/usr/sbin" "$P/files/etc/init.d"

cp -a "$BIN/tailscale" "$P/files/usr/bin/"
cp -a "$BIN/tailscaled" "$P/files/usr/sbin/"
chmod 0755 "$P/files/usr/bin/tailscale" "$P/files/usr/sbin/tailscaled"

cat > "$P/files/etc/init.d/tailscale" <<'EOF'
#!/bin/sh /etc/rc.common
# Tailscale (/opt 非依存: bin=/usr, state=/etc/tailscale, run=/var/run)
START=95
STOP=10

STATE=/etc/tailscale
SOCK=/var/run/tailscale.sock
PIDF=/var/run/tailscaled.pid
LOG=/var/log/tailscaled.log

start() {
  mkdir -p "$STATE" /var/run /var/log
  if pidof tailscaled >/dev/null 2>&1; then
    return 0
  fi
  rm -f "$SOCK" "$PIDF"
  /usr/sbin/tailscaled \
    --state="$STATE/tailscaled.state" \
    --statedir="$STATE" \
    --socket="$SOCK" \
    --port=41641 >"$LOG" 2>&1 &
  echo $! > "$PIDF"
  i=0
  while [ $i -lt 10 ] && [ ! -S "$SOCK" ]; do
    sleep 1
    i=$((i + 1))
  done
}

stop() {
  [ -x /usr/bin/tailscale ] && /usr/bin/tailscale --socket="$SOCK" down 2>/dev/null
  [ -f "$PIDF" ] && kill "$(cat "$PIDF")" 2>/dev/null
  pkill -x tailscaled 2>/dev/null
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
PKG_VERSION=${VER}-5
PKG_ARCH=arm_cortex-a9_neon
PKG_SECTION=net
PKG_PRIORITY=optional
PKG_MAINTAINER=nsmr0604
PKG_DEPENDS=
PKG_PROVIDES=
PKG_DESC="Tailscale ${VER} (official static arm build; /usr/bin + /usr/sbin, state /etc/tailscale)"
EOF

cat > "$P/postinst" <<'EOF'
#!/bin/sh
mkdir -p /etc/tailscale /var/run /var/log
# 旧 /opt の状態を /etc/tailscale へ移行 (初回のみ)
if [ -d /opt/var/lib/tailscale ] && [ ! -f /etc/tailscale/tailscaled.state ]; then
  cp -a /opt/var/lib/tailscale/. /etc/tailscale/ 2>/dev/null
fi
[ -x /usr/bin/tailscale ] && /usr/bin/tailscale --socket=/opt/var/run/tailscale.sock down 2>/dev/null
pkill -x tailscaled 2>/dev/null
sleep 1
/usr/sbin/tailscaled --version 2>/dev/null | sed 's/^/tailscale: /'
echo "start : /etc/init.d/tailscale start"
echo "login : /usr/bin/tailscale --socket=/var/run/tailscale.sock up --accept-dns=false"
exit 0
EOF
chmod 0755 "$P/postinst"

cat > "$P/prerm" <<'EOF'
#!/bin/sh
pkill -x tailscaled 2>/dev/null
exit 0
EOF
chmod 0755 "$P/prerm"

rm -rf "$P/out"
mkdir -p "$OUTDIR"
sh "$HERE/../ipk-build/mkpkg.sh" "$P" "$P/out"
cp -f "$P/out/"*.ipk "$OUTDIR/"
ls -lh "$OUTDIR"/*.ipk
echo PACK_OK
