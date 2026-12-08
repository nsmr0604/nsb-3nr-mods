# musl 静的スタック (OpenSSH 10 / busybox / bash / curl)

uClibc のファームウェアには手を入れず、**musl でビルドした新しいツールを併設**する一式です。

## パッケージ

| パッケージ | 内容 | 依存 |
|---|---|---|
| `musl-runtime` | `/lib/ld-musl-armhf.so.1`, `/lib/libc.so`（uClibc の `libc.so.0` とは別 soname） | ― |
| `musl-tools` | `/opt/bin/{busybox,bash,curl,where}` + `/etc/profile.d/musl-tools.sh` | musl-runtime, musl-openssl |
| `openssh-modern` | `/opt/openssh/{sbin/sshd, libexec/sshd-*, libexec/sftp-server, bin/ssh-keygen}` | ― |

## インストール

```sh
opkg install musl-runtime
opkg install musl-tools
opkg install openssh-modern     # sshd を 2222 で起動（ビルトインは 22 のまま）
```

- `openssh-modern` の postinst は **冪等**です
  - `/etc/ssh/sshd_config` を退避し、`RSAAuthentication` を削除（OpenSSH 10 では廃止＝起動失敗要因）
  - ホスト鍵（ed25519 / rsa）が無ければ生成
  - `/etc/init.d/sshd` を **legacy:22 / modern:2222 の併存版**に差し替え
  - 両方の `sshd -t` が通ったときだけ再起動
- ロールバック: `opkg remove openssh-modern musl-tools musl-runtime` → `/etc/init.d/sshd.pre-modern` を戻す

## ビルド

```sh
bash build-openssh.sh    # OpenSSH 10.2p1 (musl + OpenSSL 3.5.10 静的)
bash build-opt.sh        # busybox 1.36.1 / bash 5.2 / curl 8.11.1
bash build-ipks.sh       # musl-tools / openssh-modern を ipk 化
```

前提: `arm-linux-musleabihf-cross` (gcc 11.2.1) と、静的ビルド済みの
`OpenSSL 3.5.10` / `zlib 1.3.1`（`inst310` と `zlib-prefix`）。

### OpenWrt レシピから取り込んだ設定

- **OpenSSH**: `--disable-etc-default-login` / `--disable-lastlog` /
  `--disable-utmp` `--disable-utmpx` / `--disable-wtmp` `--disable-wtmpx` /
  `--without-bsd-auth` / `--without-ssl-engine` / `--without-security-key-builtin` /
  `--with-stackprotect` / `--with-cflags-after=-fzero-call-used-regs=skip` /
  `PATH_PASSWD_PROG=/usr/bin/passwd`
- **bash**: cross キャッシュ `bash_cv_getcwd_malloc=yes`（overlayfs の getcwd 不具合対策）、
  `bash_cv_dev_fd=whacky`、`bash_cv_job_control_missing=present`、
  `bash_cv_sys_named_pipes=present`、`--enable-job-control`、`--enable-direxpand-default`
- **busybox**: `CONFIG_EXTRA_CFLAGS` に `-mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard`
- **curl**: `--with-ca-bundle=/etc/ssl/certs/ca-certificates.crt`、`--enable-ipv6`、
  `--enable-threaded-resolver`、`--with-zlib`、`--disable-ares`、`--disable-docs`。
  libssl に動的リンクする（`musl-openssl` 依存）


### 落とし穴

| 症状 | 原因 | 対処 |
|---|---|---|
| busybox に `where` が無い | busybox/POSIX に `where` は存在しない | `/opt/bin/where` は `exec busybox which -a "$@"` のラッパー（`where-wrapper.sh`） |
| bash が `multiple definition of strtoimax` | bash 同梱実装と musl libc の重複 | `ar d lib/sh/libsh.a strtoimax.o` |
| curl が `not found` | libtool が `-static` を実行ファイルに適用しない | musl ローダを `/lib` に併設（`musl-runtime`） |
| sshd が起動しない | `RSAAuthentication` 等の廃止ディレクティブ | 設定から削除（postinst が実施） |
| 既存クライアントで `Permission denied` | ホスト鍵変更で known_hosts 不一致 | `ssh-keygen -R <host>` |

## 併存構成（22 / 2222）

| ポート | sshd | 設定 |
|---|---|---|
| 22 | `/usr/sbin/sshd`（ビルトイン） | `/etc/ssh/sshd_config.legacy` |
| 2222 | `/opt/openssh/sbin/sshd`（10.2p1） | `/etc/ssh/sshd_config` |

`dual-sshd.sh` がこの状態を冪等に作成します。
