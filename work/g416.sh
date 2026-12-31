#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# D-Link G416 A1: update the existing Bank-0 volume layout without formatting UBI.
# Sourced by BusyBox ash; local variables and pipefail are ash extensions.
# shellcheck disable=SC3040,SC3043

g416_upgrade_error() {
	printf 'G416 sysupgrade: %s\n' "$*" >&2
	return 1
}

g416_uint() {
	case "$1" in
		''|*[!0-9]*) return 1 ;;
	esac
}

# Every G416 image carries exactly one top directory, sysupgrade-<board>/.
# The research profile and the install profile use different board names.
g416_image_dir() {
	LC_ALL=C tar -tf "$1" 2>/dev/null |
		sed -n 's#^\(sysupgrade-dlink_g416\(_install\)\{0,1\}\)/\{0,1\}$#\1#p' |
		awk '!seen[$0]++'
}

g416_tar_members() (
	set -o pipefail || return 1
	local dirs; dirs="$(g416_image_dir "$1")" || return 1
	[ -n "$dirs" ] && [ "$(printf '%s\n' "$dirs" | wc -l)" -eq 1 ] || return 1
	G416_DIR="$dirs"
	export G416_DIR
	LC_ALL=C tar -tvf "$1" | awk -v d="$G416_DIR" '
		$1 ~ /^d/ && ($NF == d || $NF == d "/") { dirs++; next }
		$1 ~ /^-/ && ($NF == d "/CONTROL" || $NF == d "/kernel" ||
		              $NF == d "/root") { count[$NF]++; next }
		{ bad = 1 }
		END {
			if (bad || dirs > 1 || count[d "/CONTROL"] != 1 ||
			    count[d "/kernel"] != 1 || count[d "/root"] != 1)
				exit 1
		}'
)

g416_tar_member() {
	tar -xOf "$1" "$(g416_image_dir "$1")/$2"
}

g416_member_size() (
	set -o pipefail || return 1
	g416_tar_member "$1" "$2" | wc -c | awk '{print $1}'
)

g416_member_magic() (
	set -o pipefail || return 1
	# Drain after the header so tar's real exit status is not masked by SIGPIPE.
	g416_tar_member "$1" "$2" | { dd bs=4 count=1 2>/dev/null && cat >/dev/null; } |
		hexdump -v -e '4/1 "%02x"'
)

g416_member_sha256() (
	set -o pipefail || return 1
	g416_tar_member "$1" "$2" | sha256sum | awk '{print $1}'
)

g416_file_sha256() (
	set -o pipefail || return 1
	sha256sum < "$1" | awk '{print $1}'
)

# This is the read-only validator used by sysupgrade -T and again in stage2.
# Positional format on stdout: kernel_bytes root_bytes. No flash operation here.
g416_image_sizes() {
	local image="$1" len control_len control klen rlen

	[ -f "$image" ] && [ -r "$image" ] || { g416_upgrade_error "image is not a readable file"; return 1; }
	len="$(wc -c < "$image" | awk '{print $1}')"
	g416_uint "$len" && [ "$len" -le 134217728 ] ||
		{ g416_upgrade_error "image exceeds NAND capacity"; return 1; }
	# This is an uncompressed sysupgrade tar produced by append-metadata. The
	# regular OpenWrt validator separately checks device metadata/signature policy.
	fwtool -i /dev/null "$image" ||
		{ g416_upgrade_error "missing or invalid OpenWrt image metadata"; return 1; }
	g416_tar_members "$image" ||
		{ g416_upgrade_error "unexpected archive layout; expected a D-Link G416 A1 sysupgrade image"; return 1; }
	control_len="$(g416_member_size "$image" CONTROL)" || return 1
	g416_uint "$control_len" && [ "$control_len" -le 256 ] ||
		{ g416_upgrade_error "unexpected CONTROL size"; return 1; }
	control="$(g416_tar_member "$image" CONTROL)" || return 1
	case "$control" in
		BOARD=dlink_g416|BOARD=dlink_g416_install) ;;
		*) g416_upgrade_error "incorrect CONTROL board"; return 1 ;;
	esac
	klen="$(g416_member_size "$image" kernel)" && rlen="$(g416_member_size "$image" root)" || return 1
	g416_uint "$klen" && g416_uint "$rlen" &&
		[ "$klen" -gt 64 ] && [ "$klen" -le 6291456 ] && [ "$rlen" -ge 96 ] &&
		[ "$(g416_member_magic "$image" kernel)" = 27051956 ] &&
		[ "$(g416_member_magic "$image" root)" = 68737173 ] ||
		{ g416_upgrade_error "invalid uImage or SquashFS payload"; return 1; }
	printf '%s %s\n' "$klen" "$rlen"
}

