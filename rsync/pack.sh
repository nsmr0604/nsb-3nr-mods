#!/bin/bash
# rsync 3.5.2 + rsyncd の ipk
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-/root/nb/b1}
STAGE=${STAGE:-$WORK/rsync-root}
OUT=${OUT:-$HERE/../feed/bin}
PKG=rsync-modern
VER=3.5.2-1
ARCH=arm_cortex-a9_neon

[ -x "$STAGE/opt/bin/rsync" ] || { echo "先に build.sh を実行してください" >&2; exit 1; }

P=$(mktemp -d /tmp/pkg-rsync.XXXXXX)
mkdir -p "$P/data/opt/bin" "$P/data/etc/init.d" "$P/control"
cp -a "$STAGE/opt/bin/rsync" "$P/data/opt/bin/"
chmod 0755 "$P/data/opt/bin/rsync"

cat > "$P/data/etc/init.d/rsyncd" <<'EOF'
#!/bin/sh /etc/rc.common
# musl rsync 3.5.2 daemon (fork mode)
START=90
STOP=10
PIDF=/var/run/rsyncd.pid

start() {
  [ -x /opt/bin/rsync ] || return 1
  [ -f /etc/rsyncd.conf ] || return 1
  if [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; then
    return 0
  fi
  /opt/bin/rsync --daemon --config=/etc/rsyncd.conf
}

stop() {
  [ -f "$PIDF" ] && kill "$(cat "$PIDF")" 2>/dev/null
  pkill -x rsync 2>/dev/null
  sleep 1
  rm -f "$PIDF"
  return 0
}
EOF
chmod 0755 "$P/data/etc/init.d/rsyncd"

SZ=$(du -sk "$P/data" | awk '{print $1}')
cat > "$P/control/control" <<EOF
Package: ${PKG}
Version: ${VER}
Depends: musl-runtime
Section: net
Priority: optional
Maintainer: nsmr0604
Architecture: ${ARCH}
Installed-Size: ${SZ}
Description: rsync 3.5.2 (musl static) in /opt/bin + rsyncd init. Fixes CVE-2024-12084/12085.
EOF
cat > "$P/control/postinst" <<'EOF'
#!/bin/sh
/opt/bin/rsync --version 2>/dev/null | sed -n '1s/^/rsync: /p'
[ -x /etc/init.d/rsyncd ] && /etc/init.d/rsyncd restart >/dev/null 2>&1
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
