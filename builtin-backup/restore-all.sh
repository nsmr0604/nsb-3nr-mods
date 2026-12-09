#!/bin/sh
# ベンダービルトインを全ファイル復元する (確認あり)
#   restore-all.sh [--yes]
set -u
D=$(cd "$(dirname "$0")" && pwd)
if [ "${1:-}" != "--yes" ]; then
  echo "バックアップ内の全ファイルを / に復元します。"
  echo "現在のファイルは builtin-backup が /rom を復元元として退避します。"
  printf "continue? [y/N] "
  read -r a
  [ "$a" = "y" ] || exit 1
fi
"$D/restore-file.sh" list | while read -r p; do
  "$D/restore-file.sh" "/$p"
done
sync
echo "restore-all: done"
