# nasmiruagentD ― NASみるエージェントの無効化パッケージ

Elecom NSB-3NR にプリインストールされている **NASみる (nasmiru) エージェント**を
無効化するための、**同名・上位バージョンの置き換えパッケージ**です。

- パッケージ名: `nasmiruagentD`（元パッケージと同一）
- バージョン: `1.0-2`（元は `1.0-1`）
- 中身は**自前のスタブのみ**（元のプロプライエタリなコードは含みません）

`opkg install nasmiruagentD` とすると、元の `1.0-1` を置き換えます。
opkg は旧パッケージのファイル（`/usr/bin/nasmiruagentD.py` など）を削除し、
スタブの init スクリプトを配置します。

## 何をするか

| 処理 | 内容 |
|---|---|
| サービス停止 | `/etc/init.d/nasmiruagentD stop` |
| 自動起動の無効化 | `/etc/rc.d/S*nasmiruagentD` を削除 |
| rc.local の無効化 | 起動行をコメントアウト（冪等） |
| 送信先の黒穴化 | `/etc/hosts` に 3 ホストを `127.0.0.1` で追加（冪等） |

対象ホスト:

```
anuapi.nasmiru.jp
www.nasmiru.jp
nasmiru-iothub.azure-devices.net
```

## インストール

```sh
opkg install nasmiruagentD
# 既に同じ版が入っている場合
opkg install --force-reinstall nasmiruagentD
```

## 戻したい場合

元のパッケージ（`nasmiruagentD_1.0-1_g2.ipk`）は**配布していません**（プロプライエタリのため）。
手元で `salvage-ipk.sh` を使って復元した ipk を `opkg install --force-downgrade` で戻せます。

## 注意

- NAS の管理 UI にある「NASみる」関連の画面は、エージェントが無いため動作しません
- `/etc/nasmiru` の設定ファイルはこのパッケージでは削除しません（手動で退避してください）
