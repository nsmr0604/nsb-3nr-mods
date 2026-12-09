#!/bin/sh
# 工場出荷 (/rom) のビルトインを復元する。
#   現在のファイルは builtin-backup が /rom を復元元として退避する (overlay 非消費)。
#   使い方: restore-vendor.sh [--yes]
set -u
DIR=$(cd "$(dirname "$0")" && pwd)
TAR=/bin/tar
SHA=
for c in /opt/bin/sha256sum /usr/bin/sha256sum /bin/sha256sum; do
  [ -x "$c" ] && SHA=$c && break
done

[ -f "$DIR/files.tar.gz" ] || { echo "files.tar.gz がありません: $DIR"; exit 1; }
if [ -n "$SHA" ]; then
  ( cd "$DIR" && "$SHA" -c SHA256SUMS ) || { echo "checksum 不一致"; exit 1; }
fi

if [ "${1:-}" != "--yes" ]; then
  echo "工場出荷 (/rom) のビルトインを復元します。"
  echo "現在のファイルは builtin-backup で退避します (overlay は消費しません)。"
  printf "continue? [y/N] "
  read -r a
  [ "$a" = "y" ] || exit 1
fi

if [ -x /usr/sbin/builtin-backup ]; then
  "$TAR" -tzf "$DIR/files.tar.gz" | while read -r p; do
    case "$p" in */) continue ;; esac
    [ -e "/$p" ] && /usr/sbin/builtin-backup backup "/$p" >/dev/null 2>&1
  done
fi

"$TAR" -C / -xzf "$DIR/files.tar.gz" || { echo "extract failed"; exit 1; }
sync
echo "restored: $DIR"
