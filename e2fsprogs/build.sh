#!/bin/bash
# e2fsprogs 1.47.4 を musl ARM 静的でビルド (e2fsck / mke2fs ほか)
set -euo pipefail
VER=${VER:-1.47.4}
WORK=${WORK:-/root/nb/b1}
SRC=${SRC:-$WORK/e2fsprogs-$VER.tar.xz}
STAGE=${STAGE:-$WORK/e2fsprogs-root}
CROSS=arm-linux-musleabihf-
export PATH=/root/opt/cross/arm-linux-musleabihf-cross/bin:$PATH

mkdir -p "$WORK"
[ -f "$SRC" ] || curl -fsSL -o "$SRC" "https://www.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v$VER/e2fsprogs-$VER.tar.xz"

# pkg-config が無い環境向けのスタブ (libblkid/libuuid は無効化している)
mkdir -p "$WORK/bin"
cat > "$WORK/bin/pkg-config" <<'EOF'
#!/bin/sh
case "$1" in
  --version) echo 0.29.2; exit 0 ;;
  --atleast-pkgconfig-version) exit 0 ;;
esac
exit 1
EOF
chmod 0755 "$WORK/bin/pkg-config"
export PATH="$WORK/bin:$PATH"

rm -rf "$WORK/e2fsprogs-$VER" "$STAGE"
tar xJf "$SRC" -C "$WORK"
cd "$WORK/e2fsprogs-$VER"

CFLAGS_ARM="-O2 -pipe -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -fno-common"

./configure \
  --build=x86_64-linux-gnu --host=arm-linux-musleabihf \
  --prefix=/opt --sbindir=/opt/sbin --bindir=/opt/bin --sysconfdir=/etc \
  --disable-elf-shlibs \
  --disable-uuidd --disable-nls --disable-fuse2fs --without-libmagic \
  --disable-rpath \
  CC=${CROSS}gcc CFLAGS="$CFLAGS_ARM" LDFLAGS="-static" \
  ac_cv_func_lseek64=yes \
  >/root/nb/b1/e2fs-conf.log 2>&1 || { tail -20 /root/nb/b1/e2fs-conf.log; exit 1; }

make -j1 >/root/nb/b1/e2fs-make.log 2>&1 || { tail -30 /root/nb/b1/e2fs-make.log; exit 1; }

rm -rf "$STAGE"
make install DESTDIR="$STAGE" >/root/nb/b1/e2fs-install.log 2>&1 || { tail -20 /root/nb/b1/e2fs-install.log; exit 1; }
# ライブラリ・ヘッダ・man は不要
rm -rf "$STAGE/opt/lib" "$STAGE/opt/include" "$STAGE/opt/share"
# 使うものだけ残す (sbin の全ツール + bin の chattr/lsattr/filefrag)
${CROSS}strip --strip-all "$STAGE/opt/sbin/"* "$STAGE/opt/bin/"* 2>/dev/null || true

echo "=== result ==="
file "$STAGE/opt/sbin/e2fsck"
ls -lh "$STAGE/opt/sbin/" | head
qemu-arm-static "$STAGE/opt/sbin/e2fsck" -V 2>&1 | head -2 || true
echo BUILD_OK
