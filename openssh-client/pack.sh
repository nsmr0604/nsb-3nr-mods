#!/bin/bash
# OpenSSH 10.2p1 のクライアント (ssh/scp/sftp) を /opt に追加する ipk
#   既存 openssh-modern (sshd) のビルド成果物を再利用する
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
W=${W:-/root/nb}
SRC=${SRC:-$W/openssh-root/opt/openssh/bin}
OUT=${OUT:-$HERE/../feed/bin}
PKG=openssh-client-modern
VER=10.2p1-1
ARCH=arm_cortex-a9_neon

for b in ssh scp sftp; do
  [ -x "$SRC/$b" ] || { echo "ビルド済み $b がありません: $SRC (musl/build-openssh.sh)" >&2; exit 1; }
done

P=$(mktemp -d /tmp/pkg-sshcli.XXXXXX)
mkdir -p "$P/data/opt/openssh/bin" "$P/data/opt/bin" "$P/control"
cp -f "$SRC/ssh" "$SRC/scp" "$SRC/sftp" "$P/data/opt/openssh/bin/"
chmod 0755 "$P/data/opt/openssh/bin/"*
for b in ssh scp sftp; do
  ln -sf /opt/openssh/bin/$b "$P/data/opt/bin/$b"
done

SZ=$(du -sk "$P/data" | awk '{print $1}')
cat > "$P/control/control" <<EOF
Package: ${PKG}
Version: ${VER}
Depends: musl-runtime
Section: net
Priority: optional
Maintainer: nsmr0604
Architecture: ${ARCH}
Installed-Size: ${SZ}
Description: OpenSSH 10.2p1 client (ssh/scp/sftp, musl static) in /opt/openssh/bin, with /opt/bin symlinks. Reuses openssh-modern build.
EOF
cat > "$P/control/postinst" <<'EOF'
#!/bin/sh
/opt/openssh/bin/ssh -V 2>&1 | sed -n '1s/^/openssh-client: /p'
echo "PATH: /opt/bin/ssh (musl 10.2p1) が優先されます"
exit 0
EOF
chmod 0755 "$P/control/postinst"
( cd "$P/data" && tar czf ../data.tar.gz . )
( cd "$P/control" && tar czf ../control.tar.gz . )
( cd "$P" && echo 2.0 > debian-binary && ar rc "${PKG}_${VER}_${ARCH}.ipk" debian-binary control.tar.gz data.tar.gz )
mkdir -p "$OUT"
cp -f "$P/${PKG}_${VER}_${ARCH}.ipk" "$OUT/"
rm -rf "$P"
ls -lh "$OUT/${PKG}_${VER}_${ARCH}.ipk"
echo PACK_OK
