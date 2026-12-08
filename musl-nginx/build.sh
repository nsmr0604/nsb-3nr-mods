#!/bin/bash
# nginx 1.28.0 を /opt 版 (共有 OpenSSL) としてビルドする
#   OpenWrt の net/nginx のモジュール構成を参考に、実用的なモジュールを追加する
#
# 使い方: bash build.sh [/path/to/nginx-1.28.0.tar.gz]
#   前提: musl-openssl/build.sh 実行済み (<work>/ssl-shared)
set -euo pipefail

SRC=${1:-nginx-1.28.0.tar.gz}
WORK=${WORK:-$HOME/nb}
SSL=$WORK/ssl-shared/opt

export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH
CROSS=arm-linux-musleabihf-

[ -d "$SSL/lib" ] || { echo "共有 OpenSSL がありません: $SSL (musl-openssl/build.sh を先に)" >&2; exit 1; }

mkdir -p "$WORK"
cd "$WORK"
[ -d nginx-1.28.0 ] || tar xzf "$SRC"
cd nginx-1.28.0
make clean >/dev/null 2>&1 || true

./configure \
  --crossbuild=Linux::arm \
  --prefix=/opt \
  --sbin-path=/opt/sbin/nginx \
  --conf-path=/etc/nginx/nginx.conf \
  --error-log-path=/var/log/nginx/error.log \
  --http-log-path=/var/log/nginx/access.log \
  --pid-path=/tmp/nginx/pid \
  --lock-path=/var/lock/nginx.lock \
  --http-client-body-temp-path=/var/lib/nginx/body \
  --http-proxy-temp-path=/var/lib/nginx/proxy \
  --http-fastcgi-temp-path=/var/lib/nginx/fastcgi \
  --with-cc=${CROSS}gcc \
  --with-cc-opt="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common -I$SSL/include" \
  --with-ld-opt="-L$SSL/lib -Wl,-rpath,/opt/lib" \
  --with-threads \
  --with-http_ssl_module \
  --with-http_v2_module \
  --with-http_realip_module \
  --with-http_stub_status_module \
  --with-http_gzip_static_module \
  --with-http_gunzip_module \
  --with-http_auth_request_module \
  --with-http_dav_module \
  --with-http_slice_module \
  --with-http_sub_module \
  --with-http_secure_link_module \
  --with-pcre-jit \
  --with-pcre="$WORK/pcre2-10.45" \
  --with-zlib="$WORK/zlib-1.3.1" \
  2>&1 | tail -12

make -j1 2>&1 | tail -4

echo "=== 確認 ==="
file objs/nginx
readelf -d objs/nginx | sed -n 's/.*Shared library: \[\(.*\)\]/  NEEDED \1/p'
echo BUILD_OK
