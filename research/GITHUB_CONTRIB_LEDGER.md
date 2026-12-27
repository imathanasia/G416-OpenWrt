# GitHub contribution ledger (living document)

Purpose: one reviewable tree of the people, repositories and PRs around our
RTL9607C work - what was checked, what it gave us, what was contributed, what
we are still asking for. Started 2026-12-21 (D571). Update in place; the
append-only history stays in DECISIONS.md.

Rules: a sibling source is a HINT, never proof (PROCESS.md). Never upload or
print MACs, serials, keys or passwords from any dump. Only public artifacts
(register data, source code, version strings) are quoted.

Our GitHub identity: `imathanasia`.

---

## 1. Tracked upstream threads (state 2026-12-21)

| Thread | Title | State | Our posts | Latest activity |
|--------|-------|-------|-----------|-----------------|
| openwrt#26969 | [RFT] realtek: dsa: basic RTL9607C switch support | open | 6 (last 12-19) | 12-20 |
| openwrt#27681 | realtek: rtl9607c: add XHCI support (ProMix0) | open | **1 (new 12-21)** | 12-21 |
| openwrt#25705 | realtek: USB2 support for RTL9607C via SWAP_IO_SPACE | open | 3 (last 12-15) | 12-16 |
| openwrt#26761 | realtek: net: phy: RTL9607C internal PHYs | open | 0 | 12-14 |
| openwrt#27651 | realtek: rtl9607c: Banana Pi BPI-RT2 (ProMix0) | open | 0 | 12-21 |
| jameywine/openwrt#2 | realtek: add rtl9607 usb support | open | 3 (last 12-19) | 12-19 |
| svanheule/realtek-registers#4 | RTL9607C (apollo / RTL8198D) register data availability? | open | 3 (last 12-19) | 12-19 |
| Anime4000/RTL960x discussion 474 | RTL960x hacking | - | - | 12-20 |

No reply addressed to us is pending: only #25705 contains a mention of our
handle, and that is our own post.

## 2. Merged upstream realtek PRs by contributor (relevant to us)

From `gh pr list --repo openwrt/openwrt --state merged --search <soc>`.

- **jameywine** (the RTL9607C core contributor): #23023 rtl-otto model info,
  #24588 family check cleanups, #24983 PCIe controller, #25463 SerDes MDIO,
  #24840 internal MDIO, #25136 SOC tables, #22080 clock controller, #22663 i2c,
  #22081 thermal, #26137 router type + revA/revB split, #26159 DSA stats,
  #26496 rtl8_4 tag protocol, #26592 max MTU, #26594 bridge port flags,
  #26779 DSA-style user MDIO, #27522 MDIO PHY paging to c45, #25042 eth fixups,
  #25949 cleanups, #26115 BT-G711AX.
- **zectaiga**: #24554 rtl960x DSA driver, #24737 GMAC driver, #26258 gpio0
  interrupts, #26133 Buffalo WSR-1500AX2S support, #26526 reset GMAC in probe.
- **ProMix0**: #23961 RTL9607C pinmux driver, #26355 Eltex RG-5520G support.
- **joshuacov1**: #27612 moved rtl9607c_sw_commit to subtarget base-files
  (merged 12-17) - upstream commits on `sw_active != sw_commit` with no health
  check (D541).
- **acentauri92**: #26703 Alphion ASEE-1447 (rev A sibling, D561).
- **plappermaul / bloqaudio / jonasjelonek / Yamar50 / vankxr / glavvra4**:
  switch-core and DSA refactors (RTL83xx/93xx) - not our 9607x code, but shared
  DSA headers can matter.

## 3. Contributor repositories mined this round

