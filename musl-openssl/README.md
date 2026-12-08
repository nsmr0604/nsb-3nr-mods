# musl-openssl ― OpenSSL 3.5.10 (LTS) 共有ライブラリ

uClibc のファームウェアには触れず、musl 製アプリ向けに **OpenSSL 3.5.10 LTS** を
共有ライブラリとして提供します。

- システムの `libssl.so.1.0.0` / `libcrypto.so.1.0.0`（1.0.2f）は**置き換えません**
  （37 パッケージが uClibc で依存しているため）
- 別 soname の `libssl.so.3` / `libcrypto.so.3` を追加するだけ

## パッケージ内容

| パス | 内容 |
|---|---|
| `/opt/lib/libssl.so.3` | TLS ライブラリ |
| `/opt/lib/libcrypto.so.3` | 暗号ライブラリ |
| `/opt/bin/openssl` | CLI |
| `/opt/etc/ssl/openssl.cnf` | 設定（conffile） |

`Depends: musl-runtime, libatomic`

- `libatomic.so.1` は **`libatomic` パッケージ**に分離した
  （`python3` / `quickjs-ng` も必要とするため）
- postinst が `/etc/ld-musl-armhf.path` に `/opt/lib` を冪等に追記する

## ビルド

```sh
# openssl-3.5.10.tar.gz を用意 (SHA-256 は SOURCES.md)
bash build.sh /path/to/openssl-3.5.10.tar.gz
bash pack.sh            # ../feed/bin へ ipk を出力
```

- `shared no-tests no-legacy no-engine` / `linux-armv4` / `arm-linux-musleabihf-`
- 共有版 (`ssl-shared`, ipk 用) と静的版 (`inst310`, 他パッケージの静的リンク用) を
  同じビルドから install する
- 実測: 1 コアで約 25 分

### 罠

| 症状 | 原因 | 対処 |
|---|---|---|
| Python `_ssl` が `COMP_get_type` で落ちる | `no-comp` でビルドした | `no-comp` を付けない（付けるなら Python も再ビルド） |
| `libatomic.so.1` が見つからない | OpenSSL 3 の 64bit アトミック操作 | `libatomic` パッケージを入れる |
| ビルドが異常に長い | WSL が 1 コア | 気長に待つ（`-j4` でも実質シリアル） |

## 実測 (2026-12-08 / NSB-3NR)

```
$ /opt/bin/openssl version
OpenSSL 3.5.10 1 Dec 2026 (Library: OpenSSL 3.5.10 1 Dec 2026)

$ /usr/bin/openssl version
OpenSSL 1.0.2f  28 Jan 2016      # ビルトインは無傷
```

| ファイル | サイズ |
|---|---|
| libcrypto.so.3 | 3.62MB |
| libssl.so.3 | 818KB |
| openssl (CLI) | 870KB |
| **ipk** | **2.4MB** |

- `/opt/lib` は overlay 節約のため HDD へ bind している（`nas/opt-overlay.md`）
