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

1. **`/rom` 復元 ipk があるビルトインは上書き可能**（現代化してよい）。
   `rom-pkgs/latest` に `status ok` の ipk があり、`builtin-restore-pkg` で戻せる
   パッケージが対象。上書き前に `builtin-backup check <path>` で確認する
2. **復旧不能になるクリティカル領域は上書き禁止**。`/opt` に実体を置き、
   init から `/opt` を呼ぶ
3. **大きいバイナリ (1MiB 以上) は `/opt` で管理**。overlay を消費しないため。
   `install` は既定で拒否し、明示する場合だけ `--allow-large`
4. sda マウント前に必要なものだけビルトインパスへ置く（現在は該当なし）
5. 上書きは `builtin-backup install` を使い、**台帳に必ず記録**する
6. 戻すときは `builtin-backup restore <path>`、`restore-all`、
   `/usr/sbin/builtin-restore-pkg <name>`

## 使い方

```sh
# 上書き可否の確認 (所有パッケージ / 復元可否 / critical / サイズ)
builtin-backup check /usr/bin/foo

# 上書き (dst が存在すれば自動で backup。critical / 大きいものは拒否)
builtin-backup install /opt/bin/foo /usr/bin/foo

# どうしても大きいものを上書きする場合だけ
builtin-backup install --allow-large /opt/bin/foo /usr/bin/foo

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
- サイズ閾値は `LARGE_BYTES`（既定 1048576）で変更できる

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

## パッケージ単位の復元 (Qiita 方式 / g2)

`/usr/lib/opkg/info/<name>.{control,list,postinst,...}` から **1 パッケージずつ ipk を
再構築**し、個別に戻せるようにする（Qiita の修正版 `mkPkg` を採用）。

### 1. `/rom` 正本（推奨・デフォルト設定込み）

工場出荷イメージ `/rom` を正本にし、**overlay される前のファイルと初期設定**を入れる。

```sh
sh /tmp/backup-rom-pkgs.sh
# 出力: /volNAS/Disk1/.builtin-backup/rom-pkgs/<date>/
#   <name>_<version>_g2.ipk   report.tsv   Packages
#   version-diff.tsv  live-only.txt  restore-builtin-pkg.sh
```

- ファイル本体は `/rom/<path>` から取る（実行中の `/usr` `/etc` ではない）
- `.conffiles` を control.tar.gz に入れる。`/etc/config/*` は `/rom` の初期値
- `/rom/etc` のうちどのパッケージにも属さない設定は
  `vendor-extra-config` ipk にまとめる（3 つの `/etc/config/*` ほか）
- `version-diff.tsv` に `/rom` 版と現在の版の差、`live-only.txt` に
  工場後に追加したパッケージを記録する
- 2026-12-09 の実績: **ok 442 / empty 21 / norom 0 / failed 0**（120MB）。
  版差 3 件、live-only 32 件

### 2. 実行中スナップショット（従来）

```sh
sh /tmp/backup-builtin-pkgs.sh
# 出力: /volNAS/Disk1/.builtin-backup/pkgs/<date>/
```

- 現在の `/usr` `/etc` の内容を固める。overlay 後の編集も含む
- 2026-12-09 の実績: **ok 434 / empty 23 / failed 0**（119MB）

### 共通

- **ビルトインはすべて `Architecture: g2`**（ファイル名も `_g2.ipk`）に揃える
- 復元（1 個だけ）:
  ```sh
  /usr/sbin/builtin-restore-pkg list        # rom-pkgs/latest を優先
  /usr/sbin/builtin-restore-pkg alsa-lib
  /usr/sbin/builtin-restore-pkg alsa-lib --force   # 依存が壊れている場合
  ```
- `BASE=/path` で別のバックアップを指定できる
- conffiles は opkg が**既存ファイルを保持**する（`--force-maintainer` を付けない限り
  初期値で上書きしない）。`/etc/config/*` の現在値は通常そのまま残る
- 空の `.list`（meta パッケージ等）は `report.tsv` に `empty`、`/rom` に実体が
  無いものは `norom` として記録し、ipk は作らない
- `base-files` は `/etc/passwd` `/etc/group` も conffiles に含む。
  復元する場合はアカウントへの影響を理解してから行う

保存先:

| 場所 | パス |
|---|---|
| HDD (/rom 正本) | `/volNAS/Disk1/.builtin-backup/rom-pkgs/<date>/` |
| HDD (実行中) | `/volNAS/Disk1/.builtin-backup/pkgs/<date>/` |
| ローカル | `V:\NAS\backup\vendor-rom-pkgs-<date>\` と `V:\NAS\backup\vendor-pkgs-<date>\` |
| 復元ツール (g2 ipk) | `/volNAS/Disk1/.builtin-backup/pkg/vendor-builtin-restore_<ver>_g2.ipk` と `V:\NAS\backup` |


## ビルトイン全体の 1 ファイル復元 (解体済み)

以前の `vendor-builtin-backup`（tar.gz を 1 個の ipk にしたもの）は**解体して廃止**した。

- HDD: `/volNAS/Disk1/.builtin-backup/vendor-files/<date>/root/`（6250 ファイル / 138 symlink）
- ローカル: `V:\NAS\backup\vendor-files-<date>\root`
- 1 パスずつ復元:
  ```sh
  /usr/sbin/builtin-restore-file list
  /usr/sbin/builtin-restore-file /usr/bin/rsync
  /usr/sbin/builtin-restore-file /lib/modules
  ```
- 復元前に `builtin-backup` が現在のファイルを退避（`/rom` 第一）
- `restore-all.sh --yes` は全ファイル復元（非推奨。個別を推奨）
- 対象: `bin` `sbin` `lib`（modules 含む）`usr/sbin`、主要な `usr/bin`、
  `libssl.so.1.0.0` `libcrypto.so.1.0.0`、`python2.7` `perl5`
- **除外**: `/etc/passwd` `/etc/shadow` `/etc/group` `/etc/init.d` `/etc/config`
  `/usr/lib/opkg`（アカウント・設定・opkg DB を壊さないため）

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
