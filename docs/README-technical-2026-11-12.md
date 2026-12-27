# D-Link Eagle Pro AI AX1500 4G — "G416" — source-code & firmware work

Short answer: **yes, source code exists** (D-Link publishes it), **and I rebuilt the vendor firmware
from that source** — but the device is *not* an OpenWrt target, so "modern OpenWrt + LuCI" is a real
porting project, not a build-flag change. Details, evidence and a porting plan below.

---

## 1. What the device actually is

| Item | Value | Source of truth |
|---|---|---|
| Marketing name | D-Link Eagle Pro AI AX1500 4G CAT6 Smart Router | dlink.com product page |
| Model / SKU | **G416** (also G416/CP, /ISP, /EE, /IDU) | D-Link manual + GPL board name `BENYUAN_V2_G416C` |
| Hardware rev. | A1 (A2 exists) | D-Link support |
| SoC | **Realtek RTL8197F** (MIPS32r2 "Lexra", dual core @1.4 GHz) | GPL `linux-4.4/.config`: `CONFIG_RTL_8197F=y`, `CONFIG_CPU_MIPS32_R2=y`, `CONFIG_ARCH_CPU_MIPS24K=y` |
| RAM / Flash | 256 MB RAM / **128 MB SPI-NAND** | manual + board config `SPINAND/8197H/BENYUAN_V2_G416C` |
| Ethernet | external **RTL8367R** 5-port gigabit switch (1 WAN + 3 LAN + CPU port) | board config `VG_8832BR_8367R` |
| WiFi | 5 GHz **RTL8832BR** (PCIe) + 2.4 GHz on-SoC (RTL8197F/`rtl8192cd`) | board config + `g6_wifi_driver` in GPL tree |
| LTE | Cat6 modem (SIM slot, SMS LED) | manual |
| Bootloader | Realtek u-boot + **D-Link web recovery UI** (192.168.0.1) | manual/firmware behaviour |

Note: it is *not* the DIR-1960 (that one is MediaTek MT7621). Searching for "DIR-1960" here is a dead end.

## 2. Where the source code is

D-Link publishes it on the GPL bucket (found by dumping the bucket listing — 7926 objects):

```
https://dlink-gpl.s3.amazonaws.com/GPL2500011/G416C_GPL.zip     (702 MB)
  └─ G416C_A1_GPL_DLink.tar.gz   (704 MB)  →  rtl819x/
       ├─ linux-4.4/            kernel 4.4 + vendor drivers (incl. SPI-NAND driver `drivers/mtd/nand/rtk`)
       ├─ backports-5.2.8-1/    Realtek WiFi (g6_wifi_driver / rtl8192fe / rtw88)
       ├─ boards/rtl8197F/      board config SPINAND/8197H/BENYUAN_V2_G416C + **prebuilt fw.bin/root.bin/vmlinux.elf**
       ├─ toolchain/            prebuilt mips-EL gcc (uClibc) toolchains
       ├─ users/                web server (BOA), busybox 1.24.1, openssl 3.0.15, curl, ppp, …
       └─ target/tools/mkimg    image builder (mgbin/cvimg) + AES/signing flow
```

The archive even ships D-Link's **CI build tree** (prebuilt `fw.bin`, `root.bin`, `vmlinux.elf`, a
13 MB build log) — extremely useful for diffing a local build against the released image.

Build command (from the archive's README): `make G416C=1 SG=1` → `boards/rtl8197F/image/fw.bin`.

## 3. What I built (and verified)

`build-firmware.sh` + `patches/` reproduce the build end-to-end on Debian 12 / Ubuntu 22.04+.

Result in this directory:

| File | Size | SHA-256 |
|---|---|---|
| `fw.bin` | 16,001,072 | `cd050055a779aae47c9ab15cda60458375bc56eca691c50dc64b5578fa7f9e4c` |
| `fw.trx` | 16,001,104 | `8399db2c44bb91204e97c361417c0d27aff0732f5b54d97df9cd7c107d5aaad7` |

Validation performed (offline, no G416 available here):

* build completes with **0 errors**;
* `fw.bin` is **byte-size and header-identical** to the image D-Link shipped in the GPL package
  (same 72-byte `gc6f` header, same size) — only the payload differs, as expected for a rebuild;
* `fw.trx` **decrypts to exactly `fw.bin`** with the SDK key
  (`openssl enc -d -aes-256-cbc -md sha256 -k KAYAN230908firewareEncry -salt -in fw.trx`),
  i.e. the vendor's encryption/signing envelope is intact;
* the rebuilt rootfs contains the D-Link web UI (192 web files under `www/`), so the device keeps
  its original web interface.

Fixes the SDK needed (all in `patches/` + `build-firmware.sh` §4):
`libc6-i386`/`libstdc++6:i386` for the 32-bit SDK helper binaries; missing `g6_wifi_driver`/`ther_ctrl`
symlinks in the backports tree; D-Link's Jenkins absolute paths rewritten (text files only — rewriting
them inside ELF files corrupts them); `mkimg` sourcing `.config` files that contain invalid shell
identifiers (`CONFIG_APP_CURL_8.10.1=y`); host `-no-pie` link for `mksquashfs`; openssl rebuilt with the
cross compiler (otherwise it silently produces x86 libraries); `lzma` wrapper picking the LZMA 9.x
binary; lost `romfs:` rules in `ndisc6`/`libnl`; tolerant `romfsinst`/`image` steps.

**Caveat, stated plainly:** this is a *rebuild of the vendor firmware* (kernel 4.4, busybox 1.24.1,
D-Link web UI) — reproducible and flashable, but it is **not** "modern" in the OpenWrt sense, and I
could not boot it on real hardware from here. It is best used as a known-good baseline/backup.

