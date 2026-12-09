#!/bin/bash
# builtin-feed/bin をローカルの vendor-rom-pkgs-<date> から作り直す
#   usage: make-builtin-feed.sh [source-dir]
#   省略時は /mnt/v/NAS/backup/vendor-rom-pkgs-* の最新
set -euo pipefail

if [ "${1:-}" != "" ]; then
  SRC=$1
elif [ "${SRC:-}" != "" ]; then
  :
else
  SRC=$(ls -d /mnt/v/NAS/backup/vendor-rom-pkgs-* 2>/dev/null | sort | tail -1)
fi

[ -n "${SRC:-}" ] || { echo "usage: $0 <vendor-rom-pkgs-dir>"; exit 2; }
[ -d "$SRC" ] || { echo "not found: $SRC"; exit 1; }

D=$(cd "$(dirname "$0")" && pwd)
DST=$D/bin
mkdir -p "$DST"

# 古い ipk を残さない (同じディレクトリに集約)
find "$DST" -maxdepth 1 -type f -name '*.ipk' -delete
cp -f "$SRC"/*.ipk "$DST"/
echo "copied=$(ls "$DST"/*.ipk | wc -l)"

cd "$D/.."
python3 tools/make-index.py builtin-feed
ls -lh builtin-feed/Packages builtin-feed/Packages.gz
echo "indexed=$(grep -c '^Package:' builtin-feed/Packages)"
du -sh builtin-feed
