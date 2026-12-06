#!/bin/sh
# 旧 sshd (ビルトイン) を 22、新 sshd (OpenSSH 10) を 2222 で併存させる
set -e
B=/root/hdd-migration/ssh-dual-$(date +%Y%m%d-%H%M%S)
mkdir -p "$B"
cp -a /etc/init.d/sshd "$B/initd-sshd"
cp -a /etc/ssh/sshd_config "$B/sshd_config.modern" 2>/dev/null || true

echo "=== 1) 旧 sshd 用の設定 (22) ==="
cat > /etc/ssh/sshd_config.legacy <<'EOF'
Port 22
PidFile /var/run/sshd22.pid
HostKey /etc/ssh/ssh_host_rsa_key
HostKey /etc/ssh/ssh_host_dsa_key
RSAAuthentication yes
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys
AllowUsers root .backup
PasswordAuthentication yes
PermitRootLogin yes
UseDNS no
EOF
cat /etc/ssh/sshd_config.legacy

echo
echo "=== 2) 新 sshd の設定に PidFile を明示 (2222) ==="
grep -q '^PidFile' /etc/ssh/sshd_config || sed -i '1i PidFile /var/run/sshd.pid' /etc/ssh/sshd_config
head -3 /etc/ssh/sshd_config

echo
echo "=== 3) init スクリプトを併存版に ==="
cat > /etc/init.d/sshd <<'EOF'
#!/bin/sh /etc/rc.common
# dual sshd: legacy on 22 (/usr/sbin/sshd), modern on 2222 (/opt/openssh/sbin/sshd)
START=50
STOP=50

start() {
	mkdir -p /var/empty
	chmod 0700 /var/empty
	[ -x /usr/sbin/sshd ] && /usr/sbin/sshd -f /etc/ssh/sshd_config.legacy
	[ -x /opt/openssh/sbin/sshd ] && /opt/openssh/sbin/sshd -f /etc/ssh/sshd_config
}

stop() {
	[ -f /var/run/sshd22.pid ] && kill $(cat /var/run/sshd22.pid) 2>/dev/null
	[ -f /var/run/sshd.pid ] && kill $(cat /var/run/sshd.pid) 2>/dev/null
	true
}

restart() {
	stop
	sleep 2
	start
}

shutdown() {
	killall sshd 2>/dev/null
}
EOF
chmod 0755 /etc/init.d/sshd

echo
echo "=== 4) 構文チェック ==="
/usr/sbin/sshd -t -f /etc/ssh/sshd_config.legacy && echo "  legacy SYNTAX_OK"
/opt/openssh/sbin/sshd -t -f /etc/ssh/sshd_config && echo "  modern SYNTAX_OK"

echo
echo "=== 5) 再起動 ==="
/etc/init.d/sshd restart
sleep 3
netstat -lntp 2>/dev/null | grep -E ':22 |:2222'
echo
echo "=== 6) プロセス ==="
ps aux 2>/dev/null | grep '[s]shd' | head -4
echo "backup: $B"
