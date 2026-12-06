#!/bin/sh
# where - 標準 busybox の `which -a` を呼ぶだけの薄いラッパー
# (busybox/POSIX に where は無いため)
exec busybox which -a "$@"
