#!/bin/bash
# /opt 用ツール一式を musl 静的でビルド (busybox / bash / curl)
#   オプションは OpenWrt の busybox / utils-bash / net-curl を参考:
#     - busybox: CONFIG_EXTRA_CFLAGS で cortex-a9 + neon
#     - bash: overlayfs 向け bash_cv_getcwd_malloc=yes ほか cross キャッシュ
#     - curl: ca-bundle 既定パス, IPv6, threaded resolver, zlib, OpenSSL 3.5.10
set -euo pipefail
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH
CROSS=arm-linux-musleabihf-
W=/root/nb
SSL=$W/inst310/opt
ZLIB=/root/nb/zlib-prefix
SRC=/mnt/v/NAS/analysis/musl-stack
OUT=$W/opt-stage
FORCE=${FORCE:-0}
mkdir -p "$OUT"/bin "$OUT"/sbin "$OUT"/etc
cd "$W"

CFLAGS_ARM="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common"

echo "=== busybox 1.36.1 (static) ==="
if [ "$FORCE" = 1 ] || [ ! -f "$OUT/bin/busybox" ]; then
  cp -f "$SRC/busybox-1.36.1.tar.bz2" "$W/"
  rm -rf "$W/busybox-1.36.1"
  tar xf "$W/busybox-1.36.1.tar.bz2" -C "$W"
  cd "$W/busybox-1.36.1"
  make distclean >/dev/null 2>&1 || true
  make ARCH=arm CROSS_COMPILE=${CROSS} defconfig >/dev/null
  sed -i 's/^# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config
  sed -i 's/^CONFIG_STATIC=.*/CONFIG_STATIC=y/' .config
  sed -i 's/^CONFIG_FEATURE_INDIVIDUAL=.*/CONFIG_FEATURE_INDIVIDUAL=n/' .config
  sed -i "s|^CONFIG_EXTRA_CFLAGS=.*|CONFIG_EXTRA_CFLAGS=\"${CFLAGS_ARM}\"|" .config
  yes "" | make ARCH=arm CROSS_COMPILE=${CROSS} oldconfig >/dev/null 2>&1 || true
  make ARCH=arm CROSS_COMPILE=${CROSS} -j1 >/dev/null
  cp -f busybox "$OUT/bin/busybox"
  chmod 755 "$OUT/bin/busybox"
  echo "busybox: $(ls -l "$OUT/bin/busybox" | awk '{print $5}') bytes"
fi

echo "=== bash 5.2 (static) ==="
if [ "$FORCE" = 1 ] || [ ! -f "$OUT/bin/bash" ]; then
  cp -f "$SRC/bash-5.2.tar.gz" "$W/"
  rm -rf "$W/bash-5.2"
  tar xf "$W/bash-5.2.tar.gz" -C "$W"
  cd "$W/bash-5.2"
  # OpenWrt と同じ cross キャッシュ (getcwd_malloc は overlayfs 対策)
  ./configure --host=arm-linux-musleabihf --prefix=/opt \
    --without-bash-malloc --disable-nls --disable-rpath \
    --enable-job-control --enable-direxpand-default \
    ac_cv_func_strtoimax=yes \
    bash_cv_dev_fd=whacky \
    bash_cv_func_sigsetjmp=present \
    bash_cv_getcwd_malloc=yes \
    bash_cv_job_control_missing=present \
    bash_cv_printf_a_format=yes \
    bash_cv_sys_named_pipes=present \
    CC=${CROSS}gcc CFLAGS="$CFLAGS_ARM" LDFLAGS="-static" >/dev/null
  # bash + musl: strtoimax が libc と重複するため、bash 側の実装をアーカイブから外す
  if ! make -j1 >/dev/null 2>&1; then
    [ -f lib/sh/libsh.a ] && ${CROSS}ar d lib/sh/libsh.a strtoimax.o || true
    make -j1 >/dev/null
  fi
  cp -f bash "$OUT/bin/bash"
  chmod 755 "$OUT/bin/bash"
  echo "bash: $(ls -l "$OUT/bin/bash" | awk '{print $5}') bytes"
fi

echo "=== curl 8.11.1 (static + OpenSSL 3.5.10) ==="
if [ "$FORCE" = 1 ] || [ ! -f "$OUT/bin/curl" ]; then
  cp -f "$SRC/curl-8.11.1.tar.gz" "$W/"
  rm -rf "$W/curl-8.11.1"
  tar xf "$W/curl-8.11.1.tar.gz" -C "$W"
  cd "$W/curl-8.11.1"
  ./configure --host=arm-linux-musleabihf --prefix=/opt \
    --with-ssl="$SSL" \
    --with-zlib="$ZLIB" \
    --with-ca-bundle=/etc/ssl/certs/ca-certificates.crt \
    --enable-ipv6 \
    --enable-threaded-resolver \
    --disable-shared --enable-static \
    --disable-ldap --disable-ldaps \
    --disable-ares --disable-docs --disable-debug --disable-manual \
    --without-libpsl --without-zstd --without-brotli \
    CC="${CROSS}gcc" CFLAGS="$CFLAGS_ARM" LDFLAGS="-static" >/dev/null
  make -j1 >/dev/null
  cp -f src/curl "$OUT/bin/curl"
  chmod 755 "$OUT/bin/curl"
  echo "curl: $(ls -l "$OUT/bin/curl" | awk '{print $5}') bytes"
fi

echo "=== 結果 ==="
ls -lh "$OUT/bin"
file "$OUT/bin/"* 2>/dev/null | sed 's/,.*//'
echo "BUILD_OPT_OK"
