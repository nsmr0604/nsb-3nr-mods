#!/bin/bash
# python3 3.14.10-1 (musl ARM, /opt) + 依存 .so を同梱
set -e
OUT=/mnt/v/NAS/nas-mods/feed/bin
ARCH=arm_cortex-a9_neon
R=/root/opt/py314-root2/opt
PFX=/root/opt/pydeps
STRIP=/root/opt/cross/arm-linux-musleabihf-cross/bin/arm-linux-musleabihf-strip

# strip + prune
find "$R" -type f \( -name '*.so' -o -name '*.so.*' \) -exec "$STRIP" --strip-unneeded {} + 2>/dev/null || true
"$STRIP" --strip-all "$R/bin/python3.14" 2>/dev/null || true
"$STRIP" --strip-unneeded "$R/lib/libpython3.14.so.1.0" 2>/dev/null || true
rm -rf "$R/lib/python3.14/test" "$R/lib/python3.14/idlelib" "$R/lib/python3.14/tkinter" \
       "$R/lib/python3.14/turtledemo" "$R/lib/python3.14/pydoc_data" 2>/dev/null

rm -rf /tmp/pkg-py314
mkdir -p /tmp/pkg-py314/data/opt/bin /tmp/pkg-py314/data/opt/lib /tmp/pkg-py314/control
cp -a "$R/lib/." /tmp/pkg-py314/data/opt/lib/
cp -a "$R/bin/python3.14" /tmp/pkg-py314/data/opt/bin/
chmod 0755 /tmp/pkg-py314/data/opt/bin/python3.14
ln -sf python3.14 /tmp/pkg-py314/data/opt/bin/python3

# 依存 .so は別パッケージ (libffi / libsqlite3 / liblzma / libbz2) で提供する

SZ=$(du -sk /tmp/pkg-py314/data | awk '{print $1}')
cat > /tmp/pkg-py314/control/control <<EOF
Package: python3
Version: 3.14.10-2
Depends: musl-runtime, libffi, musl-libsqlite3, liblzma, libbz2
Source: OpenWrt packages lang/python/python3 3.14.10 (+ http://python.org)
Section: utils
Priority: optional
Maintainer: nsmr0604
Architecture: ${ARCH}
Installed-Size: ${SZ}
Description: CPython 3.14.10 (musl armhf, built with OpenWrt patches). python3/pip/venv in /opt, no glibc.
EOF
cat > /tmp/pkg-py314/control/postinst <<'EOF'
#!/bin/sh
/opt/bin/python3 -V 2>&1 | sed 's/^/python3: /'
exit 0
EOF
chmod 0755 /tmp/pkg-py314/control/postinst
( cd /tmp/pkg-py314/data && tar czf ../data.tar.gz . )
( cd /tmp/pkg-py314/control && tar czf ../control.tar.gz . )
( cd /tmp/pkg-py314 && echo 2.0 > debian-binary && ar rc python3_3.14.10-2_${ARCH}.ipk debian-binary control.tar.gz data.tar.gz )
cp /tmp/pkg-py314/python3_3.14.10-2_${ARCH}.ipk "$OUT"/
ls -lh "$OUT"/python3_3.14.10-2_${ARCH}.ipk
du -sh /tmp/pkg-py314/data
