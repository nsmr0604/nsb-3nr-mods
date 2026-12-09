#!/bin/sh
# 生成済みのビルトイン ipk をすべて Architecture: g2 に揃え、
# report.tsv と Packages を作り直す。
#   usage: normalize-g2.sh <dir>
set -u
DIR=${1:?dir}
cd "$DIR" || exit 1
TMP=/tmp/g2.$$

echo "=== rewrite arch to g2 ==="
for ipk in *.ipk; do
  case "$ipk" in *_g2.ipk) continue ;; esac
  rm -rf "$TMP"; mkdir -p "$TMP/c"
  ( cd "$TMP" && ar x "$DIR/$ipk" ) || { echo "ar x failed: $ipk"; continue; }
  tar xzf "$TMP/control.tar.gz" -C "$TMP/c" || { echo "tar failed: $ipk"; continue; }
  sed -i 's/^Architecture:.*/Architecture: g2/' "$TMP/c/control"
  ( cd "$TMP/c" && tar -cf - . | gzip -9n > "$TMP/control.tar.gz" )
  printf '2.0\n' > "$TMP/debian-binary"
  new=$(echo "$ipk" | sed 's/_[^_]*\.ipk$/_g2.ipk/')
  ( cd "$TMP" && ar rc "$DIR/$new" debian-binary control.tar.gz data.tar.gz ) || { echo "ar failed: $ipk"; continue; }
  rm -f "$DIR/$ipk"
  echo "g2: $new"
done
rm -rf "$TMP"

echo "=== rebuild report.tsv / Packages ==="
R=$DIR/report.tsv
T=$DIR/report.tsv.new
P=$DIR/Packages
: > "$T"
: > "$P"
for ipk in *.ipk; do
  case "$ipk" in *_g2.ipk) ;; *) continue ;; esac
  W=/tmp/pk.$$
  rm -rf "$W"; mkdir -p "$W/c"
  ar p "$DIR/$ipk" control.tar.gz | tar xzf - -C "$W/c" 2>/dev/null || { rm -rf "$W"; continue; }
  c=$W/c/control
  name=$(sed -n 's/^Package:[[:space:]]*//p' "$c" | head -1)
  ver=$(sed -n 's/^Version:[[:space:]]*//p' "$c" | head -1)
  dep=$(sed -n 's/^Depends:[[:space:]]*//p' "$c" | head -1)
  desc=$(sed -n 's/^Description:[[:space:]]*//p' "$c" | head -1)
  sz=$(wc -c < "$ipk")
  sha=$(/opt/bin/sha256sum "$ipk" 2>/dev/null | awk '{print $1}')
  [ -n "$sha" ] || sha=$(sha256sum "$ipk" | awk '{print $1}')
  printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$ver" "$ipk" "$sz" "$sha" >> "$T"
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
  } >> "$P"
  rm -rf "$W"
done
# 空/失敗だったものは旧 report から引き継ぐ
if [ -f "$R" ]; then
  awk -F'\t' '$5=="empty" || $5=="FAILED"' "$R" >> "$T"
fi
mv -f "$T" "$R"
echo "=== result ==="
wc -l "$R"
grep -c '^Package:' "$P"
du -sh "$DIR"
echo NORMALIZE_OK
