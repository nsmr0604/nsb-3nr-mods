#!/bin/sh
# ベンダービルトインを 1 パスだけ復元する
#   restore-file.sh list
#   restore-file.sh <path>        (例: /usr/bin/rsync)
set -u
D=$(cd "$(dirname "$0")" && pwd)
ROOT=$D/root
cmd=${1:-}
case "$cmd" in
  ""|-h|--help)
    echo "usage: $0 list | <path>"
    echo "example: $0 /usr/bin/rsync"
    exit 2 ;;
  list)
    cd "$ROOT" || exit 1
    find . \( -type f -o -type l \) | sed 's#^\./##' | sort
    exit 0 ;;
esac

p=${cmd#/}
case "$p" in
  *..*|'') echo "invalid path: $cmd"; exit 1 ;;
esac
src=$ROOT/$p
[ -e "$src" ] || [ -L "$src" ] || { echo "not found in backup: /$p"; exit 1; }

# 現在のファイルを退避 (/rom 第一、overlay は消費しない)
if [ -x /usr/sbin/builtin-backup ]; then
  /usr/sbin/builtin-backup backup "/$p" >/dev/null 2>&1 || true
fi

mkdir -p "$(dirname "/$p")"
cp -a "$src" "/$p" || { echo "copy failed: /$p"; exit 1; }
sync
echo "restored: /$p"
