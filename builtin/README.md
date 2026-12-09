# builtin-feed

`/rom`（工場出荷イメージ）から再構築した**ビルトインパッケージ専用の opkg リポジトリ**。
現代化フィード（リポジトリ直下の `feed/`）とは**別フィード**として扱う。

**配布は GitHub Pages のみ**。NAS 側にはローカル opkg リポジトリを作らない
（復元は HDD の `rom-pkgs` と `builtin-restore-pkg` を使う）。

## 内容

| パス | 内容 |
|---|---|
| `bin/*.ipk` | ビルトイン 442 パッケージ（すべて `Architecture: g2`） |
| `Packages` / `Packages.gz` | opkg インデックス（`Filename: bin/...`） |
| `make-builtin-feed.sh` | ローカルの `vendor-rom-pkgs-*` から `bin/` と索引を作り直す |

- 生成元: `/volNAS/Disk1/.builtin-backup/rom-pkgs/20261209-034907`（2026-12-09）
- 内訳: **ok 442 / empty 21 / norom 0 / failed 0**
- ファイル本体と `conffiles` は `/rom` 由来。overlay 後の編集は含まない
- 空の `.list` の 21 件（kernel / meta / kmod など）は ipk を作らない
- パッケージ所有外の `/rom/etc` 10 ファイルは `vendor-extra-config` として収録

## 使い方

### GitHub Pages

```sh
src/gz builtin https://nsmr0604.github.io/nsb-3nr-mods/builtin
opkg update
```

- ローカル (NAS の HDD / nginx) にはリポジトリを置かない
- ローカル復元は `/usr/sbin/builtin-restore-pkg`（HDD の `rom-pkgs`）を使う

個別復元は opkg でもできるが、通常は `builtin-restore-pkg` を使う:

```sh
/usr/sbin/builtin-restore-pkg list
/usr/sbin/builtin-restore-pkg alsa-lib
opkg install --force-reinstall <name>   # フィードから入れる場合
```

- 同名の現代化パッケージが `nsb3nr` フィードにある場合、版が新しい方が選ばれる
- ビルトインを戻すときは `--force-reinstall` を付ける
- conffiles は opkg が既存を保持する（`--force-maintainer` を付けない限り）

## 注意

- これは**工場出荷時のインストール済み状態のスナップショット**であり、上流の原本ではない
- ベンダーバイナリを含む。再配布・利用の条件は元のライセンスに従う
- `base-files` は `/etc/passwd` `/etc/group` も conffiles に含む。復元は注意して行う
- `/etc/passwd` `/etc/shadow` `/etc/group` の値そのものは `/rom` の初期値であり、
  現在のアカウント設定ではない

## 再生成

```sh
# ローカルの vendor-rom-pkgs-<date> を指定
./make-builtin-feed.sh /mnt/v/NAS/backup/vendor-rom-pkgs-20261209-034907
```
