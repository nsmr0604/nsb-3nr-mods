# quickjs-ng (musl static)

`quickjs-ng` を **musl ARM 静的**でビルドし、`/opt/bin/qjs` と `/opt/bin/qjsc` を
opkg で入れるためのパッケージ。従来の `quickjs` (2024-01-13) の後継。

- 上流: https://github.com/quickjs-ng/quickjs (MIT)
- 版: 0.18.0
- ビルド: WSL + `arm-linux-musleabihf-gcc` 11.2.1 + cmake
  - `-DCMAKE_EXE_LINKER_FLAGS="-static"` / `-DCMAKE_C_STANDARD_LIBRARIES="-latomic"`
  - ARMv7 では 64bit アトミックに `libatomic` が必要
- 生成物: `qjs` / `qjsc` (約 1.2MB、static-pie、strip 済み)

## 実機での注意

- **`std` / `os` / `bjson` は既定でグローバルではない**。`--std` を付けると
  従来と同じように `std.getenv()` などが使える
- CGI で使うときは `qjs --std app.js "$REQUEST_URI"` のように起動する
- 旧 quickjs のスクリプトを移すときは `--std` の追加だけでほぼ動く

## ビルド

```sh
bash build.sh
```
