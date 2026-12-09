# ビルド元 (SOURCES) ― ライセンス対応

本リポジトリが配布する `.ipk` は、以下の**上流ソースから再現可能にビルド**したものです。
**ソースコードの改変は行っていません**（ビルド手順・設定・パッケージ定義のみ）。
ビルドスクリプトはリポジトリ内に同梱しています。

**ライセンスは GPL / Apache / BSD / ISC / MIT のいずれも変更していません**。
各配布物は上流のライセンスのまま提供し、全文を `LICENSES/` に同梱しています。

| パッケージ | 上流 / 版 | ライセンス | 改変 | ビルド |
|---|---|---|---|---|
| `nginx` 1.28.0-2 | nginx 1.28.0 (nginx.org) + OpenSSL 3.5.10 + PCRE2 10.45 (JIT) + zlib 1.3.1 | BSD-2-Clause | なし（configure のみ） | `nginx-1.28/build-nginx.sh` |
| `musl-nginx` 1.28.0-2 | nginx 1.28.0 + OpenSSL 3.5.10（共有） + PCRE2 10.45 (JIT) + zlib 1.3.1 | BSD-2-Clause / Apache-2.0 | なし | `musl-nginx/build.sh` |
| `musl-openssl` 3.5.10-4 | OpenSSL 3.5.10 (LTS) | Apache-2.0 | なし（`no-engine` / `no-legacy` / `no-tests`） | `musl-openssl/build.sh` |
| `libatomic` 1.0-1 | GCC 11.2.1 の `libatomic.so.1` | GPLv3 + GCC Runtime Library Exception | なし | `libatomic/pack.sh` |
| `openssh-modern` 10.2p1-3 | OpenSSH 10.2p1 portable (openbsd.org) + OpenSSL 3.5.10 | ISC/BSD | なし（OpenWrt 相当の configure） | `musl/build-openssh.sh` |
| `musl-tools` 1.0-5 | busybox 1.36.1 (GPLv2) / bash 5.2 (GPLv3) / curl 8.11.1 (curl) | 同左 | なし（bash はビルド時の `ar d strtoimax.o` のみ） | `musl/build-opt.sh` |
| `tailscale` 1.106.4-8 | Tailscale 1.106.4 公式 static (arm) | BSD-3-Clause | なし（バイナリ `/opt/bin`、状態 `/etc/tailscale`、socket/log は `/var`。init は自動 `up`） | `tailscale/pack.sh` |
| `nasmiruagentD` 1.0-2 | 本リポジトリのスタブ（NASみる無効化） | MIT | ― | `nasmiru/pack.sh` |
| `musl-runtime` 1.2.5-1 | musl 1.2.5（クロスツールチェーン付属の `libc.so`） | MIT | なし | ツールチェーン由来 |
| `idle3-tools` 0.9.1-1 | idle3-tools 0.9.1 (sourceforge) | GPLv3 | なし（`LDFLAGS=-static` のみ） | `idle3/build-idle3.sh` |
| `openssl-uclibc-bp` 1.0.2u-2 | OpenSSL 1.0.2u + Debian LTS のバックポート 23 本 | OpenSSL/SSLeay | パッチ適用（Debian） | `ssl/` |
| `hello-nas` 1.0-1 | 本リポジトリのサンプル | MIT | ― | `ipk-build/` |
| `luci-i18n-japanese` 1.0-2 | 端末の `*.en.lmo` から msgid を抽出し、LuCI 公式 `base.ja.po` (0.11.1) の訳をハッシュで突き合わせ。残りは本リポジトリで翻訳 | Apache-2.0 (LuCI 由来) | 訳文のみ（コード改変なし） | `analysis/luci/build_ja.py` (V:\NAS) |
| `luci-theme-nas` 1.0-1 | LuCI 0.11 の `themes/openwrt.org` を基に、レスポンシブ CSS とモバイル用 JS を新規作成 | Apache-2.0 (LuCI 由来) | header/footer の改変 + 新規 CSS/JS | `analysis/theme/build_ipk.sh` (V:\NAS) |
| `luci-app-tailscale` 1.0-5 | 公式 `luci-app-tailscale` の機能を LuCI 0.11 向けに Lua/CBI で再実装 | Apache-2.0 (LuCI 由来) | 新規実装（公式 JS 版の移植） | `analysis/tailscale/build_ipk.sh` (V:\NAS) |
| `python3` 3.14.10-3 | OpenWrt packages `lang/python/python3` 3.14.10 + python.org (musl armhf) | PSF-2.0 | OpenWrt の 7 パッチ適用、strip + テスト削除 | `python3/package.sh` |
| `musl-libsqlite3` 3.50.4-1 | SQLite 3.50.4 amalgamation (sqlite.org) | Public Domain | なし（musl クロスビルド） | `python3/deps.sh` + `pack-libs.sh` |
| `libffi` 3.4.6-1 | libffi 3.4.6 (github.com/libffi/libffi) | MIT | なし | 同上 |
| `liblzma` 5.6.4-1 | XZ Utils 5.6.4 (tukaani.org) | 0BSD / LGPL-2.1 | なし | 同上 |
| `libbz2` 1.0.8-1 | bzip2 1.0.8 (sourceware.org) | BSD-like | なし | 同上 |
| `quickjs-ng` 0.18.0-6 | quickjs-ng 0.18.0 (github.com/quickjs-ng/quickjs) | MIT | `qjs.c` の `load_std` 既定を 1 に変更（std/os/bjson を既定で有効） | `quickjs-ng/build.sh` |
| `smartmontools-modern` 7.5-2 | smartmontools 7.5 (`utils/smartmontools`) | GPL-2.0-or-later | なし（musl 静的） | `smartmontools/build.sh` |
| `rsync-modern` 3.5.2-1 | rsync 3.5.2 (`net/rsync`) | GPL-3.0-or-later | なし（bundled popt/zlib） | `rsync/build.sh` |
| `mdadm-modern` 4.3-1 | mdadm 4.3 (`package/utils/mdadm`) | GPL-2.0 | `udev.c` の include ガード + `/run` を `/var/run` に変更 | `mdadm/build.sh` |
| `e2fsprogs-modern` 1.47.4-1 | e2fsprogs 1.47.4 (`package/utils/e2fsprogs`) | GPL-2.0 | なし（bundled uuid/blkid） | `e2fsprogs/build.sh` |
| `xfsprogs-modern` 7.2.1-1 | xfsprogs 7.2.1 (`utils/xfsprogs`) | GPL-2.0-only | OpenWrt の 4 パッチ適用 | `xfsprogs/build.sh` |
| `openssh-client-modern` 10.2p1-1 | OpenSSH 10.2p1 (`net/openssh`) | ISC/BSD | なし（openssh-modern の成果物を再利用） | `openssh-client/pack.sh` |
| `stunnel-modern` 5.75-1 | stunnel 5.75 (`net/stunnel`) | GPL-2.0-or-later | なし（musl + OpenSSL 3.5.10） | `stunnel/build.sh` |

