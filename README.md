# nsb-3nr-mods

Elecom **NSB-3NR** (Cortina CS752x / ARMv7 Cortex-A9 / OpenWrt 系 / uClibc 0.9.32) を
いじるための**単一リポジトリ**。アプリごとに分けず、ディレクトリで管理します。

- Web / ドキュメント: <https://nsmr0604.github.io/nsb-3nr-mods/>
- opkg フィード: <https://nsmr0604.github.io/nsb-3nr-mods/>
  (`Packages` / `Packages.gz` を gh-pages ルートに配置)

## ディレクトリ

| パス | 内容 |
|---|---|
| `nginx-1.28/` | **nginx 1.28.0 + OpenSSL 3.5.10 の静的ビルドと ipk 化**（TLS + HTTP/2 + PCRE2 JIT） |
| `musl-nginx/` | **nginx 1.28.0 の /opt 版**。`musl-openssl` に動的リンクし、`/opt/sbin/nginx` に配置 |
| `musl-openssl/` | **OpenSSL 3.5.10 LTS の共有ライブラリ**。`/opt/lib` に置き `/opt/bin/openssl` を提供 |
| `libatomic/` | **GCC libatomic** を `/opt/lib` に置く独立パッケージ（quickjs-ng / python3 が使用） |
| `tailscale/` | **Tailscale 1.106.4 公式 static (arm)** を `/opt` に配置（カーネル TUN 使用） |
| `nasmiru/` | **NASみるエージェントを無効化する同名パッケージ**（`nasmiruagentD` 1.0-2、自前スタブ） |
| `musl/` | **musl 静的スタック**（OpenSSH 10.2p1 / busybox 1.36.1 / bash 5.2 / curl 8.11.1）のビルドと ipk 化 |
| `opt-bind/` | **`/opt` を HDD へ bind して overlay を節約**する設定（`opt-bind.sh` / `tailscale.init` / `install.sh`） |
| `builtin-backup/` | **ビルトイン上書きの退避・復元**（`builtin-backup.sh`）。critical は上書き禁止。**`/rom` を正本**にパッケージ単位の ipk を再構築（`mkRomPkg`、デフォルト設定込み・g2）し、HDD とローカルに保存 |
| `smartmontools/` `rsync/` `mdadm/` `e2fsprogs/` `xfsprogs/` `stunnel/` `openssh-client/` `util-linux/` `liburcu/` | **Batch 1 の現代化ビルド**（OpenWrt レシピ + musl 静的）。詳細は `docs/b1-modernization.md` |
| `idle3/` | idle3-tools (idle3ctl) の静的ビルドと ipk 化（読み取り専用の利用を推奨） |
| `ssl/` | OpenSSL 1.0.2u + Debian LTS バックポートのビルド、監査スクリプト、stunnel/lighttpd 設定、ipk |
| `nginx/` | nginx / lighttpd の実機設定と proxy 設定例 |
| `quickjs/` | QuickJS の musl ARM 静的ビルド手順と CGI サンプル |
| `ipk-build/` | opkg (.ipk) を組む共通ツール (`mkpkg.sh`) と、導入済みパッケージから復元する `salvage-ipk.sh` |
| `docs/` | 実測ナレッジ (nas.md, ssl-audit.md, network-topology.md 等) |
| `tools/make-index.py` | opkg フィードの `Packages` インデックス生成 |
| `feed/` | GitHub Pages で配信する `Packages` / `Packages.gz` と `.ipk` 本体 |
| `builtin-feed/` | **ビルトイン専用の別フィード**。`/rom` 由来の 442 ipk（g2）と索引。現代化フィードとは分離 |
| `LICENSES/` | 同梱バイナリのライセンス全文 |
| `SOURCES.md` | **ビルド元・版・ハッシュ・改変の有無（GPL 対応の根拠）** |

## 配布パッケージ

