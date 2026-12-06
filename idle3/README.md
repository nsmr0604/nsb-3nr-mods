# idle3-tools (idle3ctl) — musl 静的ビルド

WD の IntelliPark（idle3 タイマー）を読み書きする `idle3ctl` を、NSB-3NR 向けに
musl で静的ビルドして ipk 化します。

- 上流: <https://idle3-tools.sourceforge.net/> v0.9.1 (GPLv3)
- パッケージ: `idle3-tools` → `/usr/sbin/idle3ctl`

## ビルド

```sh
bash build-idle3.sh
```

`LDFLAGS=-static -s` でリンクするだけです（ソース改変なし）。

## 使い方（**読み取りのみ推奨**）

```sh
idle3ctl -V             # バージョン
idle3ctl -g /dev/sda    # 現在の idle3 タイマー値を取得（読み取り専用）
```

**書き込み系は非推奨**: `-d`（無効化）/ `-s<value>`（設定）はドライブの EEPROM 設定を
書き換え、**反映にはパワーサイクルが必要**です。実験的ソフトウェアであり、
ベンダ独自 ATA コマンドを使うため、対象外のファームでは失敗します。

## NSB-3NR + WD40EFZZ での実測 (2026-12-07)

```
$ idle3ctl -g /dev/sda
sg16(VSC_SENDKEY) failed: I/O error      # このファームは idle3 VSC に応答しない
```

- 新 4TB (WD40EFZZ, Red Plus / CMR) は **idle3 タイマーを露出していない**
- SMART #193 Load_Cycle_Count も 26 時間で 13（≒0.5 回/h）で、**退避していない**
- 旧 1TB (WD10EFRX, USB 接続) は `HDIO_DRIVE_CMD(identify) failed`（USB 経由は上流も「不確実」と明記）

→ この環境では **無効化する必要がない**ため、`-d` は実行していません。
