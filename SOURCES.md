# ビルド元 (SOURCES) ― GPL 対応

本リポジトリが配布する `.ipk` は、以下の**上流ソースから再現可能にビルド**したものです。
**ソースコードの改変は行っていません**（ビルド手順・設定・パッケージ定義のみ）。
ビルドスクリプトはリポジトリ内に同梱しています。

| パッケージ | 上流 / 版 | ライセンス | 改変 | ビルド |
|---|---|---|---|---|
| `nginx` 1.28.0-1 | nginx 1.28.0 (nginx.org) + OpenSSL 3.5.4 + PCRE2 10.45 + zlib 1.3.1 | BSD-2-Clause | なし（configure のみ） | `nginx-1.28/build-nginx.sh` |
| `openssh-modern` 10.2p1-2 | OpenSSH 10.2p1 portable (openbsd.org) + OpenSSL 3.5.4 | ISC/BSD | なし | `musl/build-openssh.sh` |
| `musl-tools` 1.0-4 | busybox 1.36.1 (GPLv2) / bash 5.2 (GPLv3) / curl 8.11.1 (curl) | 同左 | なし（bash はビルド時の `ar d strtoimax.o` のみ） | `musl/build-opt.sh` |
| `musl-runtime` 1.2.5-1 | musl 1.2.5（クロスツールチェーン付属の `libc.so`） | MIT | なし | ツールチェーン由来 |
| `idle3-tools` 0.9.1-1 | idle3-tools 0.9.1 (sourceforge) | GPLv3 | なし（`LDFLAGS=-static` のみ） | `idle3/build-idle3.sh` |
| `openssl-uclibc-bp` 1.0.2u-2 | OpenSSL 1.0.2u + Debian LTS のバックポート 23 本 | OpenSSL/SSLeay | パッチ適用（Debian） | `ssl/` |
| `hello-nas` 1.0-1 | 本リポジトリのサンプル | MIT | ― | `ipk-build/` |

## 上流 tarball とハッシュ (SHA-256)

| ファイル | SHA-256 |
|---|---|
| nginx-1.28.0.tar.gz | `c6b5c6b086c0df9d3ca3ff5e084c1d0ef909e6038279c71c1c3e985f576ff76a` |
| openssl-3.5.4.tar.gz | `967311f84955316969bdb1d8d4b983718ef42338639c621ec4c34fddef355e99` |
| pcre2-10.45.tar.gz | `0e138387df7835d7403b8351e2226c1377da804e0737db0e071b48f07c9d12ee` |
| zlib-1.3.1.tar.gz | `9a93b2b7dfdac77ceba5a558a580e74667dd6fede4585b91eefb60f03b72df23` |
| openssh-10.2p1.tar.gz | `ccc42c0419937959263fa1dbd16dafc18c56b984c03562d2937ce56a60f798b2` |
| busybox-1.36.1.tar.bz2 | `b8cc24c9574d809e7279c3be349795c5d5ceb6fdf19ca709f80cde50e47de314` |
| bash-5.2.tar.gz | `a139c166df7ff4471c5e0733051642ee5556c1cc8a4a78f145583c5c81ab32fb` |
| curl-8.11.1.tar.gz | `a889ac9dbba3644271bd9d1302b5c22a088893719b72be3487bc3d401e5c4e80` |
| idle3-tools-0.9.1.tgz | `9778060c7873ad2c9c40db3a7049d8ca22535427b982ff12f5bd519f703f2a02` |

配布物のライセンス全文は `LICENSES/` に同梱しています。

## GPL の「対応するソース」について

GPL のバイナリ（busybox / bash / idle3-tools）は **上流ソースを無改変でビルド**しているため、
対応するソースは上記 tarball（記載のハッシュで検証可能）と、本リポジトリのビルドスクリプトの
組み合わせで完全に再現できます。ソースの再配布が必要な場合は Issue でご連絡ください。