| Person | Repo | What it is | Result for us |
|--------|------|-----------|---------------|
| jameywine | **bismarck-preloader** | Preloader + U-Boot 2011.12 source (34 MB packed) | **HIGH VALUE** - see §4. Cloned to `work/archaeology/bismarck-preloader` |
| jameywine | realtek-user-sources | Vendor userland from RTL960x routers | No fwupg/csman source. Has `mtd-utils-1.5.2_luna` (no BBI code in it) |
| jameywine | realtek-doc | Switch/SoC datasheets + app notes | Already mirrored locally in `work/realtek-doc`; remote unchanged since 2026-04-03 |
| jameywine | realtek-registers | Register browser (site) | CSVs already used for the LED decode (D437) |
| ProMix0 | **rtl8198d-4.4-sdk** | TP-Link R1004v1 GPL for RTL8198D | Sparse-cloned. `luna_mtd_nand.c` and `bsp_rtl9607c/` are **byte-identical** to our G416 GPL; `uboot_2018` is tools only. Verified negative |
| ProMix0 | **rtl9607c-router-dumps** | Stock dumps of RTL9607C routers (Eltex RG-5520G, Electra F30AX/G22) | mtd0 (preloader/U-Boot) + env dumps pulled to `work/siblings/`; see §4 |
| ProMix0 | realtek-reference | Mixed Realtek resources (546 MB) | Not cloned this round (disk); branch kept for a later pass |
| Anime4000 | odi-oss | Open firmware for ODI GPON SFP | No 9607/luna/spi_nand/xhci paths - not our silicon. Verified negative |
| svanheule | realtek-registers | Switch register DB | Tracked thread #4 (no reply yet) |
| zectaiga | RTLPlayground | RTL8372/8373 switch playground | Not our SoC |

## 4. What the U-Boot/preloader source settled (evidence)

All from `work/archaeology/bismarck-preloader` (U-Boot 2011.12 source).

- **Boot selection is exactly what we reverse-engineered** (D375/D525):
  `boot_by_tryactive` sets `sw_tryactive 2` and `sw_active` BEFORE booting and
  arms the watchdog, `boot_by_commit` follows `sw_commit`. Source:
  `uboot/board/Realtek/apro/menuconfig.in` and the RTL8198D demo
  `uboot/vendors/98D_spi_nand_demo/autoconf.h`.
- **`sw_crc0/sw_crc1 = f9a1783b` is an SDK DEFAULT**, not a computed checksum:
  the demo's default env sets exactly those values. This closes the open
  question from D500/D550 - our unit simply has the default placeholders.
- **Env redundancy model confirmed** (`uboot/common/env_spi_nand.c`): env_t is
  `{u32 crc; u8 flags; data}` in two copies; the older copy is selected by CRC,
  then by the flags byte as a serial counter; saveenv erases the *other* copy
  and writes with `flags+1`. That is the offset-4 COUNT byte from D507/D561, and
  it means a torn write leaves one valid copy (brick-safety §3 risk 1).
- **SPI-NAND bad-block scan** (`uboot/drivers/mtd/nand/luna_nand.c`,
  `create_bbt`): reads the BBI byte at the runtime `bbi_raw_offset`; if set,
  does a full ECC read; then checks the byte at `bbi_swap_offset`: `0xFF` good,
  `0x00` with the reserved signature good, else bad. It also prints
  `bbi_raw_offset`/`bbi_swap_offset` at init. This is direct source for the
  hardware BBI relocation inferred in D539 - the raw and swapped views are
  both real, and the offsets are runtime values from the preloader.
- **MX35LF1GE4AB is a known part** in the preloader flash table
  (`src/soc/spi_nand_gen3/spi_nand_mxic.c`): 1024 blocks, 64 pages, 2048+64,
  BCH6.

## 5. Contributions made

- 2026-12-21: openwrt#27681 comment (G416 rev A datapoints: xHCI works with a
  single usb2-phy and no SWAP_IO_SPACE; the PR's reset additions hang the probe
  3/3 on our unit while 40+ boots are clean without them; `0x430 |= 0x80` is a
  PLS[2] write, not a port reset, since HCIVERSION is 0x0096; question whether
  anyone has a failing-boot PORTSC/PORTLI capture for the ~5% enumeration
  flake). https://github.com/openwrt/openwrt/pull/27681#issuecomment-7921917568

