#!/bin/bash
# OpenSSH 10.2p1 を musl + OpenSSL 3.5.4 静的でビルド
set -euo pipefail
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH
CROSS=arm-linux-musleabihf-
W=/root/nb
INST=$W/inst
SRC=/mnt/v/NAS/analysis/musl-stack
cd "$W"

echo "=== source ==="
cp -f "$SRC/openssh-10.2p1.tar.gz" "$W/"
rm -rf "$W/openssh-10.2p1"
tar xf "$W/openssh-10.2p1.tar.gz" -C "$W"
cd "$W/openssh-10.2p1"

echo "=== configure ==="
./configure \
  --host=arm-linux-musleabihf \
  --prefix=/opt/openssh \
  --sysconfdir=/etc/ssh \
  --with-ssl-dir="$INST" \
  --with-zlib="$INST" \
  --without-pam --without-selinux --without-audit --without-kerberos5 \
  --with-privsep-path=/var/empty \
  --with-privsep-user=sshd \
  --disable-strip \
  --with-default-path=/opt/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  CC=${CROSS}gcc \
  LDFLAGS="-static" 2>&1 | tail -25

echo "=== make ==="
make -j1 2>&1 | tail -20

echo "=== result ==="
file sshd ssh ssh-keygen 2>/dev/null
ls -lh sshd ssh ssh-keygen scp sftp 2>/dev/null
echo "BUILD_OPENSSH_OK"