| パッケージ | 版 | 内容 |
|---|---|---|
| `nginx` | 1.28.0-2 | nginx 1.28.0（SSL + HTTP/2 + auth_request/dav/slice/gunzip/sub/secure_link、PCRE2 JIT、threads、OpenSSL 3.5.10 静的） |
| `musl-nginx` | 1.28.0-2 | nginx 1.28.0 の `/opt` 版。`musl-openssl` に動的リンク（`/opt/sbin/nginx`） |
| `musl-openssl` | 3.5.10-4 | OpenSSL 3.5.10 の共有ライブラリ（`/opt/lib`）+ `/opt/bin/openssl`（no-engine / no-legacy） |
| `tailscale` | 1.106.4-8 | Tailscale 1.106.4 公式 static (arm)。`/opt/bin`、状態は `/etc/tailscale`。起動時に自動 `up` |
| `luci-app-tailscale` | 1.0-5 | LuCI (880) の Tailscale メニュー。状態・端末一覧・設定・ログ・再起動/接続/切断 |
| `nasmiruagentD` | 1.0-2 | NASみるエージェントを無効化する同名・上位版パッケージ（自前スタブ） |
| `openssh-modern` | 10.2p1-3 | OpenSSH 10.2p1（musl 静的、OpenWrt 相当の configure）。**2222 で起動** |
| `musl-tools` | 1.0-5 | busybox 1.36.1 / bash 5.2 / curl 8.11.1（libssl 3.5.10）を `/opt/bin` に |
| `libatomic` | 1.0-1 | GCC libatomic ランタイム（`/opt/lib`）。quickjs-ng / python3 が使用 |
| `smartmontools-modern` | 7.5-2 | SMART 監視（`/opt/sbin/smartctl` `smartd`）。ベンダー版は `/usr/sbin` に残す |
| `rsync-modern` | 3.5.2-1 | rsync/rsyncd 3.5.2（CVE-2024-12084/12085 修正）。`/opt/bin` |
| `mdadm-modern` | 4.3-1 | mdadm 4.3（RAID 監視）。`/opt/sbin`、ベンダーは `/sbin` に残す |
| `e2fsprogs-modern` | 1.47.4-1 | e2fsck/mke2fs/tune2fs/resize2fs。`/opt/sbin` |
| `xfsprogs-modern` | 7.2.1-1 | xfs_repair/mkfs.xfs/xfs_db/xfs_growfs。`/opt/sbin` |
| `openssh-client-modern` | 10.2p1-1 | ssh/scp/sftp 10.2p1（musl 静的）。`/opt/bin` に symlink |
| `stunnel-modern` | 5.75-1 | stunnel 5.75（OpenSSL 3.5.10）。`/opt/bin` |
| `musl-runtime` | 1.2.5-1 | musl のローダ + libc（`/lib`、uClibc とは別 soname） |
| `idle3-tools` | 0.9.1-1 | `idle3ctl`（読み取り推奨） |
| `openssl-uclibc-bp` | 1.0.2u-2 | システム libssl の soname 互換バックポート |
| `hello-nas` | 1.0-1 | ipk ビルド確認用サンプル |
| `python3` | 3.14.10-3 | CPython 3.14.10 (musl armhf, OpenWrt レシピ)。`/opt/bin/python3`、venv/pip 対応 |
| `musl-libsqlite3` | 3.50.4-1 | SQLite 3.50.4 の共有ライブラリ (musl、`/opt/lib`) |
| `libffi` | 3.4.6-1 | libffi 3.4.6 (musl、ctypes 用) |
| `liblzma` | 5.6.4-1 | liblzma 5.6.4 (musl、lzma 用) |
| `libbz2` | 1.0.8-1 | libbz2 1.0.8 (musl、bz2 用) |
| `quickjs-ng` | 0.18.0-6 | QuickJS-ng（動的 musl、`libatomic` 依存）。`/opt/bin`、`std`/`os`/`bjson` は既定で有効 |
| `luci-i18n-japanese` | 1.0-2 | LuCI (880) の日本語化。`lang=ja` を設定し 18 ドメインの `*.ja.lmo` を導入 |
| `luci-theme-nas` | 1.0-1 | LuCI のモダンなレスポンシブテーマ（カード UI・モバイルドロワー・ダークモード） |

