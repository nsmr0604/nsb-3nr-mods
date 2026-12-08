# python3 (musl / OpenWrt レシピ)

NAS (ARMv7, musl) 向けの CPython 3.14.10 と、その依存共有ライブラリを作るための
スクリプト群。glibc は使わない。

## 前提

- WSL (Ubuntu) に `cmake` / `make` / `gcc` / `patchelf` / `dpkg-deb`
- musl クロス: `/root/opt/cross/arm-linux-musleabihf-cross`
- OpenSSL 3.5.10 と zlib 1.3.1 の musl ビルド済みツリー
  (`/root/nb/openssl-3.5.10`, `/root/nb/zlib-1.3.1`)

## 手順

```sh
# 1) 依存ライブラリ (libffi / sqlite / xz / bzip2)
bash deps.sh

# 2) ホスト用 Python 3.14 (--with-build-python に必要)
bash host-python.sh

# 3) クロスビルド (OpenWrt の 7 パッチを適用)
bash build.sh

# 4) ipk 化 (python3 + 依存 .so のパッケージ)
bash package.sh
bash pack-libs.sh
```

## パッケージ

| パッケージ | 内容 |
|---|---|
| `python3` | `/opt/bin/python3`、`/opt/lib/libpython3.14.so*`、`/opt/lib/python3.14/**` |
| `musl-libsqlite3` | SQLite 3.50.4 の共有ライブラリ |
| `libffi` / `liblzma` / `libbz2` | ctypes / lzma / bz2 用 |

- sqlite は **`musl-libsqlite3`** という名前にする。ベンダの `libsqlite3` が
  3130000-1 で存在し、版比較で 3.50.4 より新しいと判定されて上書きできないため
- `python3` は `Depends: musl-runtime, libffi, musl-libsqlite3, liblzma, libbz2`

## 注意

- `CC` と PATH を明示しないとホスト gcc でビルドされ、x86 バイナリが入る
- `_sqlite3` は `libsqlite3.so` (SONAME 無し) を要求するため、`/opt/lib` に
  非バージョン名の symlink を置く
- glibc は使わない (この機体では hard-float glibc が SIGILL、soft-float は EOL)
