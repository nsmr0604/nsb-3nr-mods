#!/bin/sh
# 工場出荷イメージ /rom から、ビルトインパッケージを 1 個ずつ ipk に復元する
#   - ファイル本体は /rom/<path> から取る (overlay される前の内容)
#   - デフォルト設定は .conffiles と /rom/etc/config/* から入れる
#   - Architecture は g2 に揃える
#   出力: /volNAS/Disk1/.builtin-backup/rom-pkgs/<date>/
set -u
ROM=/rom
DISK=/volNAS/Disk1
I=$ROM/usr/lib/opkg/info
MK=${MK:-/tmp/mkRomPkg}
MKX=${MKX:-/tmp/mkExtraCfgPkg}
DATE=$(date +%Y%m%d-%H%M%S)
OUT=$DISK/.builtin-backup/rom-pkgs/$DATE
REPORT=$OUT/report.tsv

grep -q " $DISK " /proc/mounts || { echo "HDD がマウントされていません"; exit 1; }
[ -d "$I" ] || { echo "/rom の opkg DB がありません: $I"; exit 1; }
[ -x "$MK" ] || { echo "mkRomPkg がありません: $MK"; exit 1; }
mkdir -p "$OUT"
: > "$REPORT"
cd "$OUT" || exit 1

echo "=== build from /rom ($(ls "$I"/*.control | wc -l) packages) ==="
ok=0; empty=0; norom=0; failed=0
for c in "$I"/*.control; do
  name=$(basename "$c" .control)
  line=$(OUTDIR="$OUT" "$MK" "$name" 2>/dev/null)
  if [ -z "$line" ]; then
    printf '%s\t%s\t%s\t0\t-\t-\tfailed\n' "$name" "-" "-" >> "$REPORT"
    failed=$((failed + 1))
    continue
  fi
  # shellcheck disable=SC2086
  set -- $line
  st=$1; n=$2; v=$3
  case "$st" in
    OK)
      sz=$4; sha=$5; miss=$6; ipk=$7
      printf '%s\t%s\t%s\t%s\t%s\t%s\tok\n' "$n" "$v" "$ipk" "$sz" "$sha" "$miss" >> "$REPORT"
      ok=$((ok + 1)) ;;
    EMPTY)
      printf '%s\t%s\t%s\t0\t-\t0\tempty\n' "$n" "$v" "-" >> "$REPORT"
      empty=$((empty + 1)) ;;
    NOROM)
      printf '%s\t%s\t%s\t0\t-\t%s\tnorom\n' "$n" "$v" "-" "$4" >> "$REPORT"
      norom=$((norom + 1)) ;;
    *)
      printf '%s\t%s\t%s\t0\t-\t-\tfailed\n' "$n" "$v" "-" >> "$REPORT"
      failed=$((failed + 1)) ;;
  esac
done

echo "=== extra /etc defaults ==="
line=$(OUTDIR="$OUT" "$MKX" "$OUT" 2>/dev/null)
if [ -n "$line" ]; then
  # shellcheck disable=SC2086
  set -- $line
  [ "$1" = "OK" ] && printf '%s\t%s\t%s\t%s\t%s\t%s\tok\n' "$2" "$3" "$2_$3_g2.ipk" "$4" "$5" "$6" >> "$REPORT"
fi

# Packages (成功分のみ)
: > "$OUT/Packages"
while IFS="$(printf '\t')" read -r name ver ipk sz sha miss status; do
  [ "$status" = "ok" ] || continue
  c=$I/$name.control
  [ -f "$c" ] || c=/dev/null
  dep=$(sed -n 's/^Depends:[[:space:]]*//p' "$c" | head -1)
  desc=$(sed -n 's/^Description:[[:space:]]*//p' "$c" | head -1)
  {
    echo "Package: $name"
    echo "Version: $ver"
    [ -n "$dep" ] && echo "Depends: $dep"
    echo "Architecture: g2"
    echo "Filename: $ipk"
    echo "Size: $sz"
    echo "SHA256sum: $sha"
    echo "Description: ${desc:-$name}"
    echo
  } >> "$OUT/Packages"
done < "$REPORT"

# /rom 版と現在 (overlay 後) の版差
: > "$OUT/version-diff.tsv"
for c in "$I"/*.control; do
  n=$(basename "$c" .control)
  rv=$(sed -n 's/^Version:[[:space:]]*//p' "$c" | head -1)
  lc=/usr/lib/opkg/info/$n.control
  if [ -f "$lc" ]; then
    lv=$(sed -n 's/^Version:[[:space:]]*//p' "$lc" | head -1)
    if [ "$rv" = "$lv" ]; then s=same; else s=diff; fi
    printf '%s\t%s\t%s\t%s\n' "$n" "$rv" "$lv" "$s" >> "$OUT/version-diff.tsv"
  else
    printf '%s\t%s\t%s\t%s\n' "$n" "$rv" "-" "not-installed" >> "$OUT/version-diff.tsv"
  fi
done

# 現在だけにあるパッケージ (自前インストール / 更新)
( cd /usr/lib/opkg/info && ls *.control 2>/dev/null ) | sed 's/\.control$//' | sort > "$OUT/.live-names"
( cd "$I" && ls *.control 2>/dev/null ) | sed 's/\.control$//' | sort > "$OUT/.rom-names"
grep -vxF -f "$OUT/.rom-names" "$OUT/.live-names" > "$OUT/live-only.txt"
rm -f "$OUT/.live-names" "$OUT/.rom-names"

cp -f "$MK" "$OUT/mkRomPkg"
cp -f "$MKX" "$OUT/mkExtraCfgPkg"
cp -f /tmp/restore-builtin-pkg.sh "$OUT/restore-builtin-pkg.sh"
chmod 0755 "$OUT/restore-builtin-pkg.sh"
{
  echo "date=$DATE"
  echo "source=/rom"
  cat /rom/etc/build-id 2>/dev/null
  uname -a
  cat /etc/board 2>/dev/null
} > "$OUT/info.txt"

ln -sfn "$DATE" "$DISK/.builtin-backup/rom-pkgs/latest"

echo "=== result ==="
echo "ok=$ok empty=$empty norom=$norom failed=$failed"
echo "diff=$(awk -F'\t' '$4=="diff"' "$OUT/version-diff.tsv" | wc -l) live-only=$(wc -l < "$OUT/live-only.txt")"
du -sh "$OUT"
echo "ROM_PKGS_OK $OUT"
