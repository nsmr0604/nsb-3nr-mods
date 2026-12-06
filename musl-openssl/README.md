# musl-openssl ― OpenSSL 3.5.10 (LTS) 共有ライブラリ

uClibc のファームウェアには触れず、musl 製アプリ向けに **OpenSSL 3.5.10 LTS** を
共有ライブラリとして提供します。

- システムの `libssl.so.1.0.0` / `libcrypto.so.1.0.0`（1.0.2f）は**置き換えません**
  （37 パッケージが uClibc で依存しているため）
- 別 soname の `libssl.so.3` / `libcrypto.so.3` を追加するだけ

## パッケージ内容

| パス | 内容 |
|---|---|
| `/usr/local/lib/libssl.so.3` | TLS ライブラリ |
| `/usr/local/lib/libcrypto.so.3` | 暗号ライブラリ |
| `/usr/local/lib/libatomic.so.1` | GCC ランタイム（64bit アトミック操作） |
| `/opt/bin/openssl` | CLI |
| `/opt/etc/ssl/openssl.cnf` | 設定（conffile） |

`Depends: musl-runtime`

## なぜ `/usr/local/lib` か

musl の既定検索パスは `/lib:/usr/local/lib:/usr/lib`（実機のローダから `strings` で確認）。
`/usr/local/lib` に置けば `/etc/ld-musl-armhf.path` を作らずに済み、**/opt 依存が増えない**。
soname が `libssl.so.3` なので uClibc の `libssl.so.1.0.0` とは衝突しない。

## ビルド

```sh
# openssl-3.5.10.tar.gz を用意 (SHA-256 は SOURCES.md)
bash build.sh /path/to/openssl-3.5.10.tar.gz
bash pack.sh            # ../ipk-build/mkpkg.sh で ipk 化
```

- `shared no-tests no-legacy` / `linux-armv4` / `arm-linux-musleabihf-`
- 実測: 1 コアで約 30 分

### 罠

| 症状 | 原因 | 対処 |
|---|---|---|
| `libatomic.so.1` が見つからない | OpenSSL 3 の 64bit アトミック操作 | sysroot の `libatomic.so.1` を同梱 |
| ビルドが異常に長い | WSL が 1 コア | 気長に待つ（`-j4` でも実質シリアル） |

## 実測 (2026-12-07 / NSB-3NR)

```
$ /opt/bin/openssl version
OpenSSL 3.5.10 1 Dec 2026 (Library: OpenSSL 3.5.10 1 Dec 2026)

$ /usr/bin/openssl version
OpenSSL 1.0.2f  28 Jan 2016      # ビルトインは無傷

$ /opt/bin/openssl s_client -connect example.com:443 -servername example.com
CONNECTED(00000004)
Certificate chain
 0 s:CN=example.com
```

| ファイル | サイズ |
|---|---|
| libcrypto.so.3 | 3.66MB |
| libssl.so.3 | 822KB |
| libatomic.so.1 | 22KB |
| openssl (CLI) | 891KB |
| **ipk** | **2.49MB** |
