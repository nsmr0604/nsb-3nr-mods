#!/bin/bash
# OpenSSH 10.2p1 を musl + OpenSSL 3.5.10 静的でビルド
#   オプションは OpenWrt の net/openssh を参考 (utmp/wtmp/lastlog 無効化、
#   etc-default-login 無効、stack protector、zero-call-used-regs)
set -euo pipefail
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH
CROSS=arm-linux-musleabihf-
W=/root/nb
SSL=$W/inst310/opt
ZLIB=/root/nb/zlib-prefix
SRC=/mnt/v/NAS/analysis/musl-stack
cd "$W"

[ -d "$SSL/lib" ] || { echo "静的 OpenSSL がありません: $SSL (musl-openssl/build.sh を先に)" >&2; exit 1; }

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
  --with-ssl-dir="$SSL" \
  --with-zlib="$ZLIB" \
  --without-pam --without-selinux --without-audit --without-kerberos5 \
  --without-bsd-auth \
  --without-ssl-engine \
  --without-security-key-builtin \
  --with-privsep-path=/var/empty \
  --with-privsep-user=sshd \
  --disable-strip \
  --disable-etc-default-login \
  --disable-lastlog \
  --disable-utmp \
  --disable-utmpx \
  --disable-wtmp \
  --disable-wtmpx \
  --with-stackprotect \
  --with-cflags-after=-fzero-call-used-regs=skip \
  --with-default-path=/opt/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  CC=${CROSS}gcc LD=${CROSS}gcc \
  PATH_PASSWD_PROG=/usr/bin/passwd \
  LDFLAGS="-static" 2>&1 | tail -20

echo "=== make ==="
make -j1 2>&1 | tail -10

echo "=== install (staging) ==="
rm -rf "$W/openssh-root"
make install DESTDIR="$W/openssh-root" >/dev/null
mkdir -p "$W/openssh-root/var/empty"
chmod 700 "$W/openssh-root/var/empty"
for f in sbin/sshd bin/ssh bin/scp bin/sftp bin/ssh-keygen libexec/sftp-server libexec/sshd-auth libexec/sshd-session; do
  [ -f "$W/openssh-root/opt/openssh/$f" ] && ${CROSS}strip --strip-all "$W/openssh-root/opt/openssh/$f" 2>/dev/null || true
done

echo "=== result ==="
file sshd ssh ssh-keygen 2>/dev/null
"$W/openssh-root/opt/openssh/sbin/sshd" -V 2>&1 | head -2 || true
ls -lh "$W/openssh-root/opt/openssh/sbin/sshd" "$W/openssh-root/opt/openssh/bin/ssh" 2>/dev/null
echo "BUILD_OPENSSH_OK"
