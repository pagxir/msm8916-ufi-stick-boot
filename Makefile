.DEFAULT_GOAL := sp970v13
SHELL := /bin/bash

OPENWRT_RELEASE ?= v25.12.6-r10
OPENWRT_BASE_URL ?= https://github.com/akbar-npj/msm8916-openwrt/releases/download/$(OPENWRT_RELEASE)
IMAGE_PREFIX ?= msm8916-openwrt-msm89xx-msm8916-
BOOT_HEADER ?= head.img
SUDO ?= sudo

.PHONY: all sp970v13 ufi103sv2

all: sp970v13 ufi103sv2

# Add another device by adding a DEVICE entry:
# DEVICE(target, image suffix, package/work directory, patched DTB suffix,
#        base DTB name, device DTS file)
define DEVICE
.PHONY: $(1)
$(1): boot.img-$(2)

boot.img-$(2): $(BOOT_HEADER) $(3)/zkernel-dtb-$(4) $(3)/ramdisk
	. ./build_boot_image.sh; build_boot_image $$^ > $$@

$(3)/zkernel-dtb-$(4): $(3)/zkernel $(3)/dtb-$(4).dtb
	cat $$^ > $$@

$(3)/zkernel: $(3)/kernel
	. ./build_boot_image.sh; extract_zkernel_dtb $$<; (dd bs=$$$$offset count=1 of=$$@ && dd of=$(3)/dtb-$(5).dtb) < $$<

$(3)/dtb-$(5).dts: $(3)/zkernel
	dtc -I dtb -O dts -o $$@ $(3)/dtb-$(5).dtb

patch-$(4).diff: device-base/dtb-$(5).dts $(6)
	diff -u --label=dtb-$(4).dts $$< --label=dtb-$(4).dts $(6) > $$@ || test $$$$? -eq 1

$(3)/dtb-$(4).dts: $(3)/dtb-$(5).dts patch-$(4).diff
	if test -s patch-$(4).diff; then patch --silent --output=$$@ $$< patch-$(4).diff; else cp $$< $$@; fi

$(3)/dtb-$(4).dtb: $(3)/dtb-$(4).dts
	dtc -I dts -O dtb -o $$@ $$<

$(3)/kernel: $(3)/.unpacked
	unpack_bootimg --boot_img $(3)/sysupgrade-$(3)/kernel --out $(3)

$(3)/ramdisk: $(3)/.unpacked
	(cd $(3)/squashfs-root/; find * | $(SUDO) cpio -o -H newc) | gzip > $$@

$(3)/.unpacked: $(IMAGE_PREFIX)$(3)-squashfs-sysupgrade.bin
	mkdir -p $(3)
	tar -xf $$< -C $(3)
	cd $(3) && $(SUDO) unsquashfs sysupgrade-$(3)/root
	touch $$@

$(IMAGE_PREFIX)$(3)-squashfs-sysupgrade.bin:
	wget -O $$@ $(OPENWRT_BASE_URL)/$$@
endef

$(eval $(call DEVICE,sp970v13,sp970v13-uz801v3,yiming-uz801v3,uz801v3-sp970,uz801v3,device-sp970v13/dtb-uz801v3.dts))
$(eval $(call DEVICE,ufi103sv2,ufi103sv2-uf02,generic-uf02,uf02-ufi103sv2,uf02,device-ufi103sv2/dtb-uf02.dts))

boot.img-5.15-handsome-ufi103sv2: head.img generic-5.15/zkernel-dtb-ufi103sv2 generic-5.15/ramdisk.cpio.gz
	. ./build_boot_image.sh; build_boot_image $^ > $@

generic-5.15/zkernel-dtb-ufi103sv2: generic-5.15/zkernel generic-5.15/dtb-ufi103s.dtb
	cat $^ > $@

generic-5.15/zkernel: files/linux-5.15-handsomekernel.tar.gz 
	mkdir -p generic-5.15
	tar xzf $< vmlinuz-5.15.0-handsomekernel
	gzip < vmlinuz-5.15.0-handsomekernel > $@

