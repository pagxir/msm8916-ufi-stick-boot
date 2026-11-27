#!/bin/sh

PATH=/sbin:/bin:/usr/sbin:/usr/bin
export PATH

fail() {
	echo "rdinit: $*" >&2
	echo "rdinit: starting emergency shell" >&2
	while :; do /bin/sh; done
}

[ "$$" -eq 1 ] || {
	echo "rdinit: must run as PID 1" >&2
	exit 1
}

mkdir -p /dev /sys /mnt/mmc-root /mnt/new-root || fail "cannot create mountpoints"
mount -t tmpfs -o mode=0755 tmpfs /dev || fail "cannot mount /dev"
mknod -m 600 /dev/console c 5 1 || fail "cannot create /dev/console"
mknod -m 666 /dev/null c 1 3 || fail "cannot create /dev/null"
mount -t sysfs sysfs /sys || fail "cannot mount sysfs"

mkdir -p /sys/kernel/config || fail "cannot create configfs mountpoint"
mount -t configfs configfs /sys/kernel/config || fail "cannot mount configfs"

gadget=/sys/kernel/config/usb_gadget/early-console
mkdir "$gadget" || fail "cannot create USB gadget"
echo 0x1d6b > "$gadget/idVendor" || fail "cannot set USB vendor ID"
echo 0x0104 > "$gadget/idProduct" || fail "cannot set USB product ID"
mkdir -p "$gadget/strings/0x409" "$gadget/configs/c.1/strings/0x409" ||
	fail "cannot create USB descriptors"
echo "early-console" > "$gadget/strings/0x409/serialnumber" || fail "cannot set USB serial number"
echo "OpenWrt" > "$gadget/strings/0x409/manufacturer" || fail "cannot set USB manufacturer"
echo "Early boot console" > "$gadget/strings/0x409/product" || fail "cannot set USB product"
echo "Serial console" > "$gadget/configs/c.1/strings/0x409/configuration" ||
	fail "cannot set USB configuration"
mkdir "$gadget/functions/acm.GS0" || fail "cannot create ACM function"
ln -s "$gadget/functions/acm.GS0" "$gadget/configs/c.1/acm.GS0" ||
	fail "cannot link ACM function"
mkdir "$gadget/functions/ncm.usb0" || fail "cannot create NCM function"
ln -s "$gadget/functions/ncm.usb0" "$gadget/configs/c.1/ncm.usb0" ||
       fail "cannot link NCM function"

udc=
count=0
while [ -z "$udc" ]; do
	for candidate in /sys/class/udc/*; do
		[ -e "$candidate" ] || continue
		udc=${candidate##*/}
		break
	done
	[ -n "$udc" ] && break
	[ "$count" -lt 30 ] || fail "USB device controller did not appear"
	sleep 1
	count=$((count + 1))
done
echo "$udc" > "$gadget/UDC" || fail "cannot bind USB gadget to $udc"

count=0
while [ ! -r /sys/class/tty/ttyGS0/dev ]; do
	[ "$count" -lt 30 ] || fail "ttyGS0 did not appear"
	sleep 1
	count=$((count + 1))
done
IFS=: read -r major minor < /sys/class/tty/ttyGS0/dev
[ -n "$major" ] && [ -n "$minor" ] || fail "cannot determine ttyGS0 device number"
mknod -m 600 /dev/ttyGS0 c "$major" "$minor" || fail "cannot create /dev/ttyGS0"

exec 3<>/dev/ttyGS0 || fail "cannot open /dev/ttyGS0"
exec <&3 >&3 2>&3
echo "rdinit: USB serial console ready. Press Enter to continue boot."
# read -r input || fail "cannot read USB serial console"
echo "rdinit: looking for /dev/mmcblk0p14"

count=0
while [ ! -r /sys/class/block/mmcblk0p14/dev ]; do
	[ "$count" -lt 30 ] || fail "/dev/mmcblk0p14 did not appear"
	sleep 1
	count=$((count + 1))
done

IFS=: read -r major minor < /sys/class/block/mmcblk0p14/dev
[ -n "$major" ] && [ -n "$minor" ] || fail "cannot determine root partition device number"
mknod -m 600 /dev/mmcblk0p14 b "$major" "$minor" || fail "cannot create root partition device"

echo "rdinit: mounting /dev/mmcblk0p14"
mount -t ext4 /dev/mmcblk0p14 /mnt/mmc-root || fail "cannot mount root partition"
[ -d /mnt/mmc-root/squashfs-root ] || fail "squashfs-root is missing"
[ -x /mnt/mmc-root/squashfs-root/sbin/init ] || fail "root filesystem has no executable /sbin/init"
[ -d /mnt/mmc-root/squashfs-root/dev ] || fail "root filesystem has no /dev directory"
[ -d /mnt/mmc-root/squashfs-root/sys ] || fail "root filesystem has no /sys directory"

# BusyBox switch_root requires /init as an initramfs safety check.
if [ ! -e /init ] && [ ! -L /init ]; then
	: > /init || fail "cannot create /init"
fi
[ -f /init ] || fail "/init is not a regular file"

echo "rdinit: switching root to squashfs-root"
mount -o bind /mnt/mmc-root/squashfs-root /mnt/new-root || fail "cannot bind-mount root filesystem"
mount -o move /dev /mnt/new-root/dev || fail "cannot move /dev to new root"
mount -o move /sys /mnt/new-root/sys || fail "cannot move /sys to new root"
exec /sbin/switch_root -c /dev/ttyGS0 /mnt/new-root /sbin/init
fail "switch_root failed"
