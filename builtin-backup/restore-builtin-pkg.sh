#!/bin/sh
# 個別のビルトインパッケージを復元する (g2 ipk)
#   list                 バックアップ一覧
#   <package>            そのパッケージだけ opkg install --force-reinstall
#   <package> --force    依存が壊れていても入れる (--force-depends)
#   BASE=/path ...       別のバックアップディレクトリを指定
set -u
BASE=${BASE:-/volNAS/Disk1/.builtin-backup/rom-pkgs/latest}
[ -d "$BASE" ] || BASE=/volNAS/Disk1/.builtin-backup/pkgs/latest
[ -d "$BASE" ] || { echo "バックアップがありません (HDD 未マウント?)"; exit 1; }

cmd=${1:-}
case "$cmd" in
  ""|-h|--help)
    echo "usage: $0 list | <package> [--force]"
    echo "base:  $BASE"
    exit 2 ;;
  list)
    if [ -f "$BASE/report.tsv" ]; then
      awk -F'\t' '
        NF>=7 { if ($7=="ok") printf "%-28s %-16s %s\n", $1, $2, $5; next }
        NF==5 { if ($5!="empty" && $5!="FAILED") printf "%-28s %-16s %s\n", $1, $2, $5 }
      ' "$BASE/report.tsv"
    else
      ls "$BASE"/*.ipk 2>/dev/null | sed 's#.*/##'
    fi
    exit 0 ;;
esac

name=$cmd
ipk=$(ls "$BASE/${name}_"*.ipk 2>/dev/null | head -1)
if [ -z "$ipk" ]; then
  echo "見つかりません: $name"
  echo "一覧: $0 list"
  exit 1
fi

if [ "${2:-}" = "--force" ]; then
  opkg install --force-reinstall --force-depends "$ipk"
else
  opkg install --force-reinstall "$ipk"
fi