dlink_g416_check_image() {
	g416_image_sizes "$1" >/dev/null
}

g416_ubi_read() {
	cat "/sys/class/ubi/$1/$2"
}

g416_ubi_volume_exists() {
	[ -d "/sys/class/ubi/$1" ]
}

g416_devnode() {
	printf '/dev/%s\n' "$1"
}

g416_volume_mounted() {
	grep -qE "^(/dev/$1|${1%_*}:$2)[[:space:]]" /proc/mounts
}

# The Bank-1 OEM volumes were reclaimed explicitly (D614). sysupgrade stage2
# runs under procd with a clean environment, so G416_NO_OEM_FALLBACK cannot be
# passed through; accept the reclaimed state only when the volume table is
# exactly the known post-reclaim allowlist.
g416_oem_reclaimed() {
	local ubi="$1" name vol count=0

	[ -z "$(nand_find_volume "$ubi" ubi_k1)" ] &&
		[ -z "$(nand_find_volume "$ubi" ubi_r1)" ] || return 1
	for name in rootfs_data ubi_k0 ubi_r0 ubi_data ubi_Config ubi_mydlink ubi_app; do
		vol="$(nand_find_volume "$ubi" "$name")" || return 1
		[ -n "$vol" ] || return 1
		count=$((count + 1))
	done
	[ "$(g416_ubi_read "$ubi" volumes_count)" = "$count" ] || return 1
	return 0
}

g416_existing_bank() {
	local ubi="$1" slot name actual vol id bytes pair

	for pair in 0:rootfs_data 1:ubi_k0 2:ubi_r0; do
		slot="${pair%%:*}"
		name="${pair#*:}"
		vol="$(nand_find_volume "$ubi" "$name")"
		if g416_ubi_volume_exists "${ubi}_$slot"; then
			actual="$(g416_ubi_read "${ubi}_$slot" name)" || return 1
			[ "$actual" = "$name" ] && [ "$vol" = "${ubi}_$slot" ] || return 1
		else
			[ -z "$vol" ] || return 1
		fi
	done
	# Inspect the OEM slots, never write to them. This does not prove fallback.
	# After an explicit Bank-1 reclaim (D614) they no longer exist; that is only
	# accepted with G416_NO_OEM_FALLBACK=1 (manual runs) or the exact known
	# post-reclaim volume table (sysupgrade stage2, which loses the env).
	local oem_seen=0
	for name in ubi_k1 ubi_r1; do
		vol="$(nand_find_volume "$ubi" "$name")"
		if [ -z "$vol" ]; then
			if [ "${G416_NO_OEM_FALLBACK:-0}" = 1 ] || g416_oem_reclaimed "$ubi"; then
				continue
			fi
			return 1
		fi
		oem_seen=$((oem_seen + 1))
		id="${vol#"$ubi"_}"
		[ "$vol" != "$id" ] && g416_uint "$id" && [ "$id" -gt 2 ] ||
			return 1
		bytes="$(g416_ubi_read "$vol" data_bytes)" || return 1
		[ "$(g416_ubi_read "$vol" corrupted)" = 0 ] &&
			[ "$(g416_ubi_read "$vol" upd_marker)" = 0 ] &&
			g416_uint "$bytes" && [ "$bytes" -gt 0 ] || return 1
	done
	[ "$oem_seen" = 0 ] && [ "${G416_NO_OEM_FALLBACK:-0}" = 1 ] &&
		[ "$(fw_printenv -n sw_commit 2>/dev/null)" = 0 ] || true
}

