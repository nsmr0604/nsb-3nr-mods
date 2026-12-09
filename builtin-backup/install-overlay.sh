#!/bin/sh
# ビルトインパスへ上書きする (必要最小限のときだけ使う)
#   使い方: install-overlay.sh <src> <dst> [<src> <dst> ...]
#   退避は builtin-backup が行う (critical は拒否)
set -u
BB=/usr/sbin/builtin-backup
[ -x "$BB" ] || { echo "builtin-backup がありません" >&2; exit 1; }
[ $# -ge 2 ] || { echo "usage: $0 <src> <dst> [<src> <dst> ...]" >&2; exit 2; }
rc=0
while [ $# -ge 2 ]; do
  "$BB" install "$1" "$2" || rc=1
  shift 2
done
exit $rc
