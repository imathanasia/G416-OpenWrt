# D-Link Eagle Pro AI AX1500 4G — "G416 A1" — OpenWrt 6.18

<p align="center"><img src="images/logo-g416.svg" alt="D-Link G416 running OpenWrt" width="820"></p>

**Project and packaging: [@ImAthanasia](https://github.com/ImAthanasia).**
**Start here: [what this router can do now](docs/use-cases.md) — the feature list and real-world scenarios.**

**v1.2 public release.** A working OpenWrt build for the **D-Link G416 A1** (RTL9607C / RTL8198D, 128 MB SPI-NAND, 4G LTE).
It boots as a complete router out of the box: LAN `192.168.1.1/24` with DHCP, LTE dial-up on any SIM
(APN auto-detected from the SIM's MCC/MNC, fallback `internet`), 2.4 + 5 GHz Wi-Fi, Adblock, LuCI,
and a friendly local dashboard.
Every number on this page was read from a real unit.

**New in v1.2:** security bumps for procd, ustream-ssl and iwinfo (OpenWrt advisories
2026-12-13/19), hardened LTE manual Refresh/Reconnect and watchdog recovery (single combined
modem query, immediate-busy locking, clean PPP/chat teardown, throttled USB-modem reset,
IPv4-only/4-endpoint data checks with direct-IP fallback, attempt-based backoff), and RTL9607
thermal sign-extension + clock error-path fixes. See [`CHANGELOG.md`](CHANGELOG.md).

![OpenWrt](images/badges/openwrt.svg)
![kernel](images/badges/kernel.svg)
![SoC](images/badges/soc.svg)
![WiFi](images/badges/wifi.svg)
![LTE](images/badges/lte.svg)
![RAM](images/badges/ram.svg)
![flash](images/badges/flash.svg)

## Why bother

D-Link's stock firmware is old and closed. The hardware is still good: a dual-core MIPS SoC,
256 MB RAM, 128 MB NAND, a Cat 6 LTE modem, Wi-Fi 6 on 5 GHz — so I ported current OpenWrt to it,
wrote custom LTE/LED/NAND glue, and kept the safe-update path to Bank 1 intact (OEM Bank 1 is never
written; U-Boot survives).

## What it does

A short list; the long version with before/after is in [`docs/use-cases.md`](docs/use-cases.md).

* **4G/LTE router out of the box** — insert any SIM card (Play, T-Mobile, Orange, Plus and more):
  APN and dial string are auto-selected from the SIM's MCC/MNC using the 641-entry table ported from
  D-Link's stock `auto_apn` (fallback `internet`), with manual override on `/lte.html`; auto-dial via PPP,
  NAT + DNS for the LAN.
* **Self-healing LTE** — a supervised watchdog checks the link every 15 s and real HTTP connectivity
  every 60 s, then recovers with layered actions (PDP redial → radio cycle → modem reset) and
  backoff; boot releases init early and dials in the background.
* **Friendly project page** at `http://192.168.1.1/g416.html` with live LTE/up time/temperature/RAM,
  Wi-Fi join QRs and links to everything; a **Mobile / SIM** page at `/lte.html` for signal, APN,
  PIN and SMS; a **LED / GPIO map** page at `/ledmap.html` with manual LED test sweep.
* **Wi-Fi 2.4 GHz + 5 GHz on by default** — SSIDs `G416-2G` and `G416-5G`, WPA2-PSK password `g416router` (change it right after first boot in LuCI → Network → Wireless).
* **Ad blocking for every LAN device** — Adblock with a local blocklist (109k+ domains).
* **LuCI (Proton2025 theme) + UnTangled** companion interface on `/untangled/`.
* **CLI helper menu** — run `g416-cli-menu` over SSH: Diagnostics (incl. LTE events/fail snapshots),
  Tailscale setup (auth key, exit node, login-URL QR), hardened tinyproxy egress, built-in apps;
  shows the example command before running it and enables nothing automatically.
* **Persistent, rotating logs** — `/mnt/data/logs/messages.log` + 4 rotations (≈1.25 MB) and
  `/mnt/data/logs/lte-events.log`; survive reboots and updates.
* **Safe updates** — UBI-only install to Bank 0; OEM Bank 1 and U-Boot are never touched; serial rollback
  `setenv sw_commit 1; saveenv; reset`.
* **Default credentials**: SSH/LuCI `root` / `g416admin`, Wi-Fi `G416-2G`/`G416-5G` / `g416router` (change both right away with `passwd` and LuCI → Network → Wireless).
* **Extras installed**: Tailscale, ZeroTier, tinyproxy (disabled by default, hardened header config), ttyd web terminal, nlbwmon,
  btop, tmux; 256 MB RAM / 128 MB NAND (about 34 MB free on `/mnt/data`).

## Hardware

Read from `/proc/cpuinfo`, `/proc/mtd`, `iw` and `lsusb` on the running box.

| | |
|---|---|
| Model | D-Link **G416 A1** (Eagle Pro AI AX1500 4G) |
| SoC | Realtek **RTL9607C** (RTL8198D), MIPS interAptiv, multi-core |
| RAM / Flash | 256 MB DDR3 / **128 MB SPI-NAND** (UBI: `ubi_k0` 10M, `ubi_r0` 35.1M, `rootfs_data` 3.3M, `ubi_data` 44.1M) |
| LTE | **Quectel EG060V-EAAA** Cat 6 (USB `2c7c:6004`), firmware A20 |
| Wi-Fi | 2.4 GHz **RTL8192FE** + 5 GHz **RTL8852AE** (Wi-Fi 6 / 802.11ax) |
| Ethernet | 2× GbE LAN (`lan1`, `lan2`) + 1× GbE WAN |
| USB | 1× USB host (modem) |
| Serial | 4-pin TTL 115200 8N1 (recovery/console) |
| Boot | U-Boot + `sw_active`/`sw_commit`/`sw_tryactive` slot selector in env |

## What is already configured

| Area | What you get |
|---|---|
| **LAN** | `192.168.1.1/24`, DHCP server on (5-min lease), DNS via dnsmasq (static upstreams + Adblock) |
| **LTE** | background auto-dial on boot (`g416_lte`), APN `auto` from the SIM's MCC/MNC (`/usr/share/g416/apn.tsv`, 641 entries) with `internet` fallback (manual APN on `/lte.html` or `uci set g416_lte.settings.apn=...`); home-PLMN lock from IMSI; watchdog + layered recovery (PDP redial → `AT+CFUN=0/1` → `AT+CFUN=1,1`) with backoff and persistent `lte-events.log`; WebUI refresh re-dials `pppd` directly |
| **Wi-Fi** | 2.4 GHz `G416-2G` + 5 GHz `G416-5G`, WPA2-PSK password `g416router`, **enabled by default**; rtw89 + rtl8192fe cold-start guards/mac80211 fixes; change SSID/password in LuCI → Network → Wireless |
| **Web UI** | `/g416.html` project dashboard, `/lte.html` mobile/SIM, `/ledmap.html` LED map, `/cgi-bin/luci` (Proton2025), `/untangled/` |
| **Health page** | live values on `/g416.html`; LED map page drives front-panel LEDs and stores notes on `/mnt/data`; AT cache age is monotonic (uptime-based) |
| **CLI** | `g416-cli-menu` (diagnostics, LTE events, Tailscale setup/QR, tinyproxy egress, built-in apps), `g416-wifi-qr`, `g416-log-archive` (cron every 5 min), opt-in `g416-net-tune` |
| **Extras** | Adblock (local blocklist), Tailscale (off by default), ZeroTier (off), tinyproxy 1.11 (disabled, hardened defaults), ttyd, nlbwmon, btop, tmux, qrencode |
| **NAND / storage** | `/mnt/data` (`ubi_data`, 44 MiB) auto-mounted from baked `/etc/config/fstab`, survives `sysupgrade -n` and factory reset; bank-0 UBI install via `g416.sh` with sha256 readback; never writes U-Boot or OEM Bank 1 |
| **Boot** | preinit failsafe wait 2 s; `rtw89` direct firmware load; kernel `-mtune=interaptiv`; log hygiene (`cronloglevel=7`, `plex.direct` allowlist) |
| **Logs** | RAM ring (logd 128 KB) archived every 5 min to `/mnt/data/logs/messages.log` with 4 × 256 KB rotations; `lte-events.log` with `[+uptime]` prefixes |

## Screenshots

Captured from the running unit (headless Chromium; redacted: IPs, IDs, Wi-Fi QRs). All files are in [`images/`](images/).

| | |
|---|---|
| ![Project page](images/g416-page.png) | ![Mobile / SIM](images/g416-lte.png) |
| **G416 project page** — live status, links, Wi-Fi join (QRs hidden here) | **Mobile / SIM** — LTE status, signal, APN, PIN, SMS |
| ![LED map](images/g416-ledmap.png) | ![LuCI login](images/luci-login.png) |
| **LED / GPIO map** — LED sweep and saved notes | **LuCI login** — Proton2025 theme, branded "D-Link G416" |
| ![LuCI overview](images/luci-overview.png) | ![UnTangled](images/untangled-login.png) |
| **LuCI overview** — firmware/accreditation, system status | **UnTangled** companion UI |

## Flashing

This is a **NAND/UBI install** for the G416 (Bank 0) using `sysupgrade` + the device's own
`/lib/upgrade/g416.sh`; the U-Boot environment selector (`sw_active`/`sw_commit`/`sw_tryactive`)
keeps OEM Bank 1 intact. Use the install guide
[`docs/install-from-stock.md`](docs/install-from-stock.md) and the detailed safety plan in
[`research/NAND_WRITE_PLAN.md`](research/NAND_WRITE_PLAN.md). Rollback is via serial:
`setenv sw_commit 1; saveenv; reset`.

Technical details, decision history and build recipes live under [`research/`](research/) and
[`docs/README-technical-2026-11-12.md`](docs/README-technical-2026-11-12.md).

## Security & CVE hygiene

Built fresh on **current OpenWrt 6.18 / Linux 6.18.71** (kernel tarball verified against the signed
upstream SHA-256) rather than the vendor's EOL 4.4 kernel. The 695-patch OpenWrt queue was audited
(673 applied clean, 8 obsolete patches removed, 13 rebased) and userland packages were reviewed for
known CVEs (e.g. dropbear bump). Default services are kept off (Tailscale, ZeroTier, tinyproxy),
root has a default password to be changed on first boot, and the WAN firewall rejects inbound
traffic. Details and package audit table in
[`research/KERNEL_6.18.71_AUDIT.md`](research/KERNEL_6.18.71_AUDIT.md).

## Known quirks / limitations

* LTE dial can take up to ~1–2 minutes after a cold boot when the modem first latches a roaming
  operator; the watchdog and layered recovery handle it automatically. A healthy link is never disturbed.
* No IPv6 on LTE (PPP is IPv4-only); LAN IPv4 routing is the supported path.
* Overlay is small (factory 3.3 MB, ~1 MB free); logs and bulk data live on `/mnt/data`
  (auto-mounted from `ubi_data`, ~34 MB free), which survives updates and factory reset.
* Public release images carry the default Wi-Fi credentials above; build a private/custom image
  to bake your own SSID/key (never publish your credentials).
* Root default password is `g416admin` (SSH/LuCI) — change it with `passwd` on first boot.
* If you reset config with `firstboot -y` while running, **reboot before expecting `/etc` writes or SSH**:
  `firstboot -y` removes `/overlay/work` from the live overlay mount; the next boot recreates it and
  re-runs first-boot defaults (root password, SSH host keys).
* `rtw89` can log an optional missing `rtw8852a_fw-1.bin`; Wi-Fi falls back and works.
* No in-place Attended Sysupgrade: flash a new image instead.

## Repository layout

| Path | Content |
|---|---|
| `releases/` | public v1.1 and v1.0 images, checksums, release notes |
| `images/` | hero logo, badges, live screenshots (see `images/README.md`) |
| `docs/` | product docs (`use-cases.md`, `limitations.md`, install guide, old technical README) |
| `research/` | safe NAND install plan, NAND/storage notes, kernel/CVE audit, change cookbook |
| `work/files/` | public staged OpenWrt files (UCI configs, init scripts, WebUI, CLI helpers) |
| `work/` | device glue sources (`g416.sh`, `g416_lte`, PPP options, wireless defaults) and helpers |

## Credits & licensing

OpenWrt is GPL-2.0; G416 board support and custom glue by **ImAthanasia**
(<https://github.com/imathanasia>). Stock G416 GPL sources are D-Link's; this build is not
affiliated with D-Link.