## 6. Data still being asked for / wanted

- A failing-boot PORTSC/PORTLI or usbmon capture of the intermittent xHCI
  enumeration hang (asked on #27681) - would confirm Q49 without a boot loop.
- Any RTL9607C SPI-NAND controller register documentation that names the BBI
  relocation fields (asked on svanheule/realtek-registers#4, no reply).
- Whether upstream LED/GPIO register CSVs are complete (same thread).

## 7. Next branches to explore (not yet done)

- [x] ProMix0/realtek-reference - mined (D600): submodule aggregator, all targets already known.
- [ ] zectaiga's GMAC/DSA merged drivers - compare the rtl8_4 tag handling
      with our G416 DTS.
- [x] jameywine/RTL960x wiki - does not exist (404); no wiki to mine.
- [ ] openwrt#27651 (BPI-RT2) - read the i2c-gpio/DT discussion for anything
      reusable on our DTS.
- [~] Eltex/Electra env dumps: key sets recorded (the sibling has
      `bank0_bootcount`, `boot_md5_sum`, `sw_md5_0/1` which ours lacks); values
      are not compared because the dumps contain per-unit data.

## 8. Upstream lore leads (2026-12-21, D574 - lore now reachable via anubis-fetch)

| Lead | Where | Status | For us |
|------|-------|--------|--------|
| RTL9607C USB2 PHY, `[PATCH v9 0/6]` by Rustam Adilov | lore.kernel.org linux-phy, 2026-10-16 | NOT merged (mainline phy-rtk-usb2.c has no rtl9607c) | Upstream-reviewed derivation of the same GPL `usb.c` we ported, explicitly SWAP_IO_SPACE-aware; relevant to Q49. A G416 rev-A datapoint could be contributed if an email identity exists |
| `SPI_REALTEK_SNAND` controller driver + MMIO regmap fix | lore.kernel.org linux-spi, 2026-11-30 | Thread active | Reference for a clean SPI-NAND driver for our SoC family later |
| `rtl8198` lore search | lore.kernel.org | Empty | Nothing upstream under that name |

Saved artifacts: `work/archaeology/upstream-lore/`.

## 9. Multilingual forum leads (2026-12-21, D577 - bunny-fetch)

| Source | Tool result | Lead |
|--------|-------------|------|
| xdaforums.com | reachable, but NO content for RTL9607C/RTL8198D/G416/MX35LF1GE4AB (generic-term search validated) | none |
| 4pda.to thread 1100387 | reachable and readable | **Electra G22 / TS-4022 / Rotek RX-33412** (RTL9607C GPON, our sibling). ViRtI862 built OpenWrt 6.18.67 (eth/LAN/VLAN/PPPoE; no Wi-Fi/GPON), modified U-Boot for a WAN-leak fix and reset-held TFTP recovery (initramfs only) |
| openwrt#27586 (ViRtI862) | open | RX-33412 support: DTS, oneslot slot check refactor, layout check (factory IDs 0..4), ubi_Config mount, sw_commit init |
| openwrt#27529 (ViRtI862) | open | nand.sh write-error propagation - our g416.sh already verifies writes (pipefail + readback) |
| right.com.cn | CF_APP_WAF challenge | not solvable with bunny-fetch |
| csdn.net | HTTP 521 | retry later |

Artifacts: `work/siblings/pr27586.diff`, `pr27529.diff`, `electra_g22_4pda_openwrt_post.txt`.

## 10. routers.txt source triage (2026-12-21, D578)

| Source | Status | Note |
|--------|--------|------|
| ftp.dlink.de/g/g416 | NEW identity | Latest rev-A stock fw zip `G416_fw_reva_11001_ALL_multi_20240425.zip` sha256 4ec40fc9…; inner bin MH01-encrypted ("Salted__"), the 2024 crypto change confirmed |
| dlink-gpl S3 bucket | empty for G416 | no keys with prefix g416 or G416 |
| GPL tarball 769 MB (`G416_sw_reva_GPLcode.tar`) | not downloaded | our extracted GPL already covers 1.07B01-era source |
| forum.openwrt.org main RTL9607C thread p.7 | NEW | U-Boot 2020/2026 ramboot experiments; idea of upstreaming `uboot-realtek` |
| forum.openwrt.org AX10 v3 thread | NEW sibling | TP-Link AX10 v3, AX1500-class RTL9607C, Bismarck 3.7 + U-Boot 2020.01, 2x51 MiB A/B UBI slots, ramboot allowed |
| xdaforums.com | dead end | no content for our chips (D577) |
| right.com.cn | blocked | CF_APP_WAF challenge + account for attachments |

## 11. TP-Link Archer AX10 v3 GPL (2026-12-21, D581)

| Item | Value |
|------|-------|
| URL | https://static.tp-link.com/upload/gpl-code/2026/202610/20261022/GPL_ax10v3.tar.gz |
| Size | 2,206,650,830 B (local: work/archaeology/tplink_ax10v3_gpl/) |
| Content | full vendor SDK: Iplatform (OpenWrt fork), rtl8198/linux-4.4.x, vendors, backports-5.2.8-1, toolchain (289,738 entries) |
| Boot chain in config | bismarck_V3.7 preloader + uboot_v2020.01 (from basic.config) |
| Key detail | PROJECT_NAME=V0A4G_98D_8832B_8192FE_MULTI_WAN_EASYMESH - AX10 v3 uses RTL8192FE (2.4 GHz), the same chip as our G416 |
| Not included | U-Boot source (only tools/u_boot_* binaries helpers) |
| Extracted | ax10v3 product config + luna_mtd_nand (113 files) |

## 12. Identity map (2026-12-22, D602)

Handles cross-mined from commit authorship and PR metadata; only what is proven is listed.

| Identity | Evidence | Relevance |
|----------|----------|-----------|
| **ProMix0 = Michael Zavertkin** | `search/commits?q=author-email:...` returns commits with `author.login=ProMix0` for his address | Author of the RTL9607C i2c and pinctrl drivers, Eltex RG-5520G, BPI-RT2, xHCI; owns rtl9607c-router-dumps, rtl8198d-4.4-sdk, realtek-reference |
| **zectaiga** | GitHub PR author of #24554 (rtl960x DSA), #24737 (GMAC), #26258 (gpio0 irq), #26133 (Buffalo WSR-1500AX2S), #26526 (reset GMAC) | RTL960x switch/ethernet drivers |
| **jameywine** | GitHub + lore | RTL9607C core upstream contributor |
| **ViRtI862** | GitHub + 4PDA | Electra/RX-33412 OpenWrt port, U-Boot TFTP recovery |
| **Rustam Adilov** | `adilov@disroot.org`; commits appear in `omnipha/linux-samsung-s10-exynos9820` with no linked GitHub login | Upstream RTL9607C USB2 PHY v9 author (also co-developed with Zavertkin). The users `rustamadilov` / `adilovrustam` are NOT confirmed as him |
| **YYH2913** | Separate GitHub user (openwrt mirror, mt76, http-uboot, airoha-omci) | Not proven to be zectaiga; unassigned |

---

## 13. Recent replies and activity (2026-12-23, D626)

| Thread | Latest from others | What it means for us |
|--------|-------------------|----------------------|
| Mr-T-443/digisol-gr6011-openwrt#1 | They ask for our dual-bank UBI notes (RAM-boot guard, selector env) and USB/dwc data; describe single-bank 16 MiB SPI NOR (firmware at 0x100000, size 0xE80000, rest JFFS2 overlay), and GISR SMP routing (two per-VPE banks at 0x18003000/0x18003040, all sources to IP2, affinity via GIMR); offer l2-cache patch | Our answer is drafted in `research/PEER_REPLIES_DRAFT.md` §2. Their NOR layout needs adaptation, but the selector/rollback/guard logic carries over. No post sent yet. |
| cssbruno/uf-wifi-openwrt#1 | They want the persistent install design + harness and share GPON/driver/bench work | We already replied (12-23 15:43/15:45) offering the write-up and the credit note (repo + GitLab). Awaiting their answer. |
| openwrt/openwrt#27681 (xHCI) | ProMix0: will retest the USB2 PHY/xHCI branch and the two-PHY question; jameywine: wants the USB2 PHY part from #25705 and the `phys = <&xhci_usb2_phy>, <&usb3_phy>` node; openwrt-ai: dummy bpi-rt2 commit is broken, rebase onto #27651 or squash with a full message | Our 12-22 datapoints (single usb2_phy works for USB2; reset additions hang 3/3 on rev A; 0x430 bit 7 = PLS[2]) are already on the thread. A RAM-boot test of their branch is the natural next datapoint, but it needs serial (owner's rule: only on explicit request). |
| openwrt/openwrt#26969 (DSA RFT) | jameywine: rebased and "just a rebase and a few config fixups"; zectaiga: v3 didn't apply (missing rtl8224_len_calculate, RTL_8261D_VM, num_supplies); we: confirmed 6.18.71 tree facts, offered a G416 RAM-initramfs RFT, asked whether an RFT board should carry its own DTS | We need a concrete commit hash before any RFT; no hardware work requested. |
| openwrt/openwrt#27586 / #27529 (ViRtI862) | Bot review noise only; no reply to us | Nothing to respond to. #27529 is about nand.sh write errors; our g416.sh already verifies writes (pipefail + readback). |
| AndreZiviani/odi-oss#640 | He declined the register list ("keep anything generated from vendor headers out of the project"); agreed the stick is a different chip family with no LEDs | No reply needed; update the LED docs so the odi-oss register offsets (0x1E050/0x1E05C/0x23014) stay separate from our G416 map (0x1E05C blink, 0x1E05C?/0x1E068 LED_EN/0x1B023010 IO_LED_EN). |
| svanheule/realtek-registers#4 | No direct reply; he pointed to jameywine.github.io register browser and confirmed the 0x1814xxxx USB PHY region | Our datapoint is on the thread; nothing actionable. |
| jameywine/openwrt#2 (Feb 2026) | Long-standing EHCI/UTMI endianness thread; no new activity | Reference only; EHCI/OHCI work, not our xHCI blocker. |

Actions: no posts made (approval required). Ready: digisol draft (§2). Follow-up options: (a) post the digisol draft; (b) offer a #27681 RAM-boot test of the USB2 PHY/xHCI branch when ProMix0's retest lands (needs serial, only on request); (c) ask jameywine for a final commit hash for the #26969 RFT; (d) keep uf-wifi exchange open.

---

## 14. GitHub replies posted (2026-12-24, D627)

| Thread | Reply | Content |
|--------|-------|---------|
| Mr-T-443/digisol-gr6011-openwrt#1 | Posted 12-24 07:50 (comment 8025579337) | Install design summary: selector/rollback/commit, in-place update, RAM-boot guard, nandsim harness; single-bank path (Bank-1 reclaimed, in-place rewrite, selector committed) for their NOR layout; USB/PHY 0x1814xxxx note; credit line; offered l2-cache patch |
| tinyredphoenix/DLink-R15-OpenWRT#4 | Posted 12-24 07:51 (comment 8025596802) | /upg validation unknown on G416 (no source, no probe); offered offline 80-byte HB header diff if a G416 plaintext stream is available; restated G416 MTD/AMIT/ubi_Config points and rtl8192fe/rtw89 reuse facts; installed 6.18.71 is the source |
| ricklou2/rtl8198d-router-research#1 | Posted 12-24 07:51 (comment 8025599527) | Thanks; asks for measured-vs-decoded and chip/rev labelling; offers to keep LED/pinmux/NAND tables separate |
| openwrt/openwrt#26889 | Posted 12-24 07:53 (comment 8025617634) | G416 rootfs_data datapoint: volume created on the fly, overlay preserved, in-place rewrite keeps it, readback verification aborts before selector change, stage2 clean-env workaround; EWS2910P not run |

New threads found by harvest (no reply): openwrt#27814 (conduit stats; jameywine/ProMix0 discussion), openwrt#27538 (SGMII; design discussion), uboot-rtl9607c#3 (UART dropped input; not our fork), krotname/openwrt-prplmesh-easymesh#5 and Elengal/openwrt-rx23302#13 (siblings; no direct ask). odi-oss#640 and svanheule/realtek-registers#4 already handled; uf-wifi#1 closed without a new question; jameywine/openwrt#2 dormant.

Harvest note: ricklou2 and digisol both use single-bank NAND/NOR layouts; uf-wifi uses 32 MiB SPI NOR. The install design's selector/rollback/guard logic is the reusable part; the UBI volume IDs are G416-specific.

---

## 15. Reusable discoveries for other RTL9607C / RTL8198D boards (2026-12-25, D672)

Yes — our work produces reusable facts beyond G416. Posted replies are in §14
and `DECISIONS.md` D627; these are the transferable discoveries, kept here so
future agents can find what is general vs G416-specific:

| Discovery | Generalizable part | G416-specific part |
|-----------|--------------------|--------------------|
| `IO_GPIO_EN1` bit 28 enables the modem-power GPIO (kernel `modem-power` consumer, global GPIO 60 = chip1 gpio28 = `0x1800331c`), and `pinmux_g416_leds` RMW enables the front-panel LED GPIOs | Many RTL9607C boards gate GPIO function via `IO_GPIO_EN` (0x1b000038 + bank<<2); polarity 1 = GPIO function | Exact bit/pin map and LED labels |
| `sw_active` / `sw_commit` / `sw_tryactive` selector + serial/Bank-1 rollback + RAM-boot downgrade guard (`/lib/upgrade/g416.sh`, `fwtool` metadata) | Selector/rollback/guard pattern carries to single-bank NAND/NOR siblings (posted to digisol#1 and openwrt#26889) | UBI volume IDs (`ubi_k0`=1, `ubi_r0`=2, `rootfs_data`=0) and env offsets |
| UBI-volume-only install (`ubi_k0`/`ubi_r0`/`rootfs_data`), readback sha256 before selector change, `rootfs_data` created on the fly while overlay preserved | Safe-update checklist (`work/safe_update_preflight`), nandsim regression harness | 126976-byte LEB, 984 LEBs, bad PEB 761, PARTIAL dump |
| Pre-PPP one-time AT cache (`/tmp/g416_modem.cache`) feeding LED signal bars avoids pausing PPP on every WebUI poll | Any Quectel/PPP LTE board with status LEDs or a polling UI | LED GPIO pins, `/etc/init.d/g416_lte` chat script |
| OpenWrt `qrencode` has PNG output disabled at compile time; `-t SVG` works for dynamic WiFi/Tailscale login QR codes | All OpenWrt builds using `libs/qrencode` without `libpng` | `g416-wifi-qr`, `g416-cli-menu` |
| New ucode-based LuCI needs `uhttpd` `ubus_prefix /ubus` (no legacy `lua_prefix`) for UnTangled / RPC UIs | Any OpenWrt SNAPSHOT image shipping `luci-light` + an ubus-based companion UI | UnTangled asset path |

Searches covered EN/DE/PL/JP/RU sources and repeated `gh` sweeps of
`openwrt/openwrt`, `jameywine`, `zectaiga`, `ProMix0`, `svanheule/realtek-registers`,
`digisol`, `ricklou2`, `uf-wifi`, `R15`, `odi-oss`. Full thread/research index is
in this file §§1–14 and `sub_*.md` (D571–D627, D636–D637, D667).