### Flashing it (web UI)

1. Back up first: stock web UI → *Management → Upgrade*, or dump the flash over serial if you have UART.
2. Stock web UI → *Management → Upgrade → Advanced Settings → Choose File* → `fw.bin` → *Apply*.
   (Some browsers on Linux fail the multipart upload — use `curl -v -i -F "firmware=@fw.bin" <router-ip>`
   instead; D-Link's own UI in older firmware required a signed/encrypted image, `fw.trx` covers that case.)
3. Recovery path if the upgrade bricks the UI: hold **Reset** while powering on → recovery web UI at
   `http://192.168.0.1` (static IP 192.168.0.2/24 on your PC) → upload the image again.

## 4. The real answer for "modern firmware with a web UI": OpenWrt

**OpenWrt upstream does not support the G416.** `openwrt-25.12` contains zero references to `g416`;
there is no device tree, image recipe or platform script. Reasons:

* Realtek RTL8197F (Lexra MIPS) has **no upstream Linux support** — no SoC support, no SPI-NAND
  controller driver, no upstream RTL8367R DSA support on that platform;
* the vendor flash is **SPI-NAND**, and the community mainline ports for this SoC family
  (all SPI-**NOR**) have no NAND support at all.

Closest existing work (both are real, working mainline-ish ports of the *same* SoC):

| Project | SoC | Notes |
|---|---|---|
| `sowarden/hh71vm-openwrt` | RTL8197FS + RTL8812FE | Full OpenWrt 19.07 / kernel 4.14 port of an **LTE router**: LuCI, Qualcomm modem + SMS, install into Realtek SPI flash. Closest functional match (also a 4G router). SPI-NOR only. |
| `ADCDS/openwrt-dlink-dir842-r1` | RTL8197F + RTL8367S | Mainline OpenWrt for a D-Link with the same SoC/switch; installs **through D-Link's own web UI**; hardware NAT offload in the switch ASIC. |
| `ggbruno/openwrt` (branch `lexra`) | RTL838x/839x family | The `lexra` target plus the SoC/ethernet work that the two ports above build on. |

**Blocker list for a G416 OpenWrt port**

1. **SPI-NAND driver.** The vendor driver (`linux-4.4/drivers/mtd/nand/rtk`) must be ported to a
   modern kernel. This is the critical path; everything else is comparatively small.
2. **Device model / board config.** RTL8197F boards are configured through board files, not DT.
   The G416's MAC scheme, LED map (Power/Internet/2.4/5/LTE/SMS/signal bars), switch port map and
   PCIe WiFi (RTL8832BR) calibration data must be reproduced.
3. **Flash layout** (from the vendor kernel's `drivers/mtd/rtkxxpart.c`, NAND branch) — dual bank A/B:
   * bank 1: `boot` 0x0000000 +5 MB, `setting` 0x500000 +3 MB, `linux` 0x800000 +6 MB,
     `rootfs` 0xE00000 +58 MB
   * bank 2 (backup, `CONFIG_RTL_FLASH_DUAL_IMAGE_OFFSET=0x4800000`): `boot2`, `setting2`, `linux2`, `rootfs2`
   * `CONFIG_RTL_ROOT_IMAGE_OFFSET=0xE00000`, rootfs is **squashfs**, `CONFIG_RTL_FLASH_SIZE=0x7000000`
   * confirm on the device with `cat /proc/mtd` before writing anything
4. **LTE modem**: the G416's Cat6 module still needs to be identified (model + AT/QMI/MBIM interface)
   before its WAN/failover/SMS features can be reproduced. The hh71vm port is a good reference
   (Qualcomm modem handling in LuCI + rpcd).
5. **Container/acceptance**: the vendor bootloader expects its own image envelope; the DIR-842 port
   shows how to get an OpenWrt image through a D-Link web UI.

**Realistic estimate:** this is a multi-week port with hardware in hand (UART at 38400 8N1 for
recovery, and a device to test on) — it is not something that can be produced and *trusted* without
a physical G416. If you want, I can start the NAND driver port (step 1) and set up the
hh71vm-based build tree with a `dlink_g416` device profile; validation would have to happen on your
unit.

## 5. Context worth knowing

* The G416 firmware line is **EOL** (D-Link US EOL/EOS 2024) and the shipped web UI has a long list of
  unauthenticated/LAN-side RCE CVEs (e.g. CVE-2023-50208 `ovpncfg`, CVE-2024-6044/6045 on the
  Eagle Pro AI family). A modern firmware matters here.
* `fw.bin`/`fw.trx` above are the *vendor* firmware lineage — they do not fix those web-UI CVEs;
  only an OpenWrt (LuCI) build does.
* Always keep a flash backup before touching the MTD layout; the stock web UI can restore the
  "setting"/`hwsetting` area (MAC addresses) and the dual-image bank.

## 6. Files here

```
fw.bin, fw.trx          rebuilt vendor firmware (see table above)
SHA256SUMS              checksums
build-firmware.sh       end-to-end reproducible build from D-Link's GPL tarball
patches/*.diff          unified diffs of every SDK source change the build needed
sdk-tree/               the unpacked+patched Realtek SDK with the completed build
                        (boards/rtl8197F/image/ holds the generated fw.bin / fw.trx /
                         linux.bin / root.bin / vmlinux.elf, plus D-Link's prebuilt
                         reference images for comparison)
```

`sdk-tree/` is ~3 GB (it contains the kernel and WiFi-driver object trees). To rebuild from
scratch instead, run `./build-firmware.sh` — it re-downloads the GPL package and re-applies
the patch set.
