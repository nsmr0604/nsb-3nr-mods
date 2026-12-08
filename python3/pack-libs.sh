#!/bin/bash
# libffi / libsqlite3 / liblzma / libbz2 を共有ライブラリとして ipk 化
set -e
OUT=/mnt/v/NAS/nas-mods/feed/bin
ARCH=arm_cortex-a9_neon
PFX=/root/opt/pydeps

mklib() {
  name=$1; ver=$2; desc=$3; shift 3
  W=/tmp/pkg-$name
  rm -rf "$W"
  mkdir -p "$W/data/opt/lib" "$W/control"
  for f in "$@"; do cp -a "$PFX/lib/$f" "$W/data/opt/lib/"; done
  # 相対 symlink はコピーで壊れる場合があるので、念のため再作成
  SZ=$(du -sk "$W/data" | awk '{print $1}')
  cat > "$W/control/control" <<EOF
Package: ${name}
Version: ${ver}
Depends: musl-runtime
Source: ${desc}
Section: libs
Priority: optional
Maintainer: nsmr0604
Architecture: ${ARCH}
Installed-Size: ${SZ}
Description: ${desc} (musl armhf, shared library in /opt/lib).
EOF
  cat > "$W/control/postinst" <<'EOF'
#!/bin/sh
exit 0
EOF
  chmod 0755 "$W/control/postinst"
  ( cd "$W/data" && tar czf ../data.tar.gz . )
  ( cd "$W/control" && tar czf ../control.tar.gz . )
  ( cd "$W" && echo 2.0 > debian-binary && ar rc "${name}_${ver}_${ARCH}.ipk" debian-binary control.tar.gz data.tar.gz )
  cp "$W/${name}_${ver}_${ARCH}.ipk" "$OUT"/
  ls -lh "$OUT/${name}_${ver}_${ARCH}.ipk"
}

mklib libffi 3.4.6-1 "libffi 3.4.6" \
  libffi.so.8.1.4 libffi.so.8 libffi.so
mklib libsqlite3 3.50.4-1 "SQLite 3.50.4" \
  libsqlite3.so.3.50.4 libsqlite3.so.0 libsqlite3.so
mklib liblzma 5.6.4-1 "XZ Utils liblzma 5.6.4" \
  liblzma.so.5.6.4 liblzma.so.5 liblzma.so
mklib libbz2 1.0.8-1 "bzip2 libbz2 1.0.8" \
  libbz2.so.1.0.8 libbz2.so.1.0 libbz2.so
