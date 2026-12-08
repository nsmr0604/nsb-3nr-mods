#!/bin/bash
# Python 3.14.10 を musl ARM 向けにクロスビルド (OpenWrt の python3 パッチ適用)
set -euo pipefail
V=3.14.10
CROSS=/root/opt/cross/arm-linux-musleabihf-cross/bin/arm-linux-musleabihf-
SRC=/root/opt/py-cross-src/Python-$V
HOSTPY=/root/opt/host-py$V/bin/python3.14
OPENSSL=/root/nb/openssl-3.5.10
ZLIB=/root/nb/zlib-1.3.1
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

if [ ! -d "$SRC" ]; then
  mkdir -p /root/opt/py-cross-src
  cp -a /root/opt/py-host-src/Python-$V "$SRC" 2>/dev/null || {
    curl -sSL -o /root/opt/py-cross-src/Python-$V.tgz "https://www.python.org/ftp/python/$V/Python-$V.tgz"
    mkdir -p "$SRC"
    tar xzf /root/opt/py-cross-src/Python-$V.tgz -C "$SRC" --strip-components=1
  }
fi

# OpenWrt のパッチ
PATCHDIR=/root/opt/py-openwrt-patches
mkdir -p "$PATCHDIR"
for p in 003-do-not-run-compileall.patch 004-do-not-write-bytes-codes.patch \
         009-don-t-run-profile-task-during-cross-build.patch 024-musl-find_library.patch \
         025-choose-python-config-version.patch 026-openssl-feature-flags.patch \
         027-fix-host-build-libressl.patch; do
  [ -f "$PATCHDIR/$p" ] || curl -sSL -o "$PATCHDIR/$p" \
    "https://raw.githubusercontent.com/openwrt/packages/master/lang/python/python3/patches/$p"
done
cd "$SRC"
for p in "$PATCHDIR"/*.patch; do
  if patch -p1 --forward --silent < "$p"; then echo "applied $(basename "$p")"; else echo "SKIP $(basename "$p")"; fi
done

cat > /root/opt/py-cross.site <<'EOF'
ac_cv_file__dev_ptmx=yes
ac_cv_file__dev_ptc=no
ac_cv_buggy_getaddrinfo=no
EOF

rm -rf build-arm
mkdir build-arm
cd build-arm
CONFIG_SITE=/root/opt/py-cross.site \
../configure \
  --host=arm-linux-musleabihf \
  --build=x86_64-linux-gnu \
  --prefix=/opt \
  --exec-prefix=/opt \
  --enable-shared \
  --with-build-python="$HOSTPY" \
  CC="${CROSS}gcc" \
  --with-openssl="$OPENSSL" \
  CPPFLAGS="-I$OPENSSL/include -I$ZLIB" \
  LDFLAGS="-L$OPENSSL -L$ZLIB -Wl,-rpath,/opt/lib" \
  >/root/opt/py314-conf.log 2>&1 || { tail -20 /root/opt/py314-conf.log; exit 1; }
make -j2 >/root/opt/py314-make.log 2>&1 || { tail -30 /root/opt/py314-make.log; exit 1; }
rm -rf /root/opt/py314-root
make install DESTDIR=/root/opt/py314-root >/root/opt/py314-install.log 2>&1 || { tail -30 /root/opt/py314-install.log; exit 1; }
file /root/opt/py314-root/opt/bin/python3.14
du -sh /root/opt/py314-root/opt
