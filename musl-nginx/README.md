# musl-nginx ― nginx 1.28.0（/opt 配置・共有 OpenSSL）

同じ nginx 1.28.0 を、**`/opt` 配置で `musl-openssl` に動的リンク**した版です。
ビルトインを置き換える `nginx` パッケージ（静的リンク・`/usr/sbin`）と対になります。

| | `nginx`（静的） | `musl-nginx`（本パッケージ） |
|---|---|---|
| 実行ファイル | `/usr/sbin/nginx` | `/opt/sbin/nginx` |
| OpenSSL | 静的 3.5.4 を内包 | 動的 3.5.10（`musl-openssl`） |
| NEEDED | `libc.so` のみ | `libssl.so.3` / `libcrypto.so.3` / `libc.so` |
| バイナリ | 10.6MB | 1.26MB |
| ipk | 4.6MB | 562KB |
| /opt 依存 | なし | あり |

設定は**共通**（`/etc/nginx/nginx.conf`）。pid も `/tmp/nginx/pid` で共通なので排他。

## パッケージ内容

| パス | 内容 |
|---|---|
| `/opt/sbin/nginx` | 本体 |
| `/opt/sbin/nginx-switch` | `system` / `opt` の切替（失敗時はシステム版へフォールバック） |
| `/opt/etc/init.d/nginx-opt` | 手動起動用 init |

`Depends: musl-openssl`

## 切替

```sh
/opt/sbin/nginx-switch opt      # /opt 版で起動
/opt/sbin/nginx-switch system   # /usr/sbin/nginx に戻す
```

`/etc/init.d/nginx` は `/usr/sbin/nginx` のままなので、再起動後は静的版で起動します。

## ビルド

```sh
# 事前に musl-openssl の staging (<work>/ssl-shared) が必要
bash build.sh /path/to/nginx-1.28.0.tar.gz
bash pack.sh
```

configure の要点:

- `--sbin-path=/opt/sbin/nginx`、`--conf-path=/etc/nginx/nginx.conf` は既存設定を共有
- `--with-cc-opt=-I<shared>/include`
- `--with-ld-opt="-L<shared>/lib -Wl,-rpath,/usr/local/lib"`（`-static` を付けない）
- PCRE2 / zlib はソースディレクトリ指定で静的ビルド

## 実測 (2026-12-07)

```
$ /opt/sbin/nginx -V
nginx version: nginx/1.28.0
built with OpenSSL 3.5.10 1 Dec 2026

$ curl -k -o /dev/null -w '%{http_code}\n' https://127.0.0.1/    -> 200
$ echo | openssl s_client -alpn h2 -connect 127.0.0.1:443
ALPN protocol: h2        (TLSv1.3)
```

80 / 443 / 8080 / 8443 のすべてで 200 を確認。
