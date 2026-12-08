# opt-bind ― /opt を HDD へ bind して overlay を節約

170MB の overlay (jffs2) を節約するため、`/opt` の大型ディレクトリを
`/volNAS/Disk1/.opt` へ bind マウントするための設定一式です。

## 効果 (実測 2026-12-09)

| | overlay 使用量 | 空き |
|---|---|---|
| 導入前 | 101.7MB | 68.3MB |
| 導入後 | **31.6MB** | **138.4MB** |

対象: `/opt/lib` (88.5MB) / `/opt/bin` (58.7MB) / `/opt/openssh` (14.5MB) /
`/opt/sbin` (1.2MB)。`/opt/etc` と `/opt/var` はフラッシュに残す。

## 配置

```
/volNAS/Disk1/.opt/lib       <- /opt/lib
/volNAS/Disk1/.opt/bin       <- /opt/bin
/volNAS/Disk1/.opt/openssh   <- /opt/openssh
/volNAS/Disk1/.opt/sbin      <- /opt/sbin
/etc/opt-bind.sh             実体 (フラッシュ)
/etc/opt-bind.list           相対パスの一覧
/etc/init.d/opt-bind         S99 の保険
/etc/hotplug.d/block/zz-opt-bind
/etc/rc.local の末尾         即時試行 (バックグラウンド)
```

## インストール

```sh
# 初回のみ: 既存 /opt を HDD へコピー (HDD マウント済みで)
mkdir -p /volNAS/Disk1/.opt
for d in lib bin openssh sbin; do cp -a /opt/$d /volNAS/Disk1/.opt/; done

sh install.sh
```

## 安全規則 (重要)

1. **`/volNAS/Disk1` がマウント済みでなければ bind しない**
   - マウント前は `/volNAS/Disk1` が overlay 上のディレクトリなので、
     bind すると空ディレクトリが固定される
2. **HDD 側のバインド先が空なら bind しない**
3. hotplug は `--wait --wait-secs 900` でマウントを待つ
4. `mkdir /tmp/.opt-bind.lock` で同時実行を直列化する
5. `tailscale` の init は `stop()` で `tailscale down` しない
   （`WantRunning=false` が state に残り、次回起動時に接続しない）
   `start()` で `up --accept-dns=false` を自動実行する

## 復旧 (起動後に /opt が空だった場合)

LAN (192.168.0.222:22) から:

```sh
grep ' /volNAS/Disk1 ' /proc/mounts
for d in lib bin openssh sbin; do umount /opt/$d 2>/dev/null; mount -o bind /volNAS/Disk1/.opt/$d /opt/$d; done
/etc/init.d/tailscale start
/etc/init.d/sshd restart
```
