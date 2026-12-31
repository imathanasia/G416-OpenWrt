# What this router can do now — D-Link G416 A1

Written for the D-Link G416 A1 with this OpenWrt 6.18 build. Project and packaging by **ImAthanasia**.
Scenarios first; the full feature table follows.

## Practical scenarios

**"My internet comes from a SIM card"** → insert the SIM, power on. LTE dials automatically with APN
`internet` (works on Play, T-Mobile, Orange, Plus without changes; change the APN on `/lte.html` if
your SIM needs another one). LAN clients get internet through the router's LTE with NAT and DNS.

**"I want a normal home router, not a modem"** → LAN is `192.168.1.1/24` with DHCP on. Plug your switch
or PC in and you are online; Wi-Fi 2.4 GHz `G416-2G` + 5 GHz `G416-5G` are on by default with WPA2-PSK password
`g416router` (change it right after first boot).

**"I want to see what's going on without guessing"** → open `http://192.168.1.1/g416.html` for a live
status page (LTE, uptime, temperature, RAM, links), `/lte.html` for signal/APN/PIN/SMS, `/ledmap.html`
for LEDs, and `/cgi-bin/luci` for full OpenWrt management. Over SSH run `g416-cli-menu` for guided
diagnostics (it prints the exact command before running it).

**"Ads on phones and the smart TV"** → Adblock is enabled with a local baked blocklist;
dnsmasq resolves for the whole LAN and blocks known ad/tracker domains.

**"Somebody turned the modem off / wrong operator"** → `g416_lte` boots in the background (init is
released early) and checks real HTTP connectivity. If there is no data it runs layered recovery:
soft PDP redial (`AT+CGACT=0,1`), then radio cycle (`AT+CFUN=0/1`), then full reset (`AT+CFUN=1,1`),
with rate limiting. A supervised watchdog keeps checking link + data every 15 s / 60 s and retries
with backoff (60 s → 1 h), writing persistent history to `/mnt/data/logs/lte-events.log`. A healthy
link is never disturbed.

**"I want the router reachable from outside my LAN"** → Tailscale and ZeroTier are installed (off by
default; start Tailscale from the CLI menu or LuCI and scan the login-URL QR shown by the menu).
The CLI menu also sets up a hardened tinyproxy egress (disabled unless you enable it).

**"I reboot a lot"** → `/mnt/data/logs/messages.log` keeps syslog across reboots with rotation
(4 × 256 KB) and `lte-events.log` keeps LTE recovery history; `/mnt/data` is auto-mounted from
`ubi_data` on every boot, so logs, LTE state, backups and LED notes survive updates and resets.

**"I want to update safely"** → updates write Bank 0 only (`ubi_k0`/`ubi_r0`) with sha256 readback;
OEM Bank 1 and U-Boot are never touched. Rollback is a serial command (`setenv sw_commit 1; saveenv; reset`).

## Full feature list

| # | Job | What you get |
|---|---|---|
| 1 | **LTE internet** | Quectel EG060V-EAAA Cat 6, background PPP auto-dial on boot, APN auto from SIM + manual override, signal/APN/PIN/SMS page, watchdog + layered auto-recovery with backoff |
| 2 | **LAN routing** | `192.168.1.1/24`, dnsmasq DHCP + DNS, firewall4/nftables masquerade on `ppp0`, 2× GbE LAN + 1× GbE WAN |
| 3 | **Wi-Fi** | 2.4 GHz `G416-2G` (RTL8192FE) + 5 GHz `G416-5G` (RTL8852AE, 802.11ax), WPA2-PSK (`g416router`), on by default, bridged to LAN |
| 4 | **Dashboard** | `/g416.html` live status (LTE, uptime, temperature, RAM, load) + `/lte.html` + `/ledmap.html` + LuCI + UnTangled at `/untangled/` |
| 5 | **Ad blocking** | Adblock with 109k+ domains baked in, loaded at boot |
| 6 | **Diagnostics** | `g416-cli-menu` submenus (Diagnostics, Tailscale, Built-in apps) with example commands; `logread`, `iwinfo`, `ttyd`, `btop`, `tmux`, `nlbwmon` |
| 7 | **Remote access** | Tailscale + ZeroTier installed (start on demand; Tailscale login-URL QR from the CLI menu or host helper) |
| 8 | **Proxy** | tinyproxy 1.11 installed, disabled by default, hardened defaults (Via/X-Tinyproxy stripping, allowlists); CLI menu sets it up on demand |
| 9 | **LEDs** | Full GPIO/LED map with a manual scan page and saved notes |
| 10 | **Logs** | RAM logd + archiver to auto-mounted `/mnt/data/logs` (5-min cron, 4 × 256 KB rotation) + `lte-events.log` |
| 11 | **Safe updates** | Bank-0 UBI install, sha256 readback, overlay preserved, `/mnt/data` auto-mount from baked fstab, OEM Bank 1/U-Boot untouched, serial rollback |
| 12 | **Built-in toolchain** | `qrencode` (SVG QR), `sms_tool`, `usbreset`, `tio`, `curl`/`wget`, `sysupgrade`, opt-in `g416-net-tune` |
| 13 | **Boot** | preinit failsafe wait 2 s, direct `rtw8852a_fw.bin` load, kernel `-mtune=interaptiv`, early init release |