generic-5.15/ramdisk.cpio.gz: files/openwrt-25.12.6.tar.gz
	(mkdir -p generic-5.15/ramdisk && cd generic-5.15/ramdisk && sudo tar xzf - ) < files/openwrt-25.12.6.tar.gz
	(cd generic-5.15/ramdisk && sudo tar xzf - lib/modules/5.15.0-handsomekernel/) < files/linux-5.15-handsomekernel.tar.gz 
	(cd generic-5.15/ramdisk && cat etc/modules-boot.d/* etc/modules.d/*)|sed 's/ .*//'| \
(cd generic-5.15/ramdisk/lib/modules/5.15.0-handsomekernel/; while read f; do sudo find * -name $${f}.ko -exec ln -s {} . \; ; done;)
	(cd rootfs-update/; tar cf - *)|(cd  generic-7.0/ramdisk/; sudo tar xf - )
	(cd generic-5.15/ramdisk && sudo find *|sudo cpio -o -Hnewc) | gzip > $@

boot.img-7.0-latest-ufi103sv2: head.img generic-7.0/zkernel-dtb-ufi103sv2 generic-7.0/ramdisk.cpio.gz
	. ./build_boot_image.sh; build_boot_image $^ > $@

generic-7.0/zkernel-dtb-ufi103sv2: generic-7.0/zkernel generic-7.0/dtb-ufi103s.dtb
	cat $^ > $@

generic-7.0/zkernel: files/linux-7.0.0-latest.tar.gz
	mkdir -p generic-7.0
	tar xzf $< vmlinuz-7.0.0-latest
	gzip < vmlinuz-7.0.0-latest > $@

generic-7.0/ramdisk.cpio.gz: files/openwrt-25.12.6.tar.gz
	(mkdir -p generic-7.0/ramdisk && cd generic-7.0/ramdisk && sudo tar xzf - ) < files/openwrt-25.12.6.tar.gz
	(cd generic-7.0/ramdisk && sudo tar xzf - lib/modules/7.0.0-latest/) < files/linux-7.0.0-latest.tar.gz
	(cd generic-7.0/ramdisk && cat etc/modules-boot.d/* etc/modules.d/*)|sed 's/ .*//'| \
(cd generic-7.0/ramdisk/lib/modules/7.0.0-latest/; while read f; do sudo find * -name $${f}.ko -exec ln -s {} . \; ; done;)
	(cd rootfs-update/; tar cf - *)|(cd  generic-7.0/ramdisk/; sudo tar xf - )
	(cd generic-7.0/ramdisk && sudo find *|sudo cpio -o -Hnewc) | gzip > $@

boot.img-7.0-latest-sp970v13: head.img generic-7.0/zkernel-dtb-sp970v13 generic-7.0/ramdisk.cpio.gz
	. ./build_boot_image.sh; build_boot_image $^ > $@

generic-7.0/zkernel-dtb-sp970v13: generic-7.0/zkernel generic-7.0/dtb-sp970v13.dtb
	cat $^ > $@

boot.img-5.15-handsome-sp970v13: head.img generic-5.15/zkernel-dtb-sp970v13 generic-5.15/ramdisk.cpio.gz
	. ./build_boot_image.sh; build_boot_image $^ > $@

generic-5.15/zkernel-dtb-sp970v13: generic-5.15/zkernel generic-5.15/dtb-sp970v13.dtb
	cat $^ > $@

generic-5.15/dtb-sp970v13.dtb: dtb-5.15/msm8916-handsome-openstick-sp970v13.dts
	mkdir -p generic-5.15
	dtc -I dts -O dtb -o $@ $<

generic-5.15/dtb-ufi103s.dtb: dtb-5.15/msm8916-handsome-openstick-ufi103s.dts
	mkdir -p generic-5.15
	dtc -I dts -O dtb -o $@ $<

generic-7.0/dtb-ufi103s.dtb: files/linux-7.0.0-latest.tar.gz files/diff-ufi001c-ufi103s.patch
	mkdir -p generic-7.0
	cp dtb-7.0/msm8916-thwc-ufi001c.dts msm8916-thwc-ufi001c.dts
	patch -p2 < files/diff-ufi001c-ufi103s.patch
	dtc -I dts -O dtb -o $@ dtb-7.0/msm8916-thwc-ufi001c.dts

generic-7.0/dtb-sp970v13.dtb: files/linux-7.0.0-latest.tar.gz files/diff-ufi001c-sp970v13.patch
	mkdir -p generic-7.0
	cp dtb-7.0/msm8916-thwc-ufi001c.dts msm8916-thwc-ufi001c.dts
	patch -p2 < files/diff-ufi001c-sp970v13.patch
	dtc -I dts -O dtb -o $@ msm8916-thwc-ufi001c.dts

.PHONY: boot.img-5.15-handsome-ufi103sv2 boot.img-5.15-handsome-sp970v13 boot.img-ufi103sv2-uf02 boot.img-sp970v13-uz801v3

sp970v13:  boot.img-5.15-handsome-sp970v13 boot.img-sp970v13-uz801v3 boot.img-7.0-latest-sp970v13
ufi103sv2: boot.img-5.15-handsome-ufi103sv2 boot.img-ufi103sv2-uf02 boot.img-7.0-latest-ufi103sv2

latest: boot.img-7.0-latest-ufi103sv2 boot.img-7.0-latest-sp970v13
openwrt: boot.img-sp970v13-uz801v3 boot.img-ufi103sv2-uf02
