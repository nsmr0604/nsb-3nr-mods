# Batch 1: 既存パッケージの現代化 (2026-12)

OpenWrt のレシピを参照し、2010 年前後のパッケージを musl で `/opt` に併設した。
システム (uClibc) のファイルは原則残し、**別名パッケージ (`*-modern`)** と
`/opt` 配置で衝突を避けている。

## 対象と結果

| パッケージ | 旧 (ベンダー) | 新 | 配置 | OpenWrt 参照 |
|---|---|---|---|---|
| smartmontools | 5.40 (2010) | 7.5 | `/opt/sbin/smartctl`, `smartd` | `utils/smartmontools` |
| rsync | 3.1.1 (2014) | 3.5.2 (CVE-2024-12084/85) | `/opt/bin/rsync`, rsyncd init | `net/rsync` |
| mdadm | 2.6.7.2 (2008) | 4.3 | `/opt/sbin/mdadm` | `package/utils/mdadm` |
| e2fsprogs | 1.41.12 (2010) | 1.47.4 | `/opt/sbin/e2fsck` ほか | `package/utils/e2fsprogs` |
| xfsprogs | 3.1.7 (2011) | 7.2.1 | `/opt/sbin/xfs_repair` ほか | `utils/xfsprogs` |
| OpenSSH client | 5.8p1 (2011) | 10.2p1 | `/opt/bin/ssh`, `scp`, `sftp` | `net/openssh` |
| stunnel | 5.20 (2015) | 5.75 | `/opt/bin/stunnel` | `net/stunnel` |

- smartmontools: `/usr/sbin/smartctl` と `/usr/sbin/smartd` は**ベンダー版のまま残す**
  （UI/スクリプトが参照するため）。smartd は `/etc/init.d/smartd` から `/opt/sbin/smartd` を起動
- mdadm: `/sbin/mdadm` と `/sbin/mdassemble` は**ベンダー版を /rom から復元**。
  `conf.sh` は `/sbin/mdadm` を使うため 0.90 メタデータ互換を維持。監視は `/opt/sbin/mdadm`
- rsync: `rsyncd` パッケージの init を置き換え、`/opt/bin/rsync --daemon` を fork 方式で起動
- stunnel: この機体には procd が無いため、`foreground = no` にして起動する init に変更

## 同じ名前のパッケージで起きた事故 (重要)

`smartmontools` / `mdadm` / `rsync` を**同名**で作ると、opkg の upgrade で
ベンダーパッケージのファイルが「不要ファイル」として削除される。

- 実際に `/usr/sbin/smartctl` `/usr/sbin/smartd` `/sbin/mdadm` `/sbin/mdassemble`
  `/usr/bin/rsync` が消えた
- 復旧: `/rom/<path>` からコピー（`/rom` は読み取り専用の元イメージ）
- 対策: パッケージ名を **`*-modern`** にして `/opt` だけを所有する。
  ベンダー側のパスが必要なら `/rom` から復元し、`/etc/init.d` だけ差し替える

## ビルドの落とし穴

| 症状 | 原因 | 対処 |
|---|---|---|
| mdadm が `NAME_MAX` 未定義 | musl の limits.h を間接 include していない | `-include limits.h` |
| mdadm が `FALLOC_FL_ZERO_RANGE` 未定義 | musl の fcntl.h が linux/falloc.h を含まない | `-include linux/falloc.h` |
| mdadm が libudev.h を要求 | `udev.c` が無条件 include | `#ifndef NO_LIBUDEV` でガード |
| mdadm が `/run/mdadm` を使う | この機体に `/run` が無い | Makefile の `/run` を `/var/run` に置換 |
| e2fsprogs が pkg-config を要求 | configure が必須 | スタブ pkg-config を PATH に置く |
| e2fsprogs が libuuid を要求 | 外部 uuid を見に行く | `--disable-libuuid` を外して同梱版を使う |
| xfsprogs の型衝突 | `long` と `int64_t` (musl 32bit) | OpenWrt の `150-...int64_t.patch` |
| xfsprogs が uuid/uuid.h 不在 | C++ ダミーが CXXFLAGS を見る | `CXXFLAGS` にも `-I` を渡す |
| stunnel が起動直後に落ちる | procd 不在 + pidfile を nobody が作れない | 非 procd init / `pid =` を削除 / `foreground = no` |

## 検証 (実機)

```sh
/opt/sbin/smartctl -H -A /dev/sda
/opt/sbin/mdadm --detail /dev/md0
/opt/sbin/e2fsck -V
/opt/sbin/xfs_repair -V
/opt/bin/rsync --version
/opt/bin/ssh -V
/opt/bin/stunnel -version
/etc/init.d/smartd status
ps | grep -E 'smartd|rsync|stunnel|mdadm'
```

- `/dev/sdb` (1TB) に **3 pending sectors** を検出（smartd が監視）
- `/etc/mdadm.conf` に `ARRAY` 行を追加し、`--monitor` が 4 本の md を監視
