#!/bin/bash

extract_zkernel_dtb() {
	zkernel_dtb=$1;

	offset=0;
	length=$(wc -c < $zkernel_dtb);

	stepsize=$(($length / 4));

	# unexpected end of file
	# decompression OK, trailing garbage ignored
	while test "$stepsize" -gt 1; do
		tailing=$(head -c $(($offset + $stepsize)) $zkernel_dtb |zcat 3>&1 1> /dev/null 2>&3 3>&-)

		if grep -q "decompression OK, trailing garbage ignored" <<< $tailing; then
			stepsize=$(($stepsize / 2))
			continue;
		fi

		if grep -q "unexpected end of file" <<< $tailing; then
			offset=$(($offset + $stepsize));
			continue;
		fi;

		offset=$(($offset + $stepsize));
		break;
	done

	if grep -q "decompression OK, trailing garbage ignored" <<< $tailing; then
		padding=$(head -c $(($offset - 1)) $zkernel_dtb |zcat 3>&1 1> /dev/null 2>&3 3>&-);

		if grep -q "unexpected end of file" <<< $padding; then
			offset=$(($offset + $stepsize));
		else
			offset=$(($offset - 1));
		fi;
	fi;

    echo offset=$offset stepsize=$stepsize length=$length padding=$padding
    export offset=$offset stepsize=$stepsize length=$length 
}

dd_size() {
  dd bs=$1 count=1 status=none
}

dd_zero() {
  dd bs=$1 count=1 status=none if=/dev/zero
}

dd_to_null() {
  dd bs=$1 count=1 status=none of=/dev/null
}

hex_size() {
	T=$1; A=$(($T % 256))
	T=$(($T / 256)); B=$(($T % 256))
	T=$(($T / 256)); C=$(($T % 256))
	T=$(($T / 256)); D=$(($T % 256))
	printf "0000: %02x %02x %02x %02x" $A $B $C $D|xxd -r
}

align_page() {
	TAILING=$(($1 % 2048))
	dd_zero $((2048 - $TAILING))
}

build_boot_image() {
	ZIMAGE_DTB=$2;
	RAMDISK=$3;
	HEAD=$1

	ZIMAGE_DTB_SIZE=$(wc -c < $2);
	RAMDISK_SIZE=$(wc -c < $3);

    echo build heade $HEAD $ZIMAGE_DTB $RAMDISK $ZIMAGE_DTB_SIZE $RAMDISK_SIZE >&2
	dd_size 2048 < $HEAD|(dd_size 8;  dd_to_null 4; hex_size $ZIMAGE_DTB_SIZE; dd_size 4; dd_to_null 4; hex_size $RAMDISK_SIZE; cat)
    echo starting image dtb >&2
	cat $ZIMAGE_DTB
    echo align image dtb >&2
	align_page $ZIMAGE_DTB_SIZE
    echo start ramdisk >&2
	cat $RAMDISK
    echo align ramdisk >&2
	align_page $RAMDISK_SIZE
}

