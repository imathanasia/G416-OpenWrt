# Changelog — D-Link G416 A1 OpenWrt

## v1.2 (public) — 2027-01-02

Security and LTE-reliability release. Same OpenWrt 6.18 / Linux 6.18.71 base as v1.1.

### Security package updates (OpenWrt advisories)

* **procd** `2026.11.03~fb611687` → `2026.12.14~e9c33ebe` — fixes
  [GHSA-prm4-4v9v-r56r](https://github.com/openwrt/openwrt/security/advisories/GHSA-prm4-4v9v-r56r)
  (high: unprivileged `hotplug.*` callers could run commands as root) and
  [GHSA-mj72-jhc6-x82j](https://github.com/openwrt/openwrt/security/advisories/GHSA-mj72-jhc6-x82j)
  (medium: forged uevents with CAP_NET_ADMIN could run code as root).
* **ustream-ssl / libustream-mbedtls** `2026.03.01~99f1c0db-r1` → `2026.12.16~56be6cb4`
  — fixes [GHSA-w2jm-pvcf-5gwp](https://github.com/openwrt/openwrt/security/advisories/GHSA-w2jm-pvcf-5gwp)
  (medium: HTTP client could send requests/credentials to a server whose certificate does
  not match the hostname).
* **iwinfo / libiwinfo** `2026.05.26~66bdd1a0` → `2026.12.16~fddb8642` — fixes
  [GHSA-43f3-wqwg-9588](https://github.com/openwrt/openwrt/security/advisories/GHSA-43f3-wqwg-9588)
  (medium: stack buffer overflow in rpcd when a Wi-Fi scan returns 324+ BSS entries).
* Already fixed or not applicable in this image: rpcd (session-ID and ACL-symlink fixes
  present), libubox, cgi-io (download path canonicalization present), hostapd APuP fix
  (APuP not enabled), odhcpd hostname escaping (DHCPv6 FQDN lease-file/XSS injection
  mitigated; `statefiles_escape_hostname()` present). Kernel 6.18.71 was still the latest
  6.18 longterm as of 2027-01-02.

### LTE reconnect and watchdog hardening

* WebUI Mobile/SIM **Refresh** now issues one combined AT+SMS query (single PPP pause)
  instead of two back-to-back pauses; buttons are disabled while an action is running.
* Backend modem query now takes an immediate-busy lock (duplicate requests return
  `modem busy` instead of queuing restarts), waits for `AT` `OK` after stopping PPP, cleans
  up `chat` children, starts `pppd` with the existing chat script, and waits for both
  `ppp0` inet and default route before reporting success. A short cache (8 s AT / 10 s SMS)
  keeps rapid clicks from restarting a healthy PPP link; old pages calling `lteinfo` + `sms`
  only pause PPP once.
* `g416_lte` now stops existing PPP/chat *before* touching AT, fails fast on a live lock,
  overrides `restart` to the safe `start` path, and has a throttled USB reset fallback
  (`usbreset 2c7c:6004`) when AT remains unreachable (e.g. modem stuck in data mode).
* Data checks use `wget -4 --no-proxy` with four endpoints including direct
  `http://1.1.1.1/` as a DNS-independent fallback.
* Watchdog counts recovery attempts per incident with backoff (60 s → 1 h), and resets
  counters only after 10 minutes of stable data; recovery events are logged with attempt
  numbers and `[+uptime]` prefixes in `/mnt/data/logs/lte-events.log`.

### Hardware / kernel driver fixes

* RTL9607 thermal sensor sign extension (`sign_extend32(val, 18) >> 10`) so negative
  temperatures are not read as 255 °C and do not trip the 105 °C critical shutdown
  (OpenWrt PR #28240).
* `clk-rtl83xx`: clear `rtcl_ccu` after freeing it on early probe failure (OpenWrt PR #28239).

### Verified

* Built with `make -j12`; preflight `os-creation`: PASS + 5 known warnings; `unsquashfs`
  verified fixed package versions, LTE scripts, public Wi-Fi defaults/QRs, no private data.
* Live-tested on a G416 A1: single Refresh ~4 s / one restart, concurrent Refresh handled,
  Reconnect LTE ~7 s, kill-pppd auto-recovery ~36 s, USB reset recovery ~25 s, real
  AT-not-ready USB-reset recovery, CLI restart ~9 s, clean reboot persistence.
* Images in `releases/`: sysupgrade `9fff3ca2…`, stage1 initramfs `f9c62205…`
  (see `SHA256SUMS`).

## v1.1 (public) — 2026-12-31

Stability, LTE recovery, boot speed and storage release. Same base as v1.0 (OpenWrt 6.18 /
Linux 6.18.71) with changes validated on a real G416 A1 across cold boots and flashes.

### LTE recovery and watchdog

* **New `g416-lte-watchdog` service** (`procd`-supervised): checks the `ppp0` link every 15 s and
  real HTTP connectivity every 60 s; recovers with throttled backoff (60 s → 1 h).
* **Layered recovery in `g416_lte`**: soft PDP redial (`AT+CGACT=0,1`) → radio cycle
  (`AT+CFUN=0/1`, 5 min throttle) → full modem reset (`AT+CFUN=1,1`, 10 min throttle); captures
  a fail snapshot (AT state + route + log tail) and keeps persistent event history in
  `/mnt/data/logs/lte-events.log`.
* **Boot no longer waits for LTE**: init is released early (`boot fast path`) and dial runs in
  the background; data was up ~10 s after start in testing.
* **Fixed AT/data checks**: `sms_tool -D` for `OK`, HTTP 204/200 checks instead of unsupported
  `wget -t`; modem AT cache is written with a sleep after `pppd` stops so `?lteinfo` reliably
  returns CSQ/CEREG/CGDCONT.
* **WebUI Mobile/SIM refresh** now re-dials `pppd` directly (no unnecessary modem reset).
* **Monotonic AT cache age**: `ts` is uptime-based and event lines carry `[+uptime]`, so the
  boot-time clock (before NTP) no longer reports a bogus ~50-day cache age.

### Boot, storage and logs

* **Faster boot**: preinit failsafe wait 4 s → 2 s; `rtw89` loads `rtw8852a_fw.bin` directly
  (~6.5 s earlier firmware load); kernel built with `-mtune=interaptiv`.
* **`/mnt/data` auto-mount baked**: `/etc/config/fstab` mounts `ubi_data` (`/dev/ubi0_3`, 44 MiB
  volume / 39 MiB usable) on every boot, including after `sysupgrade -n` and factory reset.
  Logs, LTE state, backups and generated QRs survive updates.
* **Log hygiene**: `cronloglevel=7`; `plex.direct` DNS-rebind allowlist; persistent rotating
  `messages.log` (4 × 256 KB) plus `lte-events.log`.

### Wi-Fi and networking

* `rtw89` patches 005/100/102/103/106/133/141 and mac80211 614/616 built in.
* `rtl8192fe` (2.4 GHz) cold-start hardware-ready guards improve boot reliability.
* **Hardened tinyproxy defaults** (still disabled by default): `Via`/`X-Tinyproxy` header
  stripping, explicit anonymous-header allowlist, LAN + tailnet allowlist.
* **Opt-in `g416-net-tune`** helper (IRQ affinity / RPS tuning) is installed but not enabled.
* CPUFreq clock ops are staged in DTS but **not enabled**; no frequency scaling in this release.

### CLI and documentation

* `g416-cli-menu` gained Tailscale setup (auth key, exit node, login-URL QR), hardened tinyproxy
  egress setup/status, LTE event/fail-snapshot viewer; nothing is enabled automatically and no
  key/state is baked into the image.
* Documented the **`firstboot -y` quirk**: it removes `/overlay/work` while overlayfs is mounted,
  so `/etc` writes (root password, SSH host keys) fail until the next boot. Always reboot after
  `firstboot -y`.
* Public image unchanged in privacy scope: public Wi-Fi defaults `G416-2G`/`G416-5G`
  (`g416router`), root `g416admin`, public QRs only; no owner credentials, MACs, serials or
  Tailscale keys.

### Verified

* Preflight `os-creation`: PASS + 5 known warnings. Live-verified on a G416 A1: LTE/NAT/DNS,
  both Wi-Fi radios, WebUI/CGI, watchdog `data=ok`, `/mnt/data` mounted after flash, clean boot.
* Images in `releases/`: sysupgrade `e01b2f58…`, stage1 initramfs `cbf62fb7…` (see `SHA256SUMS`).

## v1.0 (public) — 2026-12-27

First public release. Several internal iterations came before it (working LTE + LAN router,
1.x LAN default, LED/GPIO map, project dashboard, Mobile/SIM page, LuCI/UnTangled, CLI menu,
log archiving, LTE cold-boot recovery hardening) — the result is a finished, well-cooked image.

Highlights:

* **OpenWrt 6.18 (kernel 6.18.71)** on RTL9607C / RTL8198D with custom DSA/ethernet, USB,
  LTE and LED glue; boots from NAND Bank 0, OEM Bank 1 and U-Boot are never written.
* **LTE out of the box** — Quectel EG060V-EAAA Cat 6; APN auto-detected from the SIM's MCC/MNC
  (641-entry table extracted from D-Link's GPL `auto_apn`, fallback `internet`, manual override on `/lte.html`);
  forces the SIM's home PLMN (`AT+COPS=1,2,<mccmnc>` from IMSI, automatic fallback) so a Play SIM
  doesn't camp on Orange roaming; automatic boot recovery re-registers the modem
  (`AT+CFUN=1,1` + `AT+COPS=0,0`) when it latches a roaming operator with no data.
* **Wi-Fi on by default** — 2.4 GHz (`G416-2G`) + 5 GHz (`G416-5G`), WPA2-PSK password
  `g416router` (change it in LuCI → Network → Wireless immediately after first boot).
* **Router defaults** — LAN `192.168.1.1/24`, DHCP + DNS on, firewall4 NAT onto LTE.
* **Web UI** — `/g416.html` live project dashboard, `/lte.html` Mobile/SIM page, `/ledmap.html`
  LED map, LuCI Proton2025 (`/cgi-bin/luci`), UnTangled (`/untangled/`).
* **Extras** — Adblock with local blocklist, Tailscale, ZeroTier, tinyproxy (disabled by default),
  ttyd, nlbwmon, btop, tmux, qrencode, `g416-cli-menu` guided CLI, `g416-log-archive` persistent
  rotating logs on `/mnt/data`.
* **Sanitized public image** — no owner MAC/Wi-Fi secrets/serials; placeholder-free: public Wi-Fi
  defaults + QR codes match the documented credentials. (Mac address usage removed from network
  config so each unit uses its own hardware MAC.)
* **Safe updates** — UBI-only Bank-0 install with sha256 readback; serial rollback
  `setenv sw_commit 1; saveenv; reset`.
* Default credentials: `root` / `g416admin` (SSH & LuCI, change with `passwd`), Wi-Fi `G416-2G` /
  `G416-5G` / `g416router` (change in LuCI → Network → Wireless).
* Public v1.0 files in `releases/`: sysupgrade image `49e0af6b…` plus stage1 RAM-boot
  initramfs (`22431ee6…`) needed to install from stock; SHA256SUMS for both; newbie install guide
  `docs/install-from-stock.md` (4-pin UART header, 3.3 V USB-TTL, TFTP RAM boot, rollback).
* Security/CVE hygiene: current OpenWrt 6.18 / Linux 6.18.71 verified against signed upstream hash,
  695-patch queue audited (8 obsolete removed, 13 rebased), userland CVE review (see
  `research/KERNEL_6.18.71_AUDIT.md`).

Known limitations: IPv4-only LTE (no IPv6 default route), small overlay (use `/mnt/data`),
root password defaults to `g416admin` (change with `passwd`), cold-boot LTE recovery tolerates up to
~1–2 minutes before data flows.
