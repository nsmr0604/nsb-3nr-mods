# builtin-backup

ビルトイン (overlay 上の `/usr` `/sbin` `/lib`) を**上書きする前**に退避し、
`/rom` と HDD のスナップショットから復元できるようにするツール。

## 退避先 (overlay を消費しない)

| 種類 | 置き場所 | コスト |
|---|---|---|
| 台帳 | `/etc/builtin-backup/manifest.tsv` | 数百バイト |
| 工場出荷ファイル | **`/rom/<path>` をそのまま復元元にする** | **0** (overlay 外) |
| /rom に無いファイル | `/volNAS/Disk1/.builtin-backup/files/` (HDD) | HDD のみ |

- **`/etc` も overlay** なので、退避コピーを `/etc` に置かない
- /rom に無く HDD も未マウントの場合は、退避できないため **上書きを拒否**する

## 方針

1. **通常のバイナリは `/opt`（HDD）に置く**（第一優先）
2. **sda マウント前にどうしても必要なものだけ**、ビルトインパスへ上書きして
   `/overlay` に置く（現在は該当なし。mdadm の組立はベンダー `/sbin/mdadm` が担当）
3. 上書きは `builtin-backup install` を使い、**元ファイルを必ず退避**する
4. 戻すときは `builtin-backup restore <path>` または `restore-all`
5. **復旧不能になるクリティカル領域は、バックアップがあっても上書き禁止**
   (`install` が `REFUSE (critical)` で拒否する)

## 使い方

```sh
# 上書き (dst が存在すれば自動で backup)
builtin-backup install /opt/bin/foo /usr/bin/foo

# 退避だけ
builtin-backup backup /usr/sbin/foo

# 復元
builtin-backup restore /usr/bin/foo
builtin-backup restore-all

# 一覧 / 検証 (sha256)
builtin-backup list
builtin-backup verify
```

- 復元元: `/rom/<path>` → HDD コピー → `new` (元が無かったので削除)
- 現在の登録: `/usr/bin/rsync` `/usr/bin/stunnel` `/usr/sbin/smartctl`
  `/usr/sbin/smartd`（いずれも `rom`、コピー無し）

## 上書き禁止 (critical) の範囲

| パス | 理由 |
|---|---|
| `/bin/*` | busybox / sh。壊れるとシェルが無くなる |
| `/sbin/init`, `/sbin/mdadm`, `/sbin/mdassemble`, `/sbin/*fsck*`, `/sbin/mount*` | 起動・RAID 組立・fsck。壊れるとデータに到達できない |
| `/lib/ld-*`, `/lib/libc.so*`, `/lib/libuClibc*`, `/lib/modules/*` | ローダ / libc / カーネルモジュール |
| `/usr/lib/libssl.so.1.0.0`, `/usr/lib/libcrypto.so.1.0.0` | 37 パッケージが依存するベンダー TLS |
| `/usr/sbin/sshd` | LAN 22 の復旧経路 |
| `/etc/preinit`, `/etc/rc.common`, `/etc/functions.sh`, `/etc/inittab` | 起動フレームワーク |
| `/etc/passwd`, `/etc/shadow`, `/etc/group`, `/etc/config/*` | 認証・UCI 設定 |
| `/usr/bin/opkg` | 復旧手段そのもの |

これらは `/opt` に新しい実体を置き、init から `/opt` を呼ぶ（上書きしない）。

## 起動時の扱い

- 通常のサービスは `/opt`（HDD）から起動する
- HDD の bind が遅れた場合は `opt-bind.sh` の `restart_services` が
  smartd / rsyncd / stunnel / mdadm 監視を起動し直す
- overlay の空きを守るため、`/usr` への輸送コピーは常設しない

## 初期化

```sh
# 必要なときだけ (現在は未使用)
sh install-overlay.sh /opt/bin/foo /usr/bin/foo
```
