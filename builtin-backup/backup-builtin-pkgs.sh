#!/bin/sh
# 導入済みのベンダーパッケージを 1 個ずつ ipk に復元する
#   /usr/lib/opkg/info/<name>.{control,list,...} から mkPkg で再構築
#   出力: /volNAS/Disk1/.builtin-backup/pkgs/<date>/
set -u
DISK=/volNAS/Disk1
MK=${MK:-/tmp/mkPkg}
DATE=$(date +%Y%m%d-%H%M%S)
OUT=$DISK/.builtin-backup/pkgs/$DATE
REPORT=$OUT/report.tsv

grep -q " $DISK " /proc/mounts || { echo "HDD がマウントされていません"; exit 1; }
[ -x "$MK" ] || { echo "mkPkg がありません: $MK"; exit 1; }
mkdir -p "$OUT"
: > "$REPORT"
cd "$OUT" || exit 1

opkg list-installed | while read -r name dash ver; do
  [ "${dash:-}" = "-" ] || continue
  case "$name" in
    hello-nas|idle3-tools|nasmiruagentD|nasmon|luci-theme-nas|luci-i18n-japanese|\
    openssl-uclibc-bp|nginx|musl-*|python3|quickjs-ng|tailscale|openssh-modern|\
    libatomic|libffi|liblzma|libbz2|musl-libsqlite3|luci-app-tailscale)
      continue ;;
  esac
  control=/usr/lib/opkg/info/$name.control
  [ -f "$control" ] || continue
  maint=$(sed -n 's/^Maintainer:[[:space:]]*//p' "$control" | head -1)
  case "$maint" in *nsmr0604*) continue ;; esac
  list=/usr/lib/opkg/info/$name.list
  if [ ! -s "$list" ]; then
    printf '%s\t%s\t%s\t0\tempty\n' "$name" "$ver" "-" >> "$REPORT"
    continue
  fi
  if "$MK" "$name" >/dev/null 2>&1; then
    ipk=$(ls "$name"_*.ipk 2>/dev/null | head -1)
    if [ -n "$ipk" ]; then
      sz=$(wc -c < "$ipk")
      sha=$(/opt/bin/sha256sum "$ipk" 2>/dev/null | awk '{print $1}')
      [ -n "$sha" ] || sha=$(sha256sum "$ipk" | awk '{print $1}')
      printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$ver" "$ipk" "$sz" "$sha" >> "$REPORT"
    else
      printf '%s\t%s\t%s\t0\tFAILED\n' "$name" "$ver" "-" >> "$REPORT"
    fi
  else
    printf '%s\t%s\t%s\t0\tFAILED\n' "$name" "$ver" "-" >> "$REPORT"
  fi
done

# ローカル feed 用の Packages (成功分のみ)
: > "$OUT/Packages"
while IFS="$(printf '\t')" read -r name ver ipk sz sha status; do
  [ -n "$ipk" ] || continue
  case "$status" in empty|FAILED) continue ;; esac
  c=/usr/lib/opkg/info/$name.control
  arch=$(sed -n 's/^Architecture:[[:space:]]*//p' "$c" | head -1)
  dep=$(sed -n 's/^Depends:[[:space:]]*//p' "$c" | head -1)
  desc=$(sed -n 's/^Description:[[:space:]]*//p' "$c" | head -1)
  {
    echo "Package: $name"
    echo "Version: $ver"
    [ -n "$dep" ] && echo "Depends: $dep"
    echo "Architecture: ${arch:-all}"
    echo "Filename: $ipk"
    echo "Size: $sz"
    echo "SHA256sum: $sha"
    echo "Description: ${desc:-$name}"
    echo
  } >> "$OUT/Packages"
done < "$REPORT"

cp -f "$MK" "$OUT/mkPkg"
cp -f /tmp/restore-builtin-pkg.sh "$OUT/restore-builtin-pkg.sh"
chmod 0755 "$OUT/restore-builtin-pkg.sh"
{
  echo "date=$DATE"
  uname -a
  cat /etc/board 2>/dev/null
} > "$OUT/info.txt"

ln -sfn "$DATE" "$DISK/.builtin-backup/pkgs/latest"

ok=$(awk -F'\t' '$5!="empty" && $5!="FAILED"' "$REPORT" | wc -l)
empty=$(awk -F'\t' '$5=="empty"' "$REPORT" | wc -l)
fail=$(awk -F'\t' '$5=="FAILED"' "$REPORT" | wc -l)
echo "=== result ==="
echo "ok=$ok empty=$empty failed=$fail"
du -sh "$OUT"
ls -lh "$OUT" | head
echo "BUILTIN_PKGS_OK $OUT"
