#!/usr/bin/env bash
set -euo pipefail

echo "========================================"
echo "   SD LOADING SCRIPT for ZCU102"
echo "========================================"
echo
echo "REMEMBER: Always check for the right device with lsblk!"
echo

if [ $# -ne 2 ]; then
    echo "Usage: $0 <device> <products_dir>"
    echo "Example: $0 /dev/sdb build/<petalinux_project_name>/images/linux"
    exit 1
fi

DEV="$1"
PRODUCTS="$(realpath "$2")"

echo "[INFO] Device      : $DEV"
echo "[INFO] Products dir: $PRODUCTS"
echo

echo "*** Unmounting existing partitions..."
sudo umount "${DEV}"* 2>/dev/null || true
echo "Done"
echo

echo "*** Creating partition table..."
sudo fdisk --wipe-partitions always "$DEV" <<EOF
o
n
p
1

+512M
t
c
n
p
2


w
EOF
echo "Partition table written."
echo 


echo "*** Reloading partition table..."
sudo partprobe "$DEV"
sleep 2
echo "Done"
echo

echo "*** Formatting partitions..."
sudo mkfs.vfat -F 32 -n BOOT "${DEV}1"
sudo mkfs.ext4 -F -L rootfs "${DEV}2"
echo "Done"
echo


echo "*** Mounting partitions..."
sudo mkdir -p /mnt/boot /mnt/rootfs

sudo mount "${DEV}1" /mnt/boot
sudo mount "${DEV}2" /mnt/rootfs
echo "Done"
echo

echo "*** Copying boot files..."
sudo cp "${PRODUCTS}/BOOT.BIN" /mnt/boot/
sudo cp "${PRODUCTS}/boot.scr" /mnt/boot/
sudo cp "${PRODUCTS}/image.ub" /mnt/boot/

echo "*** Extracting root filesystem..."
sudo tar xf "${PRODUCTS}/rootfs.tar.gz" -C /mnt/rootfs
echo "Done"
echo

echo "*** Syncing and unmounting..."
sync

sudo umount /mnt/boot
sudo umount /mnt/rootfs

echo
echo "========================================"
echo " SD card successfully programmed!"
echo "========================================"

