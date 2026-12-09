#!/bin/bash
# smartmontools 7.5 の ipk (musl 静的)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-/root/nb/b1}
STAGE=${STAGE:-$WORK/smartmontools-root}
OUT=${OUT:-$HERE/../feed/bin}
PKG=smartmontools-modern
VER=7.5-2
ARCH=arm_cortex-a9_neon

[ -x "$STAGE/opt/sbin/smartctl" ] || { echo "先に build.sh を実行してください" >&2; exit 1; }

P=$(mktemp -d /tmp/pkg-smart.XXXXXX)
mkdir -p "$P/data" "$P/control" "$P/data/etc/init.d"
cp -a "$STAGE/opt" "$P/data/"

# 旧パッケージが持っていた smartd の init / 設定を同梱し直す
cat > "$P/data/etc/init.d/smartd" <<'EOF'
#!/bin/sh /etc/rc.common
# smartd (musl 7.5)
START=95
STOP=10
PIDF=/var/run/smartd.pid
EXTRA_COMMANDS="status"
EXTRA_HELP="	status	Show service status"

start() {
  [ -x /opt/sbin/smartd ] || return 1
  [ -f /etc/smartd.conf ] || return 1
  if [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; then
    return 0
  fi
  /opt/sbin/smartd -c /etc/smartd.conf -p "$PIDF"
}

stop() {
  [ -f "$PIDF" ] && kill -9 "$(cat "$PIDF")" 2>/dev/null
  pkill -9 -x smartd 2>/dev/null
  sleep 1
  rm -f "$PIDF"
  return 0
}

status() {
  if [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; then
    echo running
    return 0
  fi
  echo stopped
  return 1
}
EOF
chmod 0755 "$P/data/etc/init.d/smartd"

cat > "$P/data/etc/smartd.conf" <<'EOF'
# smartd 7.5 (musl) - 監視のみ (定期テストは必要なときに追加する)
# 例: DEVICESCAN -n standby,q -s (S/../.././02|L/../../6/03)
DEVICESCAN -n standby,q
EOF
chmod 0644 "$P/data/etc/smartd.conf"
printf '/etc/smartd.conf\n' > "$P/control/conffiles"
chmod 0644 "$P/control/conffiles"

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
Description: smartmontools 7.5 (smartctl/smartd, musl static) in /opt/sbin. OpenWrt-style build for the 4TB XFS disk.
EOF
cat > "$P/control/postinst" <<'EOF'
#!/bin/sh
[ -x /opt/sbin/smartctl ] && /opt/sbin/smartctl -V 2>&1 | sed -n '1s/^/smartmontools: /p'
# 旧 smartd がいれば 7.5 に入れ替える
[ -x /etc/init.d/smartd ] && /etc/init.d/smartd restart >/dev/null 2>&1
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
