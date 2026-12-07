#!/bin/sh

rm -fr $BINARIES_DIR/rootfs.ubifs

./support/scripts/genimage.sh -c vendor/board/newayer/imx6ull/genimage_nand.cfg

mkdir -p $BINARIES_DIR/nand
cp $BINARIES_DIR/my-imx6ull-tl-iop-nand.dtb $BINARIES_DIR/nand/my-imx6ull-iop-nand.dtb
cp $BINARIES_DIR/rootfs.ubi $BINARIES_DIR/nand/rootfs.img
cp $BINARIES_DIR/nand-full.img $BINARIES_DIR/nand/nand-full.img
cp $BINARIES_DIR/u-boot.imx $BINARIES_DIR/nand/u-boot.imx
cp $BINARIES_DIR/zImage $BINARIES_DIR/nand/zImage
