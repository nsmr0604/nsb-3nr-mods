# tailscale ― 公式 static バイナリ（/opt 配置）

Tailscale 1.106.4 の **公式 static ビルド（arm）** を `/opt` に置き、状態も `/opt` に持つ
パッケージです。Go の完全静的バイナリなので **libc（uClibc / musl）に依存しません**。

- ビルトインには一切触れません（`/opt/bin` と `/etc/init.d/tailscale` のみ）
- カーネルの TUN を使用（本機は `CONFIG_TUN=y`、`/dev/net/tun` あり）

## パッケージ内容

| パス | 内容 |
|---|---|
| `/opt/bin/tailscaled` | デーモン（26.7MB） |
| `/opt/bin/tailscale` | CLI（22.5MB） |
| `/etc/init.d/tailscale` | 起動スクリプト（OpenWrt rc.common） |
| `/opt/var/lib/tailscale` | 状態（`tailscaled.state`） |
| `/opt/var/log/tailscaled.log` | ログ |

## セットアップ

```sh
opkg install tailscale

/etc/init.d/tailscale start
/opt/bin/tailscale --socket=/opt/var/run/tailscale.sock up --accept-dns=false
```

- **`--accept-dns=false` を付ける**。本機の `/etc/resolv.conf` は `/tmp/resolv.conf` への
  symlink で、Tailscale の DNS 管理と衝突しやすい
- 起動時のソケットは `/opt/var/run/tailscale.sock`
- 再起動後に自動起動するなら `/etc/rc.d/S95tailscale` を有効化する

## 実測（2026-12-07 / NSB-3NR）

| 項目 | 結果 |
|---|---|
| `tailscaled --version` | `1.106.4`（go1.27.4） |
| 起動 | `tailscale0` を作成（MTU 1280、POINTOPOINT） |
| iptables | `linuxfw: default choosing iptables` / `v6nat = false` |
| 停止 | プロセス・インターフェース・`ts-*` チェーンが残らない |
| 容量 | インストール 48.5MB（ipk 19MB）、overlay 残り 70.8MB |

## 既知の制約（カーネル 3.4 由来）

| 症状 | 意味 |
|---|---|
| `does kernel have IP_MULTIPLE_TABLES?` | ポリシールーティング無し。**サブネットルーター / エグジットノードは不可** |
| `v6nat = false` | IPv6 の NAT が無い。IPv6 の出口には使えない |
| `SO_REUSEPORT: protocol not available` | 3.9 以降の機能。UDP の共有バインドができない（NAT 越えの効率が落ちる可能性） |

ノード間の通常接続（tailnet 内の SSH / Web）は利用できる見込み。サブネット広告や
エグジットノードを使いたい場合は、ルータ側（OpenWrt）の Tailscale に任せる。

## ビルド（パッケージ化）

```sh
# 公式 tarball を取得（SHA-256 は SOURCES.md）
curl -LO https://pkgs.tailscale.com/stable/tailscale_1.106.4_arm.tgz
bash pack.sh /path/to/tailscale_1.106.4_arm.tgz
```

`pack.sh` は `strip --strip-all` して 70MB → 49MB に縮めてから ipk 化します。
