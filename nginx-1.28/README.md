# nginx 1.28.0 (SSL + HTTP/2) ― musl 静的ビルド

標準の nginx 0.7.67 は `--with-http_ssl_module` を持たず、TLS を張れません。
そこで **nginx 1.28.0 + OpenSSL 3.5.10 + PCRE2 10.45 (JIT) + zlib 1.3.1 を完全静的**でビルドし、
既存 `nginx` パッケージを **opkg で upgrade** します。

## ビルド

```sh
bash build-nginx.sh     # OpenSSL/PCRE2/zlib のビルドを含む
bash pack-nginx.sh      # .ipk 生成
```

クロスビルドの注意:

- nginx の configure は**テストバイナリを実行**するため、WSL に musl ローダが必要
  ```sh
  cp -Lf $SYSROOT/lib/libc.so /lib/ld-musl-armhf.so.1
  ```
- PCRE2 は `--with-pcre=<pcre2 のソース dir>` で、その場でビルドされる
- OpenSSL の tarball は約 53MB。**同時ダウンロードすると壊れる**

## パッケージ

- 名前は既存と同じ `nginx`（`1.28.0-2`）で upgrade 扱い
- モジュール: `http_ssl` / `http_v2` / `realip` / `stub_status` / `gzip_static` /
  `gunzip` / `auth_request` / `dav` / `slice` / `sub` / `secure_link` / `threads` /
  `pcre-jit`（OpenWrt の nginx を参考）
- 既存パッケージの 8 ファイル（設定 5 + init + バイナリ）を同梱し、**設定が消えない**ようにする
- `postinst` は `/tmp/nginx` を作成し、`nginx -t` 成功時のみ再起動

## 動作確認

```sh
nginx -V | tr ' ' '\n' | grep -E 'http_ssl|http_v2'
curl -sk --http2 -o /dev/null -w '%{http_version}\n' https://127.0.0.1/   # 2
```
