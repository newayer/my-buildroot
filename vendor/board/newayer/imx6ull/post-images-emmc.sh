#!/bin/sh

rm -fr $BINARIES_DIR/rootfs.ext4 && mv $BINARIES_DIR/rootfs.ext2 $BINARIES_DIR/rootfs.ext4

dst=$BINARIES_DIR/rootfs.ext4
echo "resize2fs -M $dst"
resize2fs -M $dst
echo "e2fsck -fy  $dst"
e2fsck -fy  $dst
echo "tune2fs -m 5  $dst"
tune2fs -m 5  $dst
echo "resize2fs -M $dst"
resize2fs -M $dst

# 缩到最小后会变成 100% 满，首次启动做 resize2fs 扩容时连元数据都无处可写，
# 极端情况下会把文件系统写坏。这里再拉回"最小 + 16MB 余量"，保证：
#   1) 首次启动的 resize2fs 有充足空闲块
#   2) 即使扩容过程被打断也不会损坏已有数据
blk_size=$(dumpe2fs -h "$dst" 2>/dev/null | awk -F: '/^Block size:/{gsub(/ /,"",$2); print $2}')
blk_cnt=$(dumpe2fs -h "$dst" 2>/dev/null | awk -F: '/^Block count:/{gsub(/ /,"",$2); print $2}')
if [ -n "$blk_size" ] && [ -n "$blk_cnt" ] && [ "$blk_size" -gt 0 ]; then
	target=$(( blk_cnt + 16 * 1024 * 1024 / blk_size ))
	echo "resize2fs $dst $target  (min + 16MB)"
	resize2fs "$dst" "$target"
fi

echo "e2fsck -fy  $dst (final)"
e2fsck -fy $dst

./support/scripts/genimage.sh -c vendor/board/newayer/imx6ull/genimage_emmc.cfg

mkdir -p $BINARIES_DIR/emmc
cp $BINARIES_DIR/my-imx6ull-tl-iop-emmc.dtb $BINARIES_DIR/emmc/my-imx6ull-iop-emmc.dtb
cp $BINARIES_DIR/rootfs.ext4 $BINARIES_DIR/emmc/rootfs.img
cp $BINARIES_DIR/emmc-full.img $BINARIES_DIR/emmc/emmc-full.img
cp $BINARIES_DIR/u-boot.imx $BINARIES_DIR/emmc/u-boot.imx
cp $BINARIES_DIR/zImage $BINARIES_DIR/emmc/zImage