# In-place mode needs no free-space check: ubiupdatevol reuses the volume's
# own erase blocks. Space matters only when reclaiming Bank-0 for the overlay.
g416_space_available() {
	local ubi="$1" klen="$2" rlen="$3" leb avail reclaim=0 name vol reserved

	leb="$(g416_ubi_read "$ubi" eraseblock_size)" &&
		avail="$(g416_ubi_read "$ubi" avail_eraseblocks)" || return 1
	g416_uint "$leb" && g416_uint "$avail" && [ "$leb" -gt 0 ] || return 1
	for name in ubi_k0 ubi_r0 rootfs_data; do
		vol="$(nand_find_volume "$ubi" "$name")"
		[ -n "$vol" ] || continue
		reserved="$(g416_ubi_read "$vol" reserved_ebs)" &&
			g416_uint "$reserved" || return 1
		reclaim=$((reclaim + reserved))
	done
	[ $((avail + reclaim)) -ge $(((klen + leb - 1) / leb + (rlen + leb - 1) / leb + 16)) ]
}

g416_write_member() (
	set -o pipefail || return 1
	g416_tar_member "$1" "$2" | ubiupdatevol "$(g416_devnode "$3")" -s "$4" -
)

g416_verify_member() (
	set -o pipefail || return 1
	local vol="$1" len="$2" expected="$3" bytes actual

	bytes="$(g416_ubi_read "$vol" data_bytes)" &&
		g416_uint "$bytes" && [ "$bytes" -ge "$len" ] &&
		[ "$(g416_ubi_read "$vol" type)" = dynamic ] &&
		[ "$(g416_ubi_read "$vol" corrupted)" = 0 ] &&
		[ "$(g416_ubi_read "$vol" upd_marker)" = 0 ] || return 1

	# A dynamic volume reports reserved capacity, not bytes written.
	# Match the SHA-256 of exactly the expected prefix, never the padded volume.
	actual="$(head -c "$len" "$(g416_devnode "$vol")" | sha256sum | awk '{print $1}')" ||
		return 1
	[ "$actual" = "$expected" ]
)

