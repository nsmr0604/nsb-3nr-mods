#!/bin/bash
# /opt 配備物を opkg 用 .ipk にまとめる (WSL 内で組み立て)
#   前提: build-openssh.sh / build-opt.sh 実行済み
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
W=/root/nb
OUT=${OUT:-$HERE/../feed/bin}
mkdir -p "$OUT"

mk() {
  local name=$1
  rm -rf "/root/pkg-$name/out"
  sh /mnt/v/NAS/ipk-build/mkpkg.sh "/root/pkg-$name" "/root/pkg-$name/out"
  cp -f "/root/pkg-$name/out/"*.ipk "$OUT/"
}

# ---------- musl-tools ----------
P=/root/pkg-musl-tools
rm -rf "$P"
mkdir -p "$P/files/opt/bin" "$P/files/etc/profile.d"
cp -f "$W/opt-stage/bin/busybox" "$P/files/opt/bin/busybox"
cp -f "$W/opt-stage/bin/bash" "$P/files/opt/bin/bash"
cp -f "$W/opt-stage/bin/curl" "$P/files/opt/bin/curl"
chmod 0755 "$P/files/opt/bin/"*
cat > "$P/files/etc/profile.d/musl-tools.sh" <<'EOF'
# musl static tools (/opt) - added by musl-tools package
case ":$PATH:" in
  *:/opt/bin:*) ;;
  *) PATH=/opt/bin:/opt/sbin:$PATH; export PATH ;;
esac
EOF
chmod 0644 "$P/files/etc/profile.d/musl-tools.sh"
cat > "$P/postinst" <<'EOF'
#!/bin/sh
# busybox アプレットの symlink を作る (冪等)
APPLETS="ls cat cp mv rm mkdir rmdir ln chmod chown touch stat find grep egrep fgrep sed awk cut sort uniq head tail tr wc diff tar gzip gunzip bzip2 xz unzip tee du df vi less wget nc ping date sleep seq xargs which basename dirname md5sum sha256sum base64 env id whoami uname printf test expr od hexdump strings timeout"
for a in $APPLETS; do
  [ -e "/opt/bin/$a" ] || ln -s busybox "/opt/bin/$a"
done
exit 0
EOF
cat > "$P/prerm" <<'EOF'
#!/bin/sh
APPLETS="ls cat cp mv rm mkdir rmdir ln chmod chown touch stat find grep egrep fgrep sed awk cut sort uniq head tail tr wc diff tar gzip gunzip bzip2 xz unzip tee du df vi less wget nc ping date sleep seq xargs which basename dirname md5sum sha256sum base64 env id whoami uname printf test expr od hexdump strings timeout"
for a in $APPLETS; do
  [ -L "/opt/bin/$a" ] && rm -f "/opt/bin/$a"
done
exit 0
EOF
chmod 0755 "$P/postinst" "$P/prerm"
cat > "$P/conffiles" <<'EOF'
/etc/profile.d/musl-tools.sh
EOF
cat > "$P/meta" <<'EOF'
PKG_NAME=musl-tools
PKG_VERSION=1.0-5
PKG_ARCH=arm_cortex-a9_neon
PKG_SECTION=utils
PKG_PRIORITY=optional
PKG_MAINTAINER=nsmr0604
PKG_DEPENDS="musl-runtime, musl-openssl"
PKG_PROVIDES=
PKG_DESC="musl builds of busybox 1.36.1, bash 5.2 and curl 8.11.1 (libssl 3.5.10) installed under /opt; OpenWrt-style cross settings"
EOF

# ---------- openssh-modern ----------
P=/root/pkg-openssh-modern
rm -rf "$P"
mkdir -p "$P/files/opt/openssh/sbin" "$P/files/opt/openssh/bin" "$P/files/opt/openssh/libexec"
cp -a "$W/openssh-root/opt/openssh/sbin/sshd" "$P/files/opt/openssh/sbin/"
cp -a "$W/openssh-root/opt/openssh/bin/ssh-keygen" "$P/files/opt/openssh/bin/"
for f in sshd-auth sshd-session sftp-server; do
  cp -a "$W/openssh-root/opt/openssh/libexec/$f" "$P/files/opt/openssh/libexec/"
done
cat > "$P/postinst" <<'EOF'
#!/bin/sh
# sshd を OpenSSH 10 (musl 静的) に切り替える
CFG=/etc/ssh/sshd_config
[ -f "$CFG" ] || : > "$CFG"
# 旧設定のバックアップ
[ -f "$CFG.pre-modern" ] || cp -a "$CFG" "$CFG.pre-modern"
# OpenSSH 10 は RSAAuthentication 等の廃止ディレクティブで起動失敗する
sed -i '/^[[:space:]]*RSAAuthentication/d' "$CFG"
grep -q '^Port ' "$CFG" || echo 'Port 2222' >> "$CFG"
grep -q '^HostKey /opt/openssh' "$CFG" || {
  sed -i '1i HostKey /opt/openssh/etc/ssh_host_ed25519_key' "$CFG"
}
# ホスト鍵が無ければ生成
mkdir -p /opt/openssh/etc
[ -f /opt/openssh/etc/ssh_host_ed25519_key ] || /opt/openssh/bin/ssh-keygen -t ed25519 -N '' -f /opt/openssh/etc/ssh_host_ed25519_key >/dev/null
[ -f /opt/openssh/etc/ssh_host_rsa_key ] || /opt/openssh/bin/ssh-keygen -t rsa -b 3072 -N '' -f /opt/openssh/etc/ssh_host_rsa_key >/dev/null
chmod 600 /opt/openssh/etc/ssh_host_*_key 2>/dev/null
# init スクリプトを新バイナリへ (旧 /usr/sbin/sshd は残す)
if [ -f /etc/init.d/sshd ] && ! grep -q '/opt/openssh/sbin/sshd' /etc/init.d/sshd; then
  [ -f /etc/init.d/sshd.pre-modern ] || cp -a /etc/init.d/sshd /etc/init.d/sshd.pre-modern
  sed -i 's|/usr/sbin/sshd|/opt/openssh/sbin/sshd|g' /etc/init.d/sshd
fi
mkdir -p /var/empty; chmod 700 /var/empty
/opt/openssh/sbin/sshd -t -f "$CFG" 2>/dev/null && /etc/init.d/sshd restart >/dev/null 2>&1
exit 0
EOF
chmod 0755 "$P/postinst"
cat > "$P/meta" <<'EOF'
PKG_NAME=openssh-modern
PKG_VERSION=10.2p1-3
PKG_ARCH=arm_cortex-a9_neon
PKG_SECTION=net
PKG_PRIORITY=optional
PKG_MAINTAINER=nsmr0604
PKG_DEPENDS=
PKG_PROVIDES=openssh-server
PKG_DESC="OpenSSH 10.2p1 (musl static + OpenSSL 3.5.10) under /opt; OpenWrt-style configure (no utmp/wtmp/lastlog, stack protector)"
EOF

mk musl-tools
mk openssh-modern

# 旧版を掃除
rm -f "$OUT/musl-tools_1.0-4_arm_cortex-a9_neon.ipk" \
      "$OUT/openssh-modern_10.2p1-2_arm_cortex-a9_neon.ipk"

echo "=== 成果物 ==="
ls -lh "$OUT"/musl-tools_*.ipk "$OUT"/openssh-modern_*.ipk
echo BUILD_IPK_OK
