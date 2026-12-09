# builtin-backup

ビルトイン (overlay 上の `/usr` `/sbin` `/lib`) を**上書きする前**に退避し、
`/rom` とスナップショットから復元できるようにするツール。

## 方針

1. **通常のバイナリは `/opt`（HDD）に置く**（第一優先）
2. **sda (HDD) マウント前に必要なものだけ**、ビルトインパスへ上書きして
   `/overlay` に置く（例: rsyncd / stunnel / smartd が起動時に使うバイナリ）
3. 上書きは `builtin-backup install` を使い、**元ファイルを必ず退避**する
4. 戻すときは `builtin-backup restore <path>` または `restore-all`
5. **復旧不能になるクリティカル領域は、バックアップがあっても上書き禁止**
   (`install` が `REFUSE (critical)` で拒否する)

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

## 使い方

```sh
# 上書き (dst が存在すれば自動で backup)
builtin-backup install /opt/bin/rsync /usr/bin/rsync

# 退避だけ
builtin-backup backup /usr/sbin/smartctl

# 復元
builtin-backup restore /usr/bin/rsync
builtin-backup restore-all

# 一覧 / 検証 (sha256)
builtin-backup list
builtin-backup verify
```

- 退避先: `/etc/builtin-backup/files/<元パス>`
- 台帳: `/etc/builtin-backup/manifest.tsv`
- 復元元: 退避コピー → `/rom/<path>` の順
- `new` エントリ (元が無かったファイル) は restore で削除

## この機体での適用 (2026-12-09)

| ビルトインパス | 由来 | 理由 |
|---|---|---|
| `/usr/bin/rsync` | `/opt/bin/rsync` 3.5.2 | rsyncd が S90 (マウント前) に起動 |
| `/usr/bin/stunnel` | `/opt/bin/stunnel` 5.75 | stunnel が S90 に起動 |
| `/usr/lib/libssl.so.3` `/usr/lib/libcrypto.so.3` | `/opt/lib` 3.5.10 | stunnel の動的リンク |
| `/usr/sbin/smartctl` `/usr/sbin/smartd` | `/opt/sbin` 7.5 | smartd が S95 に起動 |

- 初期化は `install-boot-critical.sh`
- init は `/opt` を優先し、無ければ `/usr` にフォールバックする
  （`/opt` が bind される前でも起動できる）
- mdadm は 0.90 メタデータ互換のため `/sbin/mdadm` はベンダー 2.6.7.2 のまま。
  監視は `/opt/sbin/mdadm` を opt-bind 後に起動する