## 上流 tarball とハッシュ (SHA-256)

| ファイル | SHA-256 |
|---|---|
| nginx-1.28.0.tar.gz | `c6b5c6b086c0df9d3ca3ff5e084c1d0ef909e6038279c71c1c3e985f576ff76a` |
| openssl-3.5.4.tar.gz | `967311f84955316969bdb1d8d4b983718ef42338639c621ec4c34fddef355e99` |
| openssl-3.5.10.tar.gz | `809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03` |
| pcre2-10.45.tar.gz | `0e138387df7835d7403b8351e2226c1377da804e0737db0e071b48f07c9d12ee` |
| zlib-1.3.1.tar.gz | `9a93b2b7dfdac77ceba5a558a580e74667dd6fede4585b91eefb60f03b72df23` |
| openssh-10.2p1.tar.gz | `ccc42c0419937959263fa1dbd16dafc18c56b984c03562d2937ce56a60f798b2` |
| busybox-1.36.1.tar.bz2 | `b8cc24c9574d809e7279c3be349795c5d5ceb6fdf19ca709f80cde50e47de314` |
| bash-5.2.tar.gz | `a139c166df7ff4471c5e0733051642ee5556c1cc8a4a78f145583c5c81ab32fb` |
| curl-8.11.1.tar.gz | `a889ac9dbba3644271bd9d1302b5c22a088893719b72be3487bc3d401e5c4e80` |
| quickjs-ng v0.18.0 (GitHub tarball) | `6e6f84e3ead8592e1694a67a0993c809204889e67d1ed59a0beda2591f7f6c9b` |
| idle3-tools-0.9.1.tgz | `9778060c7873ad2c9c40db3a7049d8ca22535427b982ff12f5bd519f703f2a02` |
| tailscale_1.106.4_arm.tgz | `6ecc5b5f00c904fb2d43c4cde328093e7fce112f3b4a844012d455dc4671550a` |

配布物のライセンス全文は `LICENSES/` に同梱しています。

## ソースの提供について

- **GPL / GPL+例外**（busybox / bash / idle3-tools / GCC ランタイム `libatomic`）は
  上流ソースを**無改変でビルド**しているため、対応するソースは上記 tarball
  （記載のハッシュで検証可能）とビルドスクリプトの組み合わせで再現できます。
  ソースの再配布が必要な場合は Issue でご連絡ください。
- **非 GPL**（Apache-2.0 / BSD / ISC / MIT）も同じ扱いです。上流の版・ハッシュ・
  ビルド手順を記載し、ライセンス全文を同梱しています（再ライセンスは行いません）。