# Create and pre-format rootfs_data (ID 0) when it is absent or blank.
# * ubimkvol keeps every OEM volume intact (sandbox-proven, D568).
# * Our kernel has no JFFS2-over-UBI glue (CONFIG_MTD_UBI_GLUEBI unset), so an
#   EMPTY volume leaves mount_root on a tmpfs overlay and the trial boot can
#   never have a persistent overlay (D570). Format UBIFS up front instead.
# * The volume leaves G416_OVERLAY_MARGIN LEBs free for UBI wear leveling and
#   bad-block reserve instead of taking everything with -m (D587).
# * mkfs.ubifs gets the runtime geometry: min I/O, LEB size and max LEB count.
G416_OVERLAY_MARGIN=4
g416_make_rootfs_data() {
	local ubi="$1" vol minio leb maxleb avail size dir img bytes rc=0

	vol="${ubi}_0"

	if ! g416_ubi_volume_exists "$vol"; then
		avail="$(g416_ubi_read "$ubi" avail_eraseblocks)" &&
			leb="$(g416_ubi_read "$ubi" eraseblock_size)" || return 1
		g416_uint "$avail" && g416_uint "$leb" && [ "$leb" -gt 0 ] || return 1
		[ "$avail" -gt $((G416_OVERLAY_MARGIN + 8)) ] || return 1
		size=$(( (avail - G416_OVERLAY_MARGIN) * leb ))
		ubimkvol "$(g416_devnode "$ubi")" -n 0 -N rootfs_data -t dynamic \
			-s "$size" || return 1
	fi
	[ "$(g416_ubi_read "$vol" name)" = rootfs_data ] &&
		[ "$(g416_ubi_read "$vol" type)" = dynamic ] || return 1
	bytes="$(g416_ubi_read "$vol" data_bytes)" && g416_uint "$bytes" || return 1
	# Anything already written is a previous overlay: never clobber it.
	[ "$bytes" = 0 ] || return 0
	minio="$(g416_ubi_read "$ubi" min_io_size)" &&
		leb="$(g416_ubi_read "$vol" usable_eb_size)" &&
		maxleb="$(g416_ubi_read "$vol" reserved_ebs)" || return 1
	g416_uint "$minio" && g416_uint "$leb" && g416_uint "$maxleb" || return 1
	[ "$minio" -gt 0 ] && [ "$leb" -gt "$minio" ] && [ "$maxleb" -gt 8 ] || return 1
	dir="$(mktemp -d /tmp/g416-rootfs.XXXXXXXX)" || return 1
	img="$(mktemp /tmp/g416-rootfs_data.XXXXXXXX)" || { rm -rf "$dir"; return 1; }
	if mkfs.ubifs -r "$dir" -m "$minio" -e "$leb" -c "$maxleb" -o "$img" &&
		ubiupdatevol "$(g416_devnode "$vol")" "$img" &&
		[ "$(g416_ubi_read "$vol" data_bytes)" != 0 ] &&
		[ "$(g416_ubi_read "$vol" corrupted)" = 0 ] &&
		[ "$(g416_ubi_read "$vol" upd_marker)" = 0 ]; then
		rc=0
	else
		rc=1
	fi
	rm -rf "$dir" "$img"
	return "$rc"
}

g416_backup_path() {
	printf '/tmp/sysupgrade.tgz\n'
}

# Fixed hardware identity of the target: 128 MiB SPI-NAND inside the ubi MTD,
# 128 KiB PEB, 2 KiB pages, one UBI device with the eight OEM volumes.
# These guards catch a different board/NAND before any volume is opened.
g416_layout() {
	local mtd="$1" ubi="$2" size erasesize vc

	size="$(cat "/sys/class/mtd/mtd$mtd/size" 2>/dev/null)" &&
		erasesize="$(cat "/sys/class/mtd/mtd$mtd/erasesize" 2>/dev/null)" ||
		return 1
	# The live ubi MTD is 0x7B20000; the pve nandsim sandbox attaches the whole
	# 128 MiB chip, so only require a whole number of 128 KiB blocks.
	g416_uint "$size" && g416_uint "$erasesize" &&
		[ "$erasesize" = 131072 ] && [ $((size % erasesize)) -eq 0 ] ||
		return 1
	# Seven OEM volumes; eight once the OpenWrt rootfs_data (ID 0) exists.
	vc="$(g416_ubi_read "$ubi" volumes_count)" || return 1
	[ "$(g416_ubi_read "$ubi" eraseblock_size)" = 126976 ] &&
		[ "$(g416_ubi_read "$ubi" min_io_size)" = 2048 ] &&
		{ [ "$vc" = 7 ] || [ "$vc" = 8 ]; } || return 1
}

# G416-specific: refuse to touch flash unless we are on the install profile -
# the initramfs with UBI attached read-write. The TFTP diagnostic image attaches
# UBI read-only (ubi0/ro_mode=1) and must never be able to run this. (A tmpfs-root
# refusal was tried and reverted: the install profile itself is a RAM boot, D612.)
g416_persistent_context() {
	[ -z "${INITRAMFS:-}" ] || return 1
	grep -q 'root=/dev/ubiblock0_2' /proc/cmdline || return 1
	[ "$(g416_ubi_read ubi0 ro_mode 2>/dev/null)" = 0 ] || return 1
	return 0
}

g416_in_failsafe() {
	[ "${FAILSAFE:-}" = true ] || [ -e /tmp/.failsafe ]
}

