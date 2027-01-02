# Current OpenWrt 6.18 for the D-Link G416 A1 (RTL9607C / 4G LTE) — v1.2

![D-Link G416 running OpenWrt](https://raw.githubusercontent.com/ImAthanasia/G416-OpenWrt/main/images/logo-g416.svg)

**Repo:** https://github.com/imathanasia/G416-OpenWrt
**Release (v1.2):** https://github.com/imathanasia/G416-OpenWrt/releases/tag/v1.2
Project and packaging by [@ImAthanasia](https://github.com/ImAthanasia).

I rebuilt current OpenWrt for the **D-Link G416 A1** ("Eagle Pro AI AX1500 4G"), a Realtek
RTL9607C/RTL8198D MIPS box with a Quectel EG060V-EAAA Cat 6 LTE modem. Stock firmware was old and
closed; the hardware is still capable. This is now a daily-use router here, with LTE, Wi-Fi, LAN,
LuCI, and a custom dashboard all working. Every number below was read off a real unit.

**v1.1 update (2026-12-31):** self-healing LTE watchdog with layered recovery (PDP redial → radio
cycle → modem reset) and backoff, background LTE boot, faster boot (preinit 2 s, direct rtw89
firmware load, `-mtune=interaptiv`), Wi-Fi reliability patches, `/mnt/data` auto-mount baked into
fstab, hardened tinyproxy defaults, extended CLI menu, and AT-cache/cache-age fixes. Full list in
[`CHANGELOG.md`](https://github.com/imathanasia/G416-OpenWrt/blob/main/CHANGELOG.md).

**v1.2 update (2027-01-02):** security package bumps (procd, ustream-ssl, iwinfo) from the
December OpenWrt advisories; further LTE manual Refresh/Reconnect hardening (single combined
modem query, immediate-busy lock, clean PPP/chat teardown, throttled USB-modem reset, IPv4-only
4-endpoint data checks with direct-IP fallback, attempt-based watchdog backoff + 10-minute
stable reset); RTL9607 thermal sign-extension fix and clk-rtl83xx error-path fix.

## Hardware (from `/proc/cpuinfo`, `/proc/mtd`, `iw`, `lsusb`)

| | |
|---|---|
| SoC | Realtek **RTL9607C / RTL8198D** (MIPS interAptiv) |
| RAM / Flash | 256 MB DDR3 / **128 MB SPI-NAND** (UBI) |
| LTE | **Quectel EG060V-EAAA** Cat 6 (USB `2c7c:6004`, firmware A20) |
| Wi-Fi | 2.4 GHz **RTL8192FE** + 5 GHz **RTL8852AE** (Wi-Fi 6) |
| Ethernet | 2× GbE LAN + 1× GbE WAN |

## What it does out of the box

* **LTE from any SIM** — auto-dial on boot; APN **auto-selected from the SIM's MCC/MNC** using a
  641-entry table ported from D-Link's stock `auto_apn` GPL binary (fallback `internet`, manual
  override on `/lte.html`); forces the SIM's **home PLMN** from `AT+CIMI` to avoid roaming camp-on,
  and automatically re-registers the modem (`AT+CFUN=1,1`) if a cold boot gives an IP with no data.
* **Router defaults** — LAN `192.168.1.1/24`, DHCP + DNS, firewall4 NAT onto `ppp0`.
* **Wi-Fi on by default** — `G416-2G` (2.4 GHz) and `G416-5G` (5 GHz), WPA2-PSK `g416router`.
* **Friendly local pages** — `/g416.html` live status + Wi-Fi join QRs, `/lte.html` Mobile/SIM
  (signal, APN, PIN, SMS), `/ledmap.html` LED/GPIO map, plus LuCI (Proton2025) and UnTangled.
* **Extras** — Adblock (109k+ domains on `/mnt/data`), Tailscale, ZeroTier, tinyproxy (off by
  default), ttyd, nlbwmon, btop, tmux, qrencode, `g416-cli-menu` guided diagnostics, and rotating
  persistent logs in `/mnt/data/logs` (survive reboot).
* **Safe updates** — UBI-only Bank-0 install (`g416.sh`) with SHA-256 readback; OEM Bank 1 and
  U-Boot are never written; serial rollback `setenv sw_commit 1; saveenv; reset`.
* **Security / CVE hygiene** — built fresh on OpenWrt 6.18 / signed Linux 6.18.71 tarball (not the
  vendor's EOL 4.4 kernel), 695-patch queue audited (8 obsolete removed, 13 rebased), userland
  packages reviewed (`research/KERNEL_6.18.71_AUDIT.md`), minimal default services.

## Screenshots

| | |
|---|---|
| ![G416 dashboard](https://raw.githubusercontent.com/ImAthanasia/G416-OpenWrt/main/images/g416-page.png) | ![Mobile / SIM](https://raw.githubusercontent.com/ImAthanasia/G416-OpenWrt/main/images/g416-lte.png) |
| **`/g416.html`** — live status, links, Wi-Fi join (QRs hidden in public shot) | **`/lte.html`** — signal, APN, PIN, SMS |
| ![LED map](https://raw.githubusercontent.com/ImAthanasia/G416-OpenWrt/main/images/g416-ledmap.png) | ![LuCI overview](https://raw.githubusercontent.com/ImAthanasia/G416-OpenWrt/main/images/luci-overview.png) |
| **`/ledmap.html`** — LED sweep + saved notes | **LuCI** — Proton2025, G416 branding + accreditation |

## Installing from stock

The stock D-Link web UI only accepts signed vendor images, so you cannot flash this `.bin` through
it. Installation needs a **4-pin UART header** (J2: `GND TX RX VCC`) + **3.3 V USB-TTL adapter**,
TFTP-booting the stage1 initramfs into RAM, then `sysupgrade -n -F` of the sysupgrade image (Bank 0
only). Full noob-friendly guide:
[`docs/install-from-stock.md`](https://github.com/imathanasia/G416-OpenWrt/blob/main/docs/install-from-stock.md).

![J2 UART header](https://raw.githubusercontent.com/ImAthanasia/G416-OpenWrt/main/images/uart-header-crop.jpg)

![3.3 V USB-TTL wiring](https://raw.githubusercontent.com/ImAthanasia/G416-OpenWrt/main/images/uart-wiring.svg)

## Default credentials (change immediately)

* SSH / LuCI: `root` / `g416admin` (run `passwd`)
* Wi-Fi: `G416-2G` and `G416-5G` / `g416router` (change in LuCI → Network → Wireless)

## Known limitations

IPv4-only LTE (no IPv6 default route), small factory overlay (use `/mnt/data`, ~34 MB free),
cold-boot LTE recovery can take ~1–2 minutes if the modem latches a roaming operator. No attended
sysupgrade — flash releases from this repository instead. Happy to answer questions and take
field reports on other SIMs/regions.
