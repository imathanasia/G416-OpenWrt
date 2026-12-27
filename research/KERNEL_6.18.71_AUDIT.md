# Kernel 6.18.71 + package CVE audit (2026-12-23)

## Kernel tarball

- `dl/linux-6.18.71.tar.xz` sha256 `d11c81147c62c5e79497a5b21c53e157cc76ffca768b677f52d8433664896536`
  (155,635,300 B), verified against the signed `sha256sums.asc` fetched from
  `mirrors.edge.kernel.org`. The `cdn.kernel.org` copy served through the local
  proxy was STALE (stopped at 6.18.70) - do not trust it. The PGP signature was
  not verified (no kernel.org keyring here); the hash matched the signed text.
- `target/linux/generic/kernel-6.18` updated: `LINUX_VERSION-6.18 = .71`,
  `LINUX_KERNEL_HASH-6.18.71 = d11c8114...`.

## Patch-series audit (695 patches: 233 backport + 270 pending + 69 hack + 123 realtek)

Full log: `/tmp/opencode/kpatch-audit/apply.log` (scratch, not in the project).
Result: 673 applied clean; 22 failed.

- **8 obsolete** - the fix is already in 6.18.71; each verified by a clean
  reverse dry-run. Removed from the tree, kept in
  `/tmp/opencode/kpatch-audit/obsolete/`:
  439-macronix-fallback, 503-01-ksmbd-keepalive, 706-04-flowtable-vlan-id,
  734-mtk_wed-resv_buff, 793-01..04-mtk_wed.
- **1 audit artifact** - `realtek/834-gmac-reset-cycle.patch` targets
  `rtl960x_gmac.c`, which comes from `files-6.18/`; with that overlay it applies
  (dry-run rc=0). No change needed.
- **13 need a rebase** (semantic drift or partial upstream merge):
  backport 441, 500, 504, 786-01, 856-01, 856-02, 856-03, 880;
  pending 452, 710, 736-03, 739-03, 791.
  Heaviest: 500 (ksmbd accept-loop rework upstream) and the 856 xhci trio.

## Packages

| Package | Current | Audit result | Action |
|---|---|---|---|
| dropbear | 2026.94-r3 | 2026.95 exists; tarball in `dl/`, sha256 `931b8ed5e8f5493951af656bf0e52164e7cc49a073f8942fabb580472680ad36`; 2 of 8 patches fail (100-pubkey_path hunk 3, 160-lto-jobserver) | bump version/hash, reset release, rebase 2 patches |
| dnsmasq | 2.93-r12 | No newer release exists (2.93 is latest stable). CVE-2026-149676 affects 2.93; fix = upstream commit `295d5467055ecdbad118748fde788c13d2966887` ("Fix race in TCP-process to parent pipe"), not in any release | backport the commit as a patch, bump PKG_RELEASE |
| uhttpd | 2026.11.05~93b05e0b | The 25.12.7 pre-auth RCE fix (GHSA-788h-w5m4-j5xv) IS our commit `93b05e0` - we are at/after the fix | none |

## Next steps

1. Rebase the 13 kernel patches; full-series re-apply must show 0 rejects.
2. dropbear bump + 2 patch rebases; dnsmasq CVE backport.
3. Authoritative check: `make target/linux/prepare`; then a full build, RAM
   boot test, and only afterwards an install.

## Outcome (2026-12-23, same day)

- Kernel patch series: **15 patches retired** (8 reverse-verified obsolete + 3 confirmed fully
  upstream by rebase review + 4 more found fully upstream during rebase: 500, 856-01/02/03...
  see DECISIONS D618 for the exact split). **6 patches rebased** (786-01, 452, 710, 736-03,
  739-03, 791) and re-verified. Final full-series apply: **680/680, 0 rejects**;
  `make target/linux/prepare` rc=0 with 0 rejected files.
- mac80211 (backports 7.2) needed 3 compat fixes for 6.18.71 stable changes:
  retired `build/160-backports-sockaddr_unsized-is-in-6.18.57.patch` (6.18.71 reverted the
  sockaddr_unsized backport), added `build/161-wireless_nlevent_flush-netns-arg.patch`
  (wireless_nlevent_flush now takes a net) and
  `build/162-wiphy_namespace-ns_common-6.18.71.patch` (class namespace callback returns
  ns_common). mac80211 compiles clean afterwards.
- dropbear 2026.95-r1 (patches 100 and 160 rebased by hand; all 8 apply).
- dnsmasq 2.93-r13 (CVE-2026-149676 fix backported as patch 010 from upstream commit
  295d5467).
- Full `make -j8` succeeded. New images (2026-12-23 15:15):
  - `openwrt-realtek-rtl960x-dlink_g416_install-initramfs-kernel.bin`
    sha256 `315bf7c8abc015b764a77d072173ae369d96f147d1a87bfeee612392c1eeb8f4`
  - `openwrt-realtek-rtl960x-dlink_g416_install-squashfs-sysupgrade.bin`
    sha256 `9223c42420dd99757e1ebaf057a66c59678d64455964e0a9294510e9ba0baf08`
  - manifest confirms kernel 6.18.71, dropbear 2026.95-r1, dnsmasq 2.93-r13.
- NOT yet tested on the unit (RAM boot pending). Install still needs an explicit GO.
