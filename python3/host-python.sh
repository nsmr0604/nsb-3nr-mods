#!/bin/bash
# OpenWrt の python3 レシピ (3.14.10) に合わせて、まずホスト用 3.14 を作る
set -euo pipefail
V=3.14.10
SRC=/root/opt/py-host-src/Python-$V
HOST=/root/opt/host-py$V
if [ ! -d "$SRC" ]; then
  mkdir -p /root/opt/py-host-src
  curl -sSL -o /root/opt/py-host-src/Python-$V.tgz "https://www.python.org/ftp/python/$V/Python-$V.tgz"
  mkdir -p "$SRC"
  tar xzf /root/opt/py-host-src/Python-$V.tgz -C "$SRC" --strip-components=1
fi
cd "$SRC"
if [ ! -x "$HOST/bin/python3.14" ]; then
  ./configure --prefix="$HOST" --with-ensurepip=no >/tmp/hostpy-conf.log 2>&1
  make -j2 >/tmp/hostpy-make.log 2>&1
  make install >/tmp/hostpy-install.log 2>&1
fi
"$HOST/bin/python3.14" -V