# Version guard (Gate B "no version downgrade"): compare the image metadata
# version with the running device's DISTRIB_REVISION. Skip when either side is
# unknown; refuse an older image unless FORCE=1 (sysupgrade -F).
g416_image_version() {
	local meta
	meta="$(mktemp /tmp/g416-meta.XXXXXX)" || return 1
	if fwtool -i "$meta" "$1" 2>/dev/null && [ -s "$meta" ]; then
		grep -o '"version"[[:space:]]*:[[:space:]]*"[^"]*"' "$meta" | head -n1 |
			sed 's/.*:[[:space:]]*"\([^"]*\)".*/\1/'
	else
		rm -f "$meta"
		return 1
	fi
	rm -f "$meta"
}

g416_device_version() {
	[ -r /etc/openwrt_release ] || return 1
	grep '^DISTRIB_REVISION=' /etc/openwrt_release | head -n1 |
		cut -d= -f2- | tr -d "'\""
}

g416_check_version() {
	local image="$1" new old
	new="$(g416_image_version "$image")" || return 0
	old="$(g416_device_version)" || return 0
	[ -n "$new" ] && [ -n "$old" ] || return 0
	[ "$new" = "$old" ] && return 0
	if [ "$(printf '%s\n%s\n' "$old" "$new" | sort -V | head -n1)" = "$new" ]; then
		[ "${FORCE:-0}" = 1 ] && return 0
		g416_upgrade_error "image version $new is older than device version $old (use sysupgrade -F to override)"
		return 1
	fi
	return 0
}

g416_restore_backup() {
	local vol="$1" backup="$2" expected="$3" dir status=0

	dir="$(mktemp -d /tmp/g416-restore.XXXXXXXX)" || return 1
	if ! mount -t ubifs "$(g416_devnode "$vol")" "$dir"; then
		rmdir "$dir"
		return 1
	fi
	# Keep the source archive in RAM; never move it off /tmp on a failed copy.
	cp "$backup" "$dir/sysupgrade.tgz" && sync &&
		[ "$(g416_file_sha256 "$dir/sysupgrade.tgz")" = "$expected" ] || status=1
	umount "$dir" || return 1
	rmdir "$dir" || return 1
	return "$status"
}

