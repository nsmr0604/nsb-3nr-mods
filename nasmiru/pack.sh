#!/bin/bash
# NASみる (nasmiruagentD) を無効化する同名・上位バージョンのパッケージを作る
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HOME/nb}
P=$WORK/pkg-nasmiruagentD
OUTDIR=${OUTDIR:-$HERE/../ipk-build/packages/nasmiruagentD}

rm -rf "$P"
mkdir -p "$P/files/etc/init.d"

cat > "$P/files/etc/init.d/nasmiruagentD" <<'EOF'
#!/bin/sh /etc/rc.common
# NASみる (nasmiruagentD) は無効化されています (nasmiruagentD 1.0-2)
# 元のスクリプトが必要な場合は、復元した 1.0-1 を再インストールしてください。
start() {
	echo "nasmiruagentD is disabled."
}
stop() {
	pkill -f '/usr/bin/nasmiruagentD\.py' 2>/dev/null
}
restart() {
	start
}
reload() {
	start
}
EOF
chmod 0755 "$P/files/etc/init.d/nasmiruagentD"

cat > "$P/meta" <<'EOF'
PKG_NAME=nasmiruagentD
PKG_VERSION=1.0-2
PKG_ARCH=g2
PKG_SECTION=utils
PKG_PRIORITY=optional
PKG_MAINTAINER=nsmr0604
PKG_DEPENDS=
PKG_PROVIDES=
PKG_DESC="Disables the NASmiru agent (drop-in replacement for nasmiruagentD 1.0-1)"
EOF

cat > "$P/postinst" <<'EOF'
#!/bin/sh
# 1) 稼働中なら停止 (init 経由ではなく対象を限定して殺す)
pkill -f '/usr/bin/nasmiruagentD\.py' 2>/dev/null

# 2) 自動起動を無効化
rm -f /etc/rc.d/S*nasmiruagentD /etc/rc.d/K*nasmiruagentD 2>/dev/null

# 3) rc.local の起動行をコメントアウト (冪等)
if [ -f /etc/rc.local ]; then
  if grep -q '^[^#].*init.d/nasmiruagentD start' /etc/rc.local 2>/dev/null; then
    sed -i 's|^\(.*init\.d/nasmiruagentD start.*\)$|# [disabled] \1|' /etc/rc.local
  fi
fi

# 4) 送信先を黒穴化 (冪等)
for h in anuapi.nasmiru.jp www.nasmiru.jp nasmiru-iothub.azure-devices.net; do
  grep -q "[[:space:]]$h\$" /etc/hosts 2>/dev/null || echo "127.0.0.1 $h" >> /etc/hosts
done

echo "nasmiruagentD: disabled (1.0-2)"
exit 0
EOF
chmod 0755 "$P/postinst"

rm -rf "$P/out"
mkdir -p "$OUTDIR"
sh "$HERE/../ipk-build/mkpkg.sh" "$P" "$P/out" 2>/dev/null || bash "$HERE/../ipk-build/mkpkg.sh" "$P" "$P/out"
cp -f "$P/out/"*.ipk "$OUTDIR/"
ls -lh "$OUTDIR"/*.ipk
echo "--- 同梱 ---"
ar p "$P/out/"*.ipk data.tar.gz | tar -tzf -
echo PACK_NASMIRU_OK
