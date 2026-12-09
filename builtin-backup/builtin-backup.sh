#!/bin/sh
# builtin-backup: ビルトイン (overlay) を上書きする前に退避し、復元する。
#   退避の優先順位:
#     1. /rom/<path> (工場出荷イメージ、overlay を消費しない) があればそれを使う
#     2. 無ければ HDD (/volNAS/Disk1/.builtin-backup/files) にコピー
#   台帳だけを /etc に置く (数百バイト)。
#
#   builtin-backup backup <path>...
#   builtin-backup install [--allow-large] <src> <dst>
#   builtin-backup restore <path>...
#   builtin-backup restore-all
#   builtin-backup list
#   builtin-backup verify
#   builtin-backup check <path>        (所有パッケージ / 復元可否 / サイズ)
set -u
BASE=${BASE:-/etc/builtin-backup}
MAN=$BASE/manifest.tsv
FILES=${FILES:-/volNAS/Disk1/.builtin-backup/files}
DISK=${DISK:-/volNAS/Disk1}
ROMDB=${ROMDB:-/rom/usr/lib/opkg/info}
ROMPKGS=${ROMPKGS:-/volNAS/Disk1/.builtin-backup/rom-pkgs/latest}
LARGE_BYTES=${LARGE_BYTES:-1048576}
mkdir -p "$BASE"
[ -f "$MAN" ] || : > "$MAN"

sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }
mode() { ls -l "$1" 2>/dev/null | cut -c1-10; }
disk_ok() { grep -q " $DISK " /proc/mounts; }

