#!/bin/sh
# vendor-builtin-backup の tar.gz を展開し、1 ファイル単位で戻せる形にする
#   出力: /volNAS/Disk1/.builtin-backup/vendor-files/<date>/
#     root/  (展開したビルトイン)
#     files.sha256  symlinks.txt  manifest.txt  info.txt
#     restore-file.sh  restore-all.sh
set -u
DISK=/volNAS/Disk1
SRC=${1:-$DISK/.builtin-backup/vendor/latest}
TAR=/opt/bin/tar
[ -x "$TAR" ] || TAR=tar
[ -f "$SRC/files.tar.gz" ] || { echo "files.tar.gz がありません: $SRC"; exit 1; }

# 日付は src のディレクトリ名 (symlink ならリンク先)
if [ -L "$SRC" ]; then
  DATE=${DATE:-$(ls -ld "$SRC" | sed 's/.* -> //')}
else
  DATE=${DATE:-$(basename "$SRC")}
fi
OUT=$DISK/.builtin-backup/vendor-files/$DATE
mkdir -p "$OUT/root"

echo "=== extract ==="
"$TAR" -C "$OUT/root" -xzf "$SRC/files.tar.gz" || { echo "extract failed"; exit 1; }

cp -f "$SRC/manifest.txt" "$OUT/" 2>/dev/null || true
cp -f "$SRC/info.txt" "$OUT/" 2>/dev/null || true
cp -f /tmp/restore-file.sh "$OUT/restore-file.sh"
cp -f /tmp/restore-all.sh "$OUT/restore-all.sh"
chmod 0755 "$OUT/restore-file.sh" "$OUT/restore-all.sh"

echo "=== hashes ==="
( cd "$OUT/root" && find . -type f -exec /opt/bin/sha256sum {} + 2>/dev/null ) > "$OUT/files.sha256" || \
( cd "$OUT/root" && find . -type f -exec sha256sum {} + ) > "$OUT/files.sha256"
( cd "$OUT/root" && find . -type l -exec ls -l {} + ) > "$OUT/symlinks.txt" 2>/dev/null || true

ln -sfn "$DATE" "$DISK/.builtin-backup/vendor-files/latest"

echo "=== result ==="
du -sh "$OUT"
find "$OUT/root" -type f | wc -l
find "$OUT/root" -type l | wc -l
echo "VENDOR_FILES_OK $OUT"
