#!/bin/sh
# /opt の大型ディレクトリを HDD へ bind する (overlay 節約)
#   安全規則:
#     - /volNAS/Disk1 が「マウント済み」でなければ絶対に bind しない
#     - バインド先が空なら bind しない (マウント前の空ディレクトリ対策)
#     - 同時実行はロックで直列化する
#   使い方: opt-bind.sh [mount|unmount|status] [--wait] [--wait-secs N] [--restart]
DISK=${DISK:-/volNAS/Disk1}
BASE=$DISK/.opt
LIST=/etc/opt-bind.list
ACTION=mount
WAIT=0
WAITSECS=600
RESTART=0

while [ $# -gt 0 ]; do
  case "$1" in
    mount|unmount|status) ACTION=$1 ;;
    --wait) WAIT=1 ;;
    --wait-secs) shift; WAITSECS=$1 ;;
    --restart) RESTART=1 ;;
  esac
  shift
done

is_mounted() { grep -q " $1 " /proc/mounts; }

wait_disk() {
  i=0
  while [ $i -lt "$WAITSECS" ]; do
    is_mounted "$DISK" && return 0
    sleep 1
    i=$((i + 1))
  done
  return 1
}

start_if_enabled() {
  # $1 = init name, $2 = process name
  ls /etc/rc.d/S*"$1" >/dev/null 2>&1 || return 0
  pidof "$2" >/dev/null 2>&1 || /etc/init.d/"$1" start >/dev/null 2>&1
}

restart_services() {
  pidof tailscaled >/dev/null 2>&1 || /etc/init.d/tailscale start >/dev/null 2>&1
  if ! ps w 2>/dev/null | grep -q '[o]pt/openssh/sbin/sshd'; then
    /etc/init.d/sshd restart >/dev/null 2>&1
  fi
  start_if_enabled smartd smartd
  start_if_enabled rsyncd rsync
  start_if_enabled stunnel stunnel
  # RAID 監視 (rc.local の行は bind 前に走って失敗するため)
  mkdir -p /var/run/mdadm
  pidof mdadm >/dev/null 2>&1 || /opt/sbin/mdadm --monitor --scan --daemonize >/dev/null 2>&1
}

if [ "$ACTION" = status ]; then
  while read -r rel; do
    case "$rel" in ''|'#'*) continue ;; esac
    if is_mounted "/opt/$rel"; then echo "bind: /opt/$rel"; else echo "flash: /opt/$rel"; fi
  done < "$LIST"
  exit 0
fi

if [ "$ACTION" = unmount ]; then
  while read -r rel; do
    case "$rel" in ''|'#'*) continue ;; esac
    is_mounted "/opt/$rel" && umount "/opt/$rel"
  done < "$LIST"
  exit 0
fi

if ! is_mounted "$DISK"; then
  [ "$WAIT" = 1 ] && wait_disk || true
fi
if ! is_mounted "$DISK"; then
  echo "opt-bind: $DISK が未マウントのため中止"
  exit 1
fi

# 同時実行の直列化 (hotplug/rc.local/S99 が一斉に走るため)
LOCK=/tmp/.opt-bind.lock
if ! mkdir "$LOCK" 2>/dev/null; then
  sleep 5
  if ! mkdir "$LOCK" 2>/dev/null; then
    echo "opt-bind: 別プロセスが実行中のためスキップ"
    exit 0
  fi
fi
trap 'rmdir "$LOCK" 2>/dev/null' EXIT INT TERM

while read -r rel; do
  case "$rel" in ''|'#'*) continue ;; esac
  src=/opt/$rel
  dst=$BASE/$rel
  if is_mounted "$src"; then
    continue
  fi
  mkdir -p "$dst" "$src"
  if [ -z "$(ls -A "$dst" 2>/dev/null)" ]; then
    echo "opt-bind: $dst が空のためスキップ"
    continue
  fi
  mount -o bind "$dst" "$src" && echo "opt-bind: $src -> $dst"
done < "$LIST"

[ "$RESTART" = 1 ] && restart_services
exit 0
