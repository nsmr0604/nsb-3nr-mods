# quickjs-ng (動的 musl)

`quickjs-ng` を **musl ARM 向けに動的リンク**でビルドし、`/opt/bin/qjs` と
`/opt/bin/qjsc` を opkg で入れるパッケージ。従来の `quickjs` (2024-01-13) の後継。

- 上流: https://github.com/quickjs-ng/quickjs (MIT)
- 版: 0.18.0 / パッケージ 0.18.0-2
- リンク方式:
  - **libc は動的**: interpreter `/lib/ld-musl-armhf.so.1`、`NEEDED libc.so`
    (`musl-runtime` に依存)
  - **libatomic は静的取り込み**: ARMv7 の 64bit アトミック用。`musl-openssl` の
    `/usr/local/lib/libatomic.so.1` に依存しないようにしている
- ビルド: WSL + `arm-linux-musleabihf-gcc` 11.2.1 + cmake
  ```
  cmake -B build-dyn -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=arm \
    -DCMAKE_C_COMPILER=<cross gcc> -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_C_STANDARD_LIBRARIES="-Wl,-Bstatic -latomic -Wl,-Bdynamic" \
    -DQJS_BUILD_EXAMPLES=OFF
  ```
- 生成物: `qjs` / `qjsc` (約 1.1MB、strip 済み)

## 実機での注意

- **`std` / `os` / `bjson` は既定でグローバルではない**。`--std` を付けると
  従来と同じように `std.getenv()` などが使える
- CGI で使うときは `qjs --std app.js "$REQUEST_URI"` のように起動する
- `musl-runtime` を消すと動かない (Depends で入る)

## ビルド

```sh
bash build.sh
```
