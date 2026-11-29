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

./support/scripts/genimage.sh -c vendor/board/newayer/imx6ull/genimage_emmc.cfg

mkdir -p $BINARIES_DIR/emmc
cp $BINARIES_DIR/my-imx6ull-iop-emmc.dtb $BINARIES_DIR/emmc/my-imx6ull-iop-emmc.dtb
cp $BINARIES_DIR/rootfs.ext4 $BINARIES_DIR/emmc/rootfs.img
cp $BINARIES_DIR/emmc-full.img $BINARIES_DIR/emmc/emmc-full.img
cp $BINARIES_DIR/u-boot.imx $BINARIES_DIR/emmc/u-boot.imx
cp $BINARIES_DIR/zImage $BINARIES_DIR/emmc/zImage