# 復旧不能になる領域は、バックアップがあっても上書き禁止
is_protected() {
  case "$1" in
    /bin/*) return 0 ;;
    /sbin/init|/sbin/mdadm|/sbin/mdassemble|/sbin/*fsck*|/sbin/mount*|/sbin/umount*) return 0 ;;
    /lib/ld-*|/lib/libc.so*|/lib/libuClibc*|/lib/modules/*) return 0 ;;
    /usr/lib/libssl.so.1.0.0|/usr/lib/libcrypto.so.1.0.0) return 0 ;;
    /usr/sbin/sshd) return 0 ;;
    /etc/preinit|/etc/rc.common|/etc/functions.sh|/etc/inittab) return 0 ;;
    /etc/passwd|/etc/shadow|/etc/group|/etc/config/*) return 0 ;;
    /usr/bin/opkg|/bin/opkg) return 0 ;;
  esac
  return 1
}

find_entry() { awk -F'\t' -v p="$1" '$1==p {print; exit}' "$MAN"; }

# パッケージ所有と /rom 復元 ipk の有無
owner_pkg() {
  for l in "$ROMDB"/*.list; do
    [ -f "$l" ] || continue
    if grep -qx "$1" "$l"; then
      basename "$l" .list
      return 0
    fi
  done
  return 1
}

restorable() {
  pkg=$(owner_pkg "$1") || return 1
  ipk=$(ls "$ROMPKGS/${pkg}_"*.ipk 2>/dev/null | head -1)
  [ -n "$ipk" ] || return 1
  awk -F'\t' -v n="$pkg" '$1==n && $7=="ok"{f=1} END{exit !f}' "$ROMPKGS/report.tsv" || return 1
  printf '%s\t%s\n' "$pkg" "$ipk"
  return 0
}

is_large() {
  sz=$(wc -c "$1" 2>/dev/null | awk '{print $1}')
  [ "${sz:-0}" -ge "$LARGE_BYTES" ]
}

backup_one() {
  p=$1
  [ -e "$p" ] || { echo "skip (not found): $p"; return 0; }
  [ -n "$(find_entry "$p")" ] && { echo "already: $p"; return 0; }
  if [ -e "/rom$p" ]; then
    printf '%s\t%s\t%s\t%s\n' "$p" "rom" "$(sha "/rom$p")" "$(mode "/rom$p")" >> "$MAN"
    echo "backed up (rom): $p"
    return 0
  fi
  if ! disk_ok; then
    echo "REFUSE (no backup storage: /rom にも HDD にも無い): $p"
    return 1
  fi
  d=$FILES$p
  mkdir -p "$(dirname "$d")"
  cp -a "$p" "$d" 2>/dev/null || { echo "backup failed: $p"; return 1; }
  printf '%s\t%s\t%s\t%s\n' "$p" "copy" "$(sha "$d")" "$(mode "$d")" >> "$MAN"
  echo "backed up (hdd): $p"
}

install_one() {
  src=$1; dst=$2; allow_large=${3:-0}
  [ -f "$src" ] || { echo "no source: $src"; return 1; }
  if is_protected "$dst"; then
    echo "REFUSE (critical, cannot restore): $dst"
    return 1
  fi
  if [ "$allow_large" != "1" ] && is_large "$src"; then
    sz=$(wc -c "$src" 2>/dev/null | awk '{print $1}')
    echo "REFUSE (large ${sz}B >= ${LARGE_BYTES}B, keep it under /opt): $dst"
    echo "  override: install --allow-large $src $dst"
    return 1
  fi
  backup_one "$dst" || return 1
  mkdir -p "$(dirname "$dst")"
  cp -f "$src" "$dst" || return 1
  case "$dst" in
    *.so|*.so.*) chmod 0644 "$dst" ;;
    *) chmod 0755 "$dst" ;;
  esac
  if [ -z "$(find_entry "$dst")" ]; then
    printf '%s\t%s\t%s\t%s\n' "$dst" "new" "$(sha "$dst")" "$(mode "$dst")" >> "$MAN"
  fi
  sync
  echo "installed: $src -> $dst"
}

restore_one() {
  p=$1
  e=$(find_entry "$p")
  [ -n "$e" ] || { echo "no entry: $p"; return 1; }
  src=$(printf '%s' "$e" | cut -f2)
  case "$src" in
    rom) cp -a "/rom$p" "$p" || return 1 ;;
    copy) cp -a "$FILES$p" "$p" || return 1 ;;
    new) rm -f "$p"; echo "removed (was new): $p"; return 0 ;;
    *) echo "unknown source: $p"; return 1 ;;
  esac
  m=$(printf '%s' "$e" | cut -f4)
  [ -n "$m" ] && chmod "$(printf '%s' "$m" | sed 's/^-//')" "$p" 2>/dev/null
  sync
  echo "restored: $p"
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case "$cmd" in
  backup)
    for p in "$@"; do backup_one "$p"; done ;;
  install)
    allow=0
    [ "${1:-}" = "--allow-large" ] && { allow=1; shift; }
    [ $# -eq 2 ] || { echo "usage: install [--allow-large] <src> <dst>"; exit 2; }
    install_one "$1" "$2" "$allow" ;;
  check)
    [ $# -eq 1 ] || { echo "usage: check <path>"; exit 2; }
    p=$1
    echo "path: $p"
    if [ -e "$p" ] || [ -L "$p" ]; then
      echo "size: $(wc -c "$p" 2>/dev/null | awk '{print $1}')"
    else
      echo "size: - (not found)"
    fi
    if is_protected "$p"; then echo "critical: yes (overwrite refused)"; else echo "critical: no"; fi
    if r=$(restorable "$p"); then
      echo "restorable: yes"
      echo "  $r"
    else
      echo "restorable: no (rom-pkgs に status ok の ipk が無い)"
    fi
    if is_large "$p"; then echo "large: yes (>= ${LARGE_BYTES}B, keep under /opt)"; else echo "large: no"; fi
    ;;
  restore)
    for p in "$@"; do restore_one "$p"; done ;;
  restore-all)
    cut -f1 "$MAN" | while read -r p; do [ -n "$p" ] && restore_one "$p"; done ;;
  list)
    cut -f1,2 "$MAN" ;;
  verify)
    ok=0; ng=0
    while IFS="$(printf '\t')" read -r p src sum m; do
      [ -n "$p" ] || continue
      case "$src" in
        rom) cp=/rom$p ;;
        copy) cp=$FILES$p ;;
        new)
          if [ -e "$p" ] && [ "$(sha "$p")" = "$sum" ]; then ok=$((ok+1)); else echo "MISMATCH: $p"; ng=$((ng+1)); fi
          continue ;;
        *) echo "unknown: $p"; ng=$((ng+1)); continue ;;
      esac
      if [ "$(sha "$cp")" = "$sum" ]; then ok=$((ok+1)); else echo "MISMATCH: $p"; ng=$((ng+1)); fi
    done < "$MAN"
    echo "verify: ok=$ok ng=$ng"
    [ "$ng" -eq 0 ] ;;
  *)
    echo "usage: $0 {backup|install|restore|restore-all|list|verify|check} ..."
    exit 2 ;;
esac
