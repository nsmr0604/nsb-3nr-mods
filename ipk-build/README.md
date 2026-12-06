# NAS (NSB-3xx) 用 ipk ビルド環境

WSL(Ubuntu 24.04)上の ARM musl クロスコンパイラで **静的リンク** バイナリを作り、
OpenWrt の `opkg` (実機 0.1.8) 用 `.ipk` に固める環境です。

## 構成要素

| 役割 | 実体 |
|---|---|
| クロスコンパイラ | `~/opt/cross/arm-linux-musleabihf-cross` (gcc 11.2.1 / musl / hard-float) |
| ターゲット | Cortex-A9 ×2 / NEON / VFPv3 (`-mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard`) |
| リンク | `-static -no-pie` (実機 uClibc 0.9.32 に依存しない) |
| パッケージ化 | `mkpkg.sh` ― `ar`(debian-binary + control.tar.gz + data.tar.gz) |
| 実機 Arch | `arm_cortex-a9_neon` (実機 opkg.conf の許容値。機種固有は `g2` も可) |

初回セットアップ(WSL 内):
```
wsl bash /mnt/v/NAS/setup/fetch-toolchain.sh
```

## 使い方

```
# ビルドのみ (V:\NAS で)
.\ipk-build\build.ps1 hello-nas

# ビルドして NAS へ転送 + インストール
.\ipk-build\build.ps1 hello-nas -Deploy

# 既存版を上書き
.\ipk-build\build.ps1 hello-nas -Deploy -Force
```

## パッケージの作り方

`ipk-build\packages\<name>\` を作り、以下を置きます。

- `meta` (必須) ― `PKG_NAME` / `PKG_VERSION` / `PKG_DESC` / 必要なら
  `PKG_ARCH`(既定 `arm_cortex-a9_neon`) / `PKG_DEPENDS` / `PKG_SECTION`
- `build.sh` (任意) ― `$CC $CFLAGS` でコンパイルし `$PKG_ROOT` 配下へ配置。
  `$LDFLAGS` は必ず付ける(静的リンク)
- `files/` (任意) ― `build.sh` が無い場合のファイル一式
- `postinst` / `prerm` / `conffiles` (任意) ― そのまま `control.tar.gz` に入る

例は `packages\hello-nas\` を参照。

## 注意点

- **動的リンク不可**: 実機は uClibc 0.9.32-rc2。glibc/musl の動的バイナリは動きません。
  動的に作るなら uClibc 0.9.32 のツールチェーン(ベンダ BSP 由来)が別途必要
- カーネルモジュールは作れません (実機カーネル 3.4.86 と完全一致するビルドツリー + 署名が必要)
- 実機 `/etc/opkg.conf` に `src/gz snapshots` の重複行があり、opkg 実行ごとに警告が出ます
  (動作には影響なし。直すなら 1 行削除)
- 実機の opkg は古いため、`data.tar.xz` ではなく **gzip** で固めています

## インストール済みパッケージの復元 (`salvage-ipk.sh`)

配布元のフィードが失われた機種（本機の `g2` など）で、`/usr/lib/opkg/info` に残る
control / list / conffiles / postinst から `.ipk` を再構築します。

```sh
scp salvage-ipk.sh root@nas:/tmp/
ssh root@nas 'sh /tmp/salvage-ipk.sh -a -o /volNAS/Disk1/salvage -i'
```

| オプション | 内容 |
|---|---|
| `-o DIR` | 出力先（既定 `./salvage`） |
| `-w DIR` | 作業ディレクトリ（既定 `/tmp/salvage-work`） |
| `-a` | インストール済みの全パッケージ |
| `-f` | 既存 `.ipk` も作り直す（既定はスキップ） |
| `-s` | `.list` が空のパッケージをスキップ |
| `-n` | ドライラン（何が作られるか表示） |
| `-i` | 復元 + `Packages` / `Packages.gz` を生成 |
| `-I` | `Packages` の生成だけ |
| `-q` | 進捗表示を抑制 |
| `-k` | 失敗時に作業ディレクトリを残す |

設計上の要点:

- 出力先に `.salvage.lock` を作り、**二重起動を拒否**（同じ作業ディレクトリを壊し合わない）
- レポートは **package 単位で集約**（再実行しても重複行が残らない）
- 中断時は `trap` で作業ディレクトリとロックを掃除
- `.list` の相対パスや `..` を含む行は**拒否**して `MISSING` に計上
- `gzip -n` でタイムスタンプを埋め込まない

### 2018 年版スクリプトからの修正点

| 問題 | 修正 |
|---|---|
| `cd $OLDPD`（`$OLDPWD` の誤記）で出力先が HOME になる | `ar` をサブシェルで実行し cwd を変更しない |
| `cp` がシンボリックリンクを実体化（`/etc/resolv.conf` など） | `cp -a` でリンク・モード・所有者・mtime を保持 |
| control に opkg 追記の `Status:` 行が混入 | 生成時に除去 |
| `.list` が空のパッケージが空 ipk になる | 検出して報告（`-s` で除外可） |
| 消えたファイルが黙って欠落 | `MISSING` として件数報告 |
| 出力名が `name.pkg` で opkg の命名規則外 | `<name>_<version>_<arch>.ipk` |
| 生成物の検証が無い | ar メンバー / control / data 件数を自動検証 |
| レポートが無い | `salvage-report.tsv` に結果を出力 |

### 制約

- conffiles は**現在の内容**で固める（利用者が編集した設定も入る）
- ハードリンクは通常ファイルとして復元
- パッケージ導入後に削除されたファイルは復元不可（`MISSING`）
- 復元物は「インストール済み状態のスナップショット」であり、上流の原本と同一ではない

### 実測 (2026-12-07 / 本機)

| 項目 | 結果 |
|---|---|
| 対象 | インストール済み 473 パッケージ |
| 結果 | 成功 473 / 失敗 0（`salvage-report.tsv` で個別確認） |
| シンボリックリンク | `alsa-lib` の `libasound.so.2 -> libasound.so.2.0.0`、`base-files` の `/etc/resolv.conf -> /tmp/resolv.conf` を保持 |
| 実行ビット | `base-files` の `/bin/*.sh` が 0755 のまま |
| opkg の解釈 | `opkg install --noaction` でサンプルが "Installing ... to root..." まで到達 |
| 空 list | `hostapd` などは control のみの ipk として生成 |
| 既知の欠落 | `base-files` の `/init` `/rom/note`、旧 `bash` の `/bin/bash`（元から存在しない） |
