#!/bin/sh
#
# mfgtool 下载固件（emmc 版）post-image
#
# 把 buildroot 产物按 mfgtools 需要的命名同步到 firmware 目录：
#   u-boot.imx            -> u-boot-mfg-emmc.imx   （两个变体改名区分，避免互相覆盖）
#   zImage                -> zImage-mfg
#   rootfs.cpio.uboot     -> rootfs-mfg.cpio.uboot
#   my-imx6ull-mfg-*.dtb  -> 同名
# 同时在 $BINARIES_DIR/mfg 下保留一份，方便单独取用。
#

VARIANT=emmc
FW_DIR="vendor/tools/mfgtools/Profiles/Linux/OS Firmware/firmware"
OUT_DIR="$BINARIES_DIR/mfg"

mkdir -p "$OUT_DIR" "$FW_DIR"

copy_both() {
	# $1 源文件  $2 目标文件名
	if [ -f "$1" ]; then
		cp "$1" "$OUT_DIR/$2"
		cp "$1" "$FW_DIR/$2"
		echo "  $2"
	else
		echo "  WARNING: 缺少 $1"
	fi
}

echo "mfg($VARIANT): 同步固件 -> $FW_DIR"
copy_both "$BINARIES_DIR/u-boot.imx"              "u-boot-mfg-$VARIANT.imx"
copy_both "$BINARIES_DIR/zImage"                  "zImage-mfg"
copy_both "$BINARIES_DIR/rootfs.cpio.uboot"       "rootfs-mfg.cpio.uboot"
copy_both "$BINARIES_DIR/my-imx6ull-mfg-emmc.dtb" "my-imx6ull-mfg-emmc.dtb"
copy_both "$BINARIES_DIR/my-imx6ull-mfg-nand.dtb" "my-imx6ull-mfg-nand.dtb"
echo "mfg($VARIANT): 完成"
