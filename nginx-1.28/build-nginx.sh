#!/bin/bash
# nginx 1.28.0 のみ configure/make (OpenSSL/zlib/pcre2 はビルド済み)
set -euo pipefail
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH
CROSS=arm-linux-musleabihf-
W=/root/nb
INST=$W/inst
cd "$W/nginx-1.28.0"

make clean >/dev/null 2>&1 || true

./configure \
  --crossbuild=Linux::arm \
  --prefix=/usr \
  --sbin-path=/usr/sbin/nginx \
  --conf-path=/etc/nginx/nginx.conf \
  --error-log-path=/var/log/nginx/error.log \
  --http-log-path=/var/log/nginx/access.log \
  --pid-path=/tmp/nginx/pid \
  --lock-path=/var/lock/nginx.lock \
  --http-client-body-temp-path=/var/lib/nginx/body \
  --http-proxy-temp-path=/var/lib/nginx/proxy \
  --http-fastcgi-temp-path=/var/lib/nginx/fastcgi \
  --with-cc=${CROSS}gcc \
  --with-cc-opt="-static -O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common -I$INST/include" \
  --with-ld-opt="-static -L$INST/lib" \
  --with-http_ssl_module \
  --with-http_v2_module \
  --with-http_realip_module \
  --with-http_stub_status_module \
  --with-http_gzip_static_module \
  --with-pcre="$W/pcre2-10.45" \
  --with-zlib="$W/zlib-1.3.1"

make -j1

echo "=== 確認 ==="
file objs/nginx
ls -lh objs/nginx
qemu-arm-static objs/nginx -V 2>&1 | head -4
echo "BUILD6_OK"
