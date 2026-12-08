# quickjs-ng (動的 musl)

`quickjs-ng` を **musl ARM 向けに動的リンク**でビルドし、`/opt/bin/qjs` と
`/opt/bin/qjsc` を opkg で入れるパッケージ。従来の `quickjs` (2024-01-13) の後継。

- 上流: https://github.com/quickjs-ng/quickjs (MIT)
- 版: 0.18.0 / パッケージ 0.18.0-6
- リンク方式:
  - **libc は動的**: interpreter `/lib/ld-musl-armhf.so.1`、`NEEDED libc.so`
    (`musl-runtime` に依存)
  - **libatomic は共有** (`libatomic` パッケージの `/opt/lib/libatomic.so.1`)
  - ビルドは `-D_GNU_SOURCE -D_FILE_OFFSET_BITS=64` と ARM 最適化
    (`-mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard`)
- ビルド: WSL + `arm-linux-musleabihf-gcc` 11.2.1 + cmake
  ```
  cmake -B build-dyn -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=arm \
    -DCMAKE_C_COMPILER=<cross gcc> -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_C_FLAGS="-O2 -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -D_GNU_SOURCE -D_FILE_OFFSET_BITS=64" \
    -DCMAKE_C_STANDARD_LIBRARIES="-latomic" \
    -DQJS_BUILD_EXAMPLES=OFF
  ```
- 生成物: `qjs` / `qjsc` (約 1.1MB、strip 済み)

## 実機での注意

- **`std` / `os` / `bjson` は既定でグローバル**（`qjs.c` の `load_std` を 1 に変更済み）。
  `--std` を付けなくても `std.getenv()` などが使える
- CGI で使うときは `qjs app.js "$REQUEST_URI"` のように起動する
- `musl-runtime` と `libatomic` を消すと動かない (Depends で入る)

## ビルド

```sh
bash build.sh
```
