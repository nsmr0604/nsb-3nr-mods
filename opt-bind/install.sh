#!/bin/sh
# /opt を HDD へ bind する設定を実機へ入れる
#   前提: /volNAS/Disk1 がマウント済みで、/volNAS/Disk1/.opt/{lib,bin,openssh,sbin}
#         に既存の /opt 内容がコピー済みであること
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
BASE=/volNAS/Disk1/.opt

echo "=== 前提確認 ==="
grep ' /volNAS/Disk1 ' /proc/mounts || { echo "HDD がマウントされていません"; exit 1; }
for d in lib bin openssh sbin; do
  [ -d "$BASE/$d" ] || { echo "$BASE/$d がありません (先にコピーが必要)"; exit 1; }
done

echo "=== スクリプト配置 ==="
cp -f "$HERE/opt-bind.sh" /etc/opt-bind.sh
cp -f "$HERE/tailscale.init" /etc/init.d/tailscale
chmod 0755 /etc/opt-bind.sh /etc/init.d/tailscale

cat > /etc/opt-bind.list <<'EOF'
# /opt からの相対パス (1 行 1 ディレクトリ)
lib
bin
openssh
sbin
EOF
chmod 0644 /etc/opt-bind.list

cat > /etc/hotplug.d/block/zz-opt-bind <<'EOF'
#!/bin/sh
# ブロックデバイス追加時: HDD がマウントされるまで待ってから bind する
[ "$ACTION" = "add" ] || exit 0
/etc/opt-bind.sh mount --wait --wait-secs 900 --restart >>/var/log/opt-bind.log 2>&1 &
EOF
chmod 0755 /etc/hotplug.d/block/zz-opt-bind

cat > /etc/init.d/opt-bind <<'EOF'
#!/bin/sh /etc/rc.common
# /opt の bind マウント (HDD 待ちはバックグラウンド)
START=99
STOP=10

start() {
  /etc/opt-bind.sh mount --wait --wait-secs 300 --restart >/var/log/opt-bind.log 2>&1 &
}

stop() {
  /etc/opt-bind.sh unmount >/dev/null 2>&1
}
EOF
chmod 0755 /etc/init.d/opt-bind
mkdir -p /etc/rc.d
[ -e /etc/rc.d/S99opt-bind ] || ln -sf ../init.d/opt-bind /etc/rc.d/S99opt-bind

if ! grep -q 'opt-bind.sh mount' /etc/rc.local 2>/dev/null; then
  echo '/etc/opt-bind.sh mount --restart >>/var/log/opt-bind.log 2>&1 &' >> /etc/rc.local
fi

echo "=== bind ==="
/etc/opt-bind.sh mount --restart

echo "=== 検証 ==="
/etc/opt-bind.sh status
ls -l /opt/bin/tailscaled /opt/openssh/sbin/sshd
/opt/bin/python3 -V
echo "done"