dlink_g416_do_upgrade() {
	local image="$1" sizes klen rlen ksha rsha backup backup_sha expected_backup
	local mtd ubi name vol commit tryactive single_bank

	sizes="$(g416_image_sizes "$image")" || return 1
	klen="${sizes% *}"
	rlen="${sizes#* }"
	ksha="$(g416_member_sha256 "$image" kernel)" &&
		rsha="$(g416_member_sha256 "$image" root)" ||
		{ g416_upgrade_error "cannot hash input payloads"; return 1; }

	g416_check_version "$image" || return 1

	# procd passes the requested backup as UPGRADE_BACKUP. Failsafe upgrade
	# bypasses this procd RPC; refuse that entry point until it is qualified.
	g416_persistent_context ||
		{ g416_upgrade_error "not a persistent read-write boot"; return 1; }
	! g416_in_failsafe ||
		{ g416_upgrade_error "upgrading from failsafe is not supported"; return 1; }
	expected_backup="$(g416_backup_path)"
	backup="${UPGRADE_BACKUP:-}"
	if [ -n "$backup" ]; then
		[ "$backup" = "$expected_backup" ] && [ -s "$backup" ] &&
			gzip -t "$backup" && tar -tzf "$backup" >/dev/null &&
			backup_sha="$(g416_file_sha256 "$backup")" ||
			{ g416_upgrade_error "requested configuration backup is missing or invalid"; return 1; }
	elif [ -e "$expected_backup" ]; then
		g416_upgrade_error "found a backup without a matching preservation request"
		return 1
	fi

	mtd="$(find_mtd_index ubi)"
	g416_uint "$mtd" || { g416_upgrade_error "missing ubi MTD"; return 1; }
	ubi="$(nand_find_ubi ubi)"
	if [ -z "$ubi" ]; then
		ubiattach -m "$mtd" || { g416_upgrade_error "cannot attach UBI"; return 1; }
		ubi="$(nand_find_ubi ubi)"
	fi
	[ "$ubi" = ubi0 ] && [ "$(g416_ubi_read "$ubi" mtd_num)" = "$mtd" ] &&
		g416_layout "$mtd" "$ubi" && g416_existing_bank "$ubi" ||
		{ g416_upgrade_error "unexpected UBI layout or OEM bank state"; return 1; }
	# Our rootfs is ubi_r0 (Bank 0). U-Boot boots Bank 1 from 31:11, so a
	# cmdline naming that bank means we are running from the bank we protect.
	if grep -qE 'root=(31:11|/dev/ubiblock0_4)([[:space:]]|$)' /proc/cmdline; then
		g416_upgrade_error "running from Bank 1; this installer targets Bank 0"
		return 1
	fi
	# Reclaiming Bank-0 space (delete/recreate volumes) is opt-in; the default
	# in-place install keeps every OEM volume ID (proven offline, D368).
	if [ "${G416_RECLAIM:-0}" = 1 ] && ! g416_space_available "$ubi" "$klen" "$rlen"; then
		g416_upgrade_error "not enough free space to reclaim Bank 0"
		return 1
	fi
	commit="$(fw_printenv -n sw_commit)" && tryactive="$(fw_printenv -n sw_tryactive)" ||
		{ g416_upgrade_error "cannot read the boot selector"; return 1; }
	case "$commit:$tryactive" in
		[01]:[012]) ;;
		*) g416_upgrade_error "unexpected boot selector state"; return 1 ;;
	esac
	# Single-bank state: the Bank-1 OEM volumes were reclaimed (D614) and we
	# are running the committed Bank-0 OpenWrt (cmdline ubiblock0_2). There is
	# no fallback bank, so the trial-boot dance is meaningless: rewrite Bank 0
	# in place and keep the selector committed to it.
	single_bank=0
	if [ "$commit" = 0 ] && [ "$tryactive" = 2 ] &&
		g416_oem_reclaimed "$ubi" &&
		grep -qE 'root=/dev/ubiblock0_2([[:space:]]|$)' /proc/cmdline; then
		single_bank=1
	fi
	# Safety gates learned from upstream realtek platform.sh (D341):
	#  * Bank 0 is our install target. If it is already the committed bank,
	#    it holds the active OEM firmware - refuse unless explicitly forced.
	#  * A pending trial (sw_tryactive 0/1) means the boot selector is mid
	#    flight; refuse rather than fight it.
	if [ "$commit" = 0 ] && [ "$tryactive" != 2 ] && g416_oem_reclaimed "$ubi"; then
		g416_upgrade_error "single-bank device has a pending/inconsistent selector (sw_tryactive=$tryactive); refusing"
		return 1
	fi
	if [ "$single_bank" = 1 ]; then
		:
	elif [ "${FORCE:-0}" != 1 ]; then
		if [ "$commit" = 0 ]; then
			g416_upgrade_error "Bank 0 is committed (active OEM firmware); refusing. Use sysupgrade -F only if you accept losing it."
			return 1
		fi
		if [ "$tryactive" != 2 ]; then
			g416_upgrade_error "a trial boot is pending (sw_tryactive=$tryactive); refusing"
			return 1
		fi
	elif [ "$commit" = 0 ]; then
		g416_upgrade_error "FORCE with Bank 0 committed: refusing (no automatic fallback; would risk a boot loop). Re-point sw_commit to the running bank first."
		return 1
	fi

	for name in ubi_k0 ubi_r0 rootfs_data; do
		vol="$(nand_find_volume "$ubi" "$name")"
		[ -n "$vol" ] || continue
		nand_remove_ubiblock "$vol" ||
			{ g416_upgrade_error "cannot detach $name"; return 1; }
		if g416_volume_mounted "$vol" "$name"; then
			umount "$(g416_devnode "$vol")" 2>/dev/null || umount "$ubi:$name" ||
				{ g416_upgrade_error "cannot unmount $name"; return 1; }
		fi
	done

	if [ "${G416_RECLAIM:-0}" = 1 ]; then
		# Never reclaim from the installed system: those volumes are its
		# running root and overlay. Only the RAM install profile may do this
		# (there / is tmpfs; on the installed system it is squashfs).
		if grep -qE ' / squashfs ' /proc/mounts; then
			g416_upgrade_error "refusing to reclaim Bank-0 volumes from the installed system"
			return 1
		fi
		# Irreversible boundary: after erase the old Bank 0 cannot be restored.
		for name in ubi_k0 ubi_r0 rootfs_data; do
			vol="$(nand_find_volume "$ubi" "$name")"
			[ -n "$vol" ] || continue
			ubirmvol "$(g416_devnode "$ubi")" -N "$name" ||
				{ g416_upgrade_error "cannot remove $name"; return 1; }
		done
		ubimkvol "$(g416_devnode "$ubi")" -n 1 -N ubi_k0 -t dynamic -s "$klen" &&
			ubimkvol "$(g416_devnode "$ubi")" -n 2 -N ubi_r0 -t dynamic -s "$rlen" &&
			[ "$(g416_ubi_read ubi0_1 name)" = ubi_k0 ] &&
			[ "$(g416_ubi_read ubi0_2 name)" = ubi_r0 ] ||
			{ g416_upgrade_error "cannot create or identify Bank-0 volumes"; return 1; }
	else
		# In place: keep OEM volumes; openwrt expects rootfs_data (ID 0) for the
		# overlay. It is created and pre-formatted after the payload writes.
		[ "$(g416_ubi_read ubi0_1 name)" = ubi_k0 ] &&
			[ "$(g416_ubi_read ubi0_2 name)" = ubi_r0 ] ||
			{ g416_upgrade_error "unexpected Bank-0 volume names"; return 1; }
	fi

	g416_write_member "$image" kernel ubi0_1 "$klen" &&
		g416_verify_member ubi0_1 "$klen" "$ksha" ||
		{ g416_upgrade_error "kernel write or readback failed"; return 1; }
	g416_write_member "$image" root ubi0_2 "$rlen" &&
		g416_verify_member ubi0_2 "$rlen" "$rsha" ||
		{ g416_upgrade_error "rootfs write or readback failed"; return 1; }
	# Persistent overlay for the trial boot (OEM volumes preserved, D568/D570).
	g416_make_rootfs_data "$ubi" ||
		{ g416_upgrade_error "cannot create or format rootfs_data"; return 1; }
	if [ -n "$backup" ]; then
		if [ -e /dev/ubi0_0 ]; then
			g416_restore_backup ubi0_0 "$backup" "$backup_sha" ||
				{ g416_upgrade_error "configuration restore failed"; return 1; }
		else
			# No rootfs_data volume: there is nowhere persistent to
			# restore into. Do not abort the install (D567).
			printf '%s\n' 'G416 sysupgrade: rootfs_data (ubi0_0) absent; skipping config restore.' >&2
		fi
	fi
	if [ "$single_bank" = 1 ]; then
		sync && fw_setenv sw_active 0 && fw_setenv sw_tryactive 2 && fw_setenv sw_commit 0 &&
			[ "$(fw_printenv -n sw_active)" = 0 ] &&
			[ "$(fw_printenv -n sw_tryactive)" = 2 ] &&
			[ "$(fw_printenv -n sw_commit)" = 0 ] ||
			{ g416_upgrade_error "selector write or readback failed"; return 1; }
	else
		sync && fw_setenv sw_tryactive 0 &&
			[ "$(fw_printenv -n sw_tryactive)" = 0 ] &&
			[ "$(fw_printenv -n sw_commit)" = "$commit" ] ||
			{ g416_upgrade_error "selector write or readback failed"; return 1; }
	fi
	printf '%s\n' "G416 sysupgrade: Bank-0 payloads and selector verified (reclaim=${G416_RECLAIM:-0})."
}
