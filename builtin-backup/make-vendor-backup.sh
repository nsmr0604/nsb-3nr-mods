#!/bin/sh
# ベンダービルトインのバックアップを作る (NAS 上で実行)
#   出力: /volNAS/Disk1/.builtin-backup/vendor/<date>/
#     files.tar.gz  SHA256SUMS  manifest.txt  restore-vendor.sh  builtin-backup.sh  info.txt
set -u
DISK=/volNAS/Disk1
TAR=/opt/bin/tar
SHA=/opt/bin/sha256sum
[ -x "$TAR" ] || TAR=tar
[ -x "$SHA" ] || SHA=sha256sum
LIST=${1:-/tmp/vendor-list.txt}
DATE=$(date +%Y%m%d-%H%M%S)
BASE=$DISK/.builtin-backup/vendor/$DATE

grep -q " $DISK " /proc/mounts || { echo "HDD がマウントされていません"; exit 1; }
[ -f "$LIST" ] || { echo "list がありません: $LIST"; exit 1; }

# 存在するパスだけに絞る
FILTERED=/tmp/vendor-list.filtered
: > "$FILTERED"
while read -r p; do
  case "$p" in ''|'#'*) continue ;; esac
  [ -e "/rom/$p" ] && echo "$p" >> "$FILTERED"
done < "$LIST"

mkdir -p "$BASE"
echo "=== archive ==="
( cd /rom && "$TAR" -czf "$BASE/files.tar.gz" $(cat "$FILTERED") ) || { echo "tar failed"; exit 1; }
( cd "$BASE" && "$SHA" files.tar.gz > SHA256SUMS )
cp -f "$FILTERED" "$BASE/manifest.txt"
cp -f /usr/sbin/builtin-backup "$BASE/builtin-backup.sh" 2>/dev/null || true
cp -f /tmp/restore-vendor.sh "$BASE/restore-vendor.sh"
chmod 0755 "$BASE/restore-vendor.sh"
{
  echo "date=$DATE"
  uname -a
  cat /etc/board 2>/dev/null
  cat /etc/openwrt_release 2>/dev/null | head -5
} > "$BASE/info.txt"

echo "=== result ==="
ls -lh "$BASE"
du -sh "$BASE"
echo "VENDOR_BACKUP_OK $BASE"
