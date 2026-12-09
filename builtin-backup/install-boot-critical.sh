#!/bin/sh
# 起動時 (sda マウント前) に必要なものだけ /overlay のビルトインパスへ上書きする。
# 元ファイルは builtin-backup が /etc/builtin-backup に退避する。
set -u
BB=/usr/sbin/builtin-backup

echo "=== install tool ==="
cp -f /tmp/builtin-backup.sh "$BB"
chmod 0755 "$BB"

echo "=== overlay へ配置 (backup 付き) ==="
$BB install /opt/bin/rsync /usr/bin/rsync
$BB install /opt/bin/stunnel /usr/bin/stunnel
$BB install /opt/lib/libssl.so.3 /usr/lib/libssl.so.3
$BB install /opt/lib/libcrypto.so.3 /usr/lib/libcrypto.so.3
$BB install /opt/sbin/smartctl /usr/sbin/smartctl
$BB install /opt/sbin/smartd /usr/sbin/smartd

echo "=== init: /opt 優先 + /usr フォールバック ==="
cat > /etc/init.d/rsyncd <<'EOF'
#!/bin/sh /etc/rc.common
# rsync 3.5.2 daemon: /opt 優先、無ければ overlay の /usr/bin/rsync
START=90
STOP=10
PIDF=/var/run/rsyncd.pid

start() {
  BIN=/opt/bin/rsync
  [ -x "$BIN" ] || BIN=/usr/bin/rsync
  [ -x "$BIN" ] || return 1
  [ -f /etc/rsyncd.conf ] || return 1
  if [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; then
    return 0
  fi
  "$BIN" --daemon --config=/etc/rsyncd.conf
}

stop() {
  [ -f "$PIDF" ] && kill "$(cat "$PIDF")" 2>/dev/null
  pkill -x rsync 2>/dev/null
  sleep 1
  rm -f "$PIDF"
  return 0
}
EOF
chmod 0755 /etc/init.d/rsyncd

cat > /etc/init.d/stunnel <<'EOF'
#!/bin/sh /etc/rc.common
# stunnel 5.75: /opt 優先、無ければ overlay の /usr/bin/stunnel
START=90
STOP=10

start() {
  BIN=/opt/bin/stunnel
  [ -x "$BIN" ] || BIN=/usr/bin/stunnel
  [ -x "$BIN" ] || return 1
  [ -f /etc/stunnel/stunnel.conf ] || return 1
  "$BIN" /etc/stunnel/stunnel.conf >/dev/null 2>&1
}

stop() {
  # busybox の pkill -x は argv[0] に一致するため exe で判定する
  for d in /proc/[0-9]*; do
    p=${d#/proc/}
    [ "$p" = "$$" ] && continue
    ls -l "$d/exe" 2>/dev/null | grep -Eq '/(opt/bin|usr/bin)/stunnel' && kill -9 "$p" 2>/dev/null
  done
  sleep 1
  return 0
}

restart() {
  stop
  sleep 2
  start
}

status() {
  pidof stunnel >/dev/null 2>&1 && echo running || echo stopped
}
EOF
chmod 0755 /etc/init.d/stunnel

cat > /etc/init.d/smartd <<'EOF'
#!/bin/sh /etc/rc.common
# smartd 7.5: /opt 優先、無ければ overlay の /usr/sbin/smartd
START=95
STOP=10
PIDF=/var/run/smartd.pid
EXTRA_COMMANDS="status"
EXTRA_HELP="	status	Show service status"

start() {
  BIN=/opt/sbin/smartd
  [ -x "$BIN" ] || BIN=/usr/sbin/smartd
  [ -x "$BIN" ] || return 1
  [ -f /etc/smartd.conf ] || return 1
  if [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; then
    return 0
  fi
  "$BIN" -c /etc/smartd.conf -p "$PIDF"
}

stop() {
  p=$(cat "$PIDF" 2>/dev/null)
  if [ -n "$p" ] && ls -l "/proc/$p/exe" 2>/dev/null | grep -Eq '/(opt/sbin|usr/sbin)/smartd'; then
    kill -9 "$p" 2>/dev/null
  fi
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
chmod 0755 /etc/init.d/smartd

echo "=== manifest ==="
$BB list
echo "=== verify ==="
$BB verify
echo "=== check binary resolution ==="
/usr/bin/rsync --version | head -1
/usr/bin/stunnel -version 2>&1 | grep -m1 'stunnel 5'
/usr/sbin/smartctl -V | head -1
ls -l /usr/lib/libssl.so.3 /usr/lib/libcrypto.so.3
