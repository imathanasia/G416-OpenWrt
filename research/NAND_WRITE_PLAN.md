# NAND write plan - first install on the G416 (Gate A)

This is the one file that names every write of the first install, in order.
Source of truth: `work/g416-upgrade/g416.sh` (= the copy in the build tree) and
the install-profile image below. Updated 2026-12-22 (D570/D572/D587).

## Inputs

| Item | Value |
|------|-------|
| Image | `openwrt-realtek-rtl960x-dlink_g416_install-squashfs-sysupgrade.bin` |
| Image sha256 / size | `ed3154237128a3e84e2a1f338061c7a295784b5b8628db07baa54b4f50dc1103` / 14,387,455 B |
| Kernel member | 5,070,918 B, sha256 `84c011ce64dd3001008090054f3f2796d96201386b3abcfbc1dba4e9a6b6fb0d` |
| Rootfs member | 9,306,116 B, sha256 `20d2aad68b39666e6742613ee537cdd362f8f366a486b0ef01841576cadd6e26` |
| CONTROL | `BOARD=dlink_g416_install` |
| UBI geometry | LEB 126976, min I/O 2048, 984 LEBs, 32 available before install |

The script also refuses unless: persistent boot (`root=/dev/ubiblock0_2`), UBI
attached read-write, `sw_tryactive=2`, `sw_commit != sw_active`, the image's HB
metadata names this board and hardware version, and the install kind is
allowed by the running mode.

## Writes, in order (default in-place path, G416_RECLAIM=0)

| # | Target | Location | Size | Source | sha256 | Verify |
|---|--------|----------|------|--------|--------|--------|
| 1 | UBI volume `ubi0_1` (ubi_k0) | UBI PEBs of volume 1 | 5,070,918 B (40 LEB) | image member `kernel` | 84c011ce… | read back the exact prefix, sha256 match; type dynamic, corrupted=0, upd_marker=0 |
| 2 | UBI volume `ubi0_2` (ubi_r0) | UBI PEBs of volume 2 | 9,306,116 B (74 LEB) | image member `root` | 20d2aad6… | same readback check |
| 3 | UBI volume `ubi0_0` (rootfs_data) | new volume, 28 LEB (4 LEBs left free for UBI, D587) | 28 LEB UBIFS (3555328 B) | `mkfs.ubifs` of an empty dir with runtime geometry | generated at install time | name/type check, data_bytes != 0, corrupted=0, upd_marker=0 |
| 4 | Inside `ubi0_0` | UBIFS | backup tgz | `/tmp/sysupgrade.tgz` from the running system | backup sha256 | gzip -t, tar -tzf, sha256, sync, umount |
| 5 | U-Boot env | one copy: mtd1 @0x100000 or mtd2 @0x120000 (128 KiB each) | few bytes | `fw_setenv sw_tryactive 0` | CRC32 over the env data | `fw_printenv -n sw_tryactive` = 0; `sw_commit` readback unchanged |

After the trial boot, the commit script (`work/g416-commit/g416_sw_commit`)
writes `sw_commit` and `sw_active` with `fw_setenv` (same two env copies,
alternating, serial byte +1). Undo for both: `fw_setenv` the old values
(sw_active=1, sw_commit=1, sw_tryactive=2 as recorded in D507) or restore the
env bytes from the raw dump.

## Explicitly NOT written

- mtd0 (`u-boot`, 0x0-0x100000) - never.
- Bank-1 volumes: IDs 3 `ubi_k1`, 4 `ubi_r1`, 5 `ubi_Config`, 6 `ubi_mydlink`,
  7 `ubi_app` - never.
- No `saveenv` in U-Boot, no `spi_nand write/erase`, no `fwupg -G`, no
  `dd of=/dev/mtd*`.

The single bad PEB (761) is unknown to UBI; UBI keeps its one bad-block map and
never writes there.

## Reclaim path (opt-in, G416_RECLAIM=1) - extra writes first

`ubirmvol` removes `ubi_k0`, `ubi_r0`, `rootfs_data` (erase of old Bank-0 data,
irreversible), then `ubimkvol` recreates 1/2 at payload size and rootfs_data
with all remaining PEBs; then rows 1-5 above apply. Not part of the first
install.

## Undo / restore

- Env: `fw_setenv sw_tryactive 2` (or the full env restore from the dump).
- NAND: U-Boot serial fallback to Bank 1 is automatic (`sw_tryactive=0` is
  reset to 2 by `boot_by_tryactive` on the next boot); the OEM Bank 1 is
  untouched. Hardware recovery (Q51) is the backstop for a U-Boot failure.

## 2026-12-24 user-policy addendum

The user declined hardware procurement/desoldering/bench rehearsal. Normal OS
creation uses the UBI-volume-only path above and the serial/Bank-1 rollback;
Q51 hardware recovery is not required for that path. It remains the backstop for
full-chip restore/U-Boot modification, which is not attempted. The dump remains
PARTIAL.