## opkg フィードの使い方 (NAS 側)

### 現代化フィード (nsb3nr)

```sh
# /etc/opkg.conf に 1 行追加 (既存の bcm53xx feed は壊れているので無効化してもよい)
src/gz nsb3nr https://nsmr0604.github.io/nsb-3nr-mods/

opkg update
opkg list | grep nsb3nr        # 何が配布されているか確認
opkg install musl-runtime musl-tools
opkg install nginx            # 80/443 を nginx が受ける構成へ
opkg install openssh-modern   # sshd 10.2p1 を 2222 で併存
```

### ビルトインフィード (builtin)

`/rom` 由来のビルトインを戻すための**別フィード**。現代化フィードとは混ぜない。

```sh
# GitHub Pages から
src/gz builtin https://nsmr0604.github.io/nsb-3nr-mods/builtin

# NAS 内の HDD リポジトリから (nginx で配信)
src/gz builtin http://127.0.0.1/builtin

opkg update
opkg install --force-reinstall <name>
```

個別復元は `/usr/sbin/builtin-restore-pkg <name>` を使う方が安全。
詳細は `builtin-feed/README.md`。

**注意**:

- `openssl-uclibc-bp` はシステムの `libssl.so.1.0.0` / `libcrypto.so.1.0.0`
  を置き換えます。導入前に必ずバックアップしてください (詳細 `docs/ssl-audit.md`):
  ```sh
  cp /usr/lib/libssl.so.1.0.0 /usr/lib/libssl.so.1.0.0.bak
  cp /usr/lib/libcrypto.so.1.0.0 /usr/lib/libcrypto.so.1.0.0.bak
  ```
- `nginx` は既存パッケージを **upgrade** します（設定は同梱しているので消えません）
- `openssh-modern` は `/etc/init.d/sshd` を**併存版**に差し替えます
  （旧 `/usr/sbin/sshd` は残るので、`/etc/init.d/sshd.pre-modern` で戻せます）

## ライセンス / GPL 対応

- バイナリは**上流ソースを無改変でビルド**しています（設定・ビルド手順のみ当リポジトリ）
- 正確な版・SHA-256・改変の有無は `SOURCES.md`、ライセンス全文は `LICENSES/`
- GPL の対応ソースは、記載の tarball とビルドスクリプトで完全に再現できます

## ドキュメント規約

- **文字コードは UTF-8**、ただし**使用する文字は Shift_JIS に収まるものだけ**にする
  （Windows の各ツール / 古いエディタ / 組み込み機器の表示で化けないため）
- 禁止: 絵文字、U+2460〜 の丸数字、U+2014（EM DASH）、U+FF5E（全角チルダ）、
  U+00B7（中黒）、U+2714 などのチェック記号、簡体字、ハングル
- 代替: U+2015（水平線）、U+301C（波ダッシュ）、U+30FB（中黒）、`(1)`、`○`、`×`、`※`
- 詳細な対応表は `docs/` ではなく `ipk-build/README.md` と
  グローバル knowledge の `doc-style.md` を参照
- 検査と一括修正:

```sh
python3 tools/charset.py check .        # 非対応文字の一覧 (0 件なら適合)
python3 tools/charset.py fix .          # 既知の置換表で修正
python3 tools/charset.py report .       # 文脈つきレポート
```


## パッケージを追加したとき

```sh
python3 tools/make-index.py feed
# feed/Packages と feed/Packages.gz を gh-pages ブランチに反映して push
```

## 注意

- 認証情報 (パスワード等) は **絶対にコミットしない** (ローカルの `secret.md` にのみ保管)
- 公開前にリポジトリ全体をスキャンし、パスワード/トークン/メールアドレス等の断片が
  含まれていないことを確認している。今後も追加時に同じ確認を行うこと
- 元の GPL ソースは `nsmr0604/nsb-3xx` を参照
