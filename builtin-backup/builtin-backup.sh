#!/bin/sh
# builtin-backup: ビルトイン (overlay) のファイルを上書きする前に退避し、
# 必要なら復元する。復元元は /etc/builtin-backup/files (実コピー) を優先し、
# 無ければ /rom (工場出荷イメージ) を使う。
#
#   builtin-backup backup <path>...
#   builtin-backup install <src> <dst>
#   builtin-backup restore <path>...
#   builtin-backup restore-all
#   builtin-backup list
#   builtin-backup verify
set -u
BASE=${BASE:-/etc/builtin-backup}
FILES=$BASE/files
MAN=$BASE/manifest.tsv
mkdir -p "$BASE" "$FILES"
[ -f "$MAN" ] || : > "$MAN"

sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }
mode() { ls -l "$1" 2>/dev/null | cut -c1-10; }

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

backup_one() {
  p=$1
  [ -e "$p" ] || { echo "skip (not found): $p"; return 0; }
  [ -n "$(find_entry "$p")" ] && { echo "already: $p"; return 0; }
  d=$FILES$p
  mkdir -p "$(dirname "$d")"
  cp -a "$p" "$d" 2>/dev/null || { echo "backup failed: $p"; return 1; }
  printf '%s\t%s\t%s\t%s\n' "$p" "copy" "$(sha "$d")" "$(mode "$d")" >> "$MAN"
  echo "backed up: $p"
}

install_one() {
  src=$1; dst=$2
  [ -f "$src" ] || { echo "no source: $src"; return 1; }
  if is_protected "$dst"; then
    echo "REFUSE (critical, cannot restore): $dst"
    return 1
  fi
  backup_one "$dst"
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
  if [ "$src" = "copy" ]; then
    cp -a "$FILES$p" "$p" || return 1
  elif [ "$src" = "new" ]; then
    rm -f "$p"
    echo "removed (was new): $p"
    return 0
  elif [ -e "/rom$p" ]; then
    cp -a "/rom$p" "$p" || return 1
  else
    echo "no backup for: $p"; return 1
  fi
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
    [ $# -eq 2 ] || { echo "usage: install <src> <dst>"; exit 2; }
    install_one "$1" "$2" ;;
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
      if [ "$src" = "new" ]; then
        if [ -e "$p" ] && [ "$(sha "$p")" = "$sum" ]; then ok=$((ok+1)); else echo "MISMATCH: $p"; ng=$((ng+1)); fi
        continue
      fi
      cp=$FILES$p
      [ -e "$cp" ] || cp=/rom$p
      if [ "$(sha "$cp")" = "$sum" ]; then ok=$((ok+1)); else echo "MISMATCH: $p"; ng=$((ng+1)); fi
    done < "$MAN"
    echo "verify: ok=$ok ng=$ng"
    [ "$ng" -eq 0 ] ;;
  *)
    echo "usage: $0 {backup|install|restore|restore-all|list|verify} ..."
    exit 2 ;;
esac
