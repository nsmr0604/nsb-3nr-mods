#!/bin/bash
# Tailscale 公式 static バイナリ (arm) を ipk 化する
#   配置: /opt/bin (musl/glibc 非依存の Go バイナリ)
#   状態: /etc/tailscale、実行時: /var
#
# 使い方: bash pack.sh /path/to/tailscale_1.106.4_arm.tgz
set -euo pipefail

VER=1.106.4
PKGREL=8
TGZ=${1:-tailscale_${VER}_arm.tgz}
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HOME/nb}
BIN=$WORK/tailscale-$VER
OUTDIR=${OUTDIR:-$HERE/../feed/bin}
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
mkdir -p "$P/files/opt/bin" "$P/files/etc/init.d"

cp -a "$BIN/tailscale" "$P/files/opt/bin/"
cp -a "$BIN/tailscaled" "$P/files/opt/bin/"
chmod 0755 "$P/files/opt/bin/tailscale" "$P/files/opt/bin/tailscaled"

cat > "$P/files/etc/init.d/tailscale" <<'EOF'
#!/bin/sh /etc/rc.common
# Tailscale: バイナリは /opt、状態は /etc/tailscale、実行時は /var (既定パス)
START=95
STOP=10

STATE=/etc/tailscale
SOCK=/var/run/tailscale.sock
PIDF=/var/run/tailscaled.pid
LOG=/var/log/tailscaled.log
UPLOG=/var/log/tailscale-up.log

start() {
  mkdir -p "$STATE" /var/run /var/log
  if ! pidof tailscaled >/dev/null 2>&1; then
    rm -f "$SOCK" "$PIDF"
    /opt/bin/tailscaled \
      --state="$STATE/tailscaled.state" \
      --statedir="$STATE" \
      --socket="$SOCK" \
      --port=41641 >"$LOG" 2>&1 &
    echo $! > "$PIDF"
    i=0
    while [ $i -lt 15 ] && [ ! -S "$SOCK" ]; do
      sleep 1
      i=$((i + 1))
    done
  fi
  # state が stopped でも自動接続する
  if [ -S "$SOCK" ]; then
    ( /opt/bin/tailscale --socket="$SOCK" up --accept-dns=false >"$UPLOG" 2>&1 ) &
  fi
}

# 注意: stop() で `tailscale down` してはいけない。WantRunning=false が state に
# 残り、次回起動時に接続しなくなる (2026-12-08 の実障害)。
stop() {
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
PKG_VERSION=${VER}-${PKGREL}
PKG_ARCH=arm_cortex-a9_neon
PKG_SECTION=net
PKG_PRIORITY=optional
PKG_MAINTAINER=nsmr0604
PKG_DEPENDS=
PKG_PROVIDES=
PKG_DESC="Tailscale ${VER} (official static arm build; /opt/bin, state /etc/tailscale; auto-up init)"
EOF

cat > "$P/postinst" <<'EOF'
#!/bin/sh
mkdir -p /etc/tailscale /var/run /var/log
# 旧 /opt の状態を /etc/tailscale へ移行 (初回のみ)
if [ -d /opt/var/lib/tailscale ] && [ ! -f /etc/tailscale/tailscaled.state ]; then
  cp -a /opt/var/lib/tailscale/. /etc/tailscale/ 2>/dev/null
fi
pkill -x tailscaled 2>/dev/null
sleep 1
/opt/bin/tailscaled --version 2>/dev/null | sed 's/^/tailscale: /'
[ -x /etc/init.d/tailscale ] && /etc/init.d/tailscale start
echo "start : /etc/init.d/tailscale start   (自動で up します)"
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
ls -lh "$OUTDIR"/tailscale_*.ipk
echo PACK_OK
