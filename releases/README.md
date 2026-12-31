# G416 A1 OpenWrt releases

## v1.1 (public) — 2026-12-31 — latest

- `openwrt-6.18.71-rtl960x-dlink_g416-a1-squashfs-sysupgrade-v1.1.bin` — 29,778,175 B, NAND install (Bank 0)
  (SHA-256 `e01b2f58c363af49f1de5b8c88e70ce30491db97d02f6bb988fda9d55f45de03`)
- `openwrt-6.18.71-rtl960x-dlink_g416-a1-initramfs-stage1-v1.1.bin` — 35,208,209 B, temporary RAM OS needed to install from stock
  (SHA-256 `cbf62fb7c06c709dab22949d58fca175ff53b0542d5edb0f25c6734d3ef04b60`)
- Full checksums for all files: `SHA256SUMS`.
- **Install from stock**: [`../docs/install-from-stock.md`](../docs/install-from-stock.md) (4-pin UART
  header, 3.3 V USB-TTL, TFTP RAM boot; the stock web UI cannot flash OpenWrt).
- **Highlights**: self-healing LTE watchdog + layered recovery with backoff, background LTE boot,
  faster boot (preinit failsafe 2 s, direct `rtw8852a_fw.bin` load, `-mtune=interaptiv`), rtw89 /
  rtl8192fe / mac80211 reliability patches, `/mnt/data` auto-mounted from baked fstab, log hygiene,
  hardened tinyproxy defaults (disabled by default), extended CLI menu, AT-cache and cache-age fixes.
  Details in [`../CHANGELOG.md`](../CHANGELOG.md).
- **Public defaults**: LAN `192.168.1.1/24`; Wi-Fi `G416-2G` / `G416-5G`, WPA2 password
  `g416router` (change after first boot); LTE APN `auto` by SIM MCC/MNC (fallback `internet`);
  root `g416admin` (change with `passwd`); WebUI `/g416.html`, `/lte.html`, `/ledmap.html`,
  `/cgi-bin/luci`, `/untangled/`.
- **Sanitized**: no owner MAC/Wi-Fi secrets/serials/Tailscale keys or state.
- **Verified**: preflight `os-creation` PASS + 5 known warnings; live-verified on a real G416 A1
  (LTE/NAT/DNS, both Wi-Fi radios, WebUI/CGI, watchdog `data=ok`, `/mnt/data` mounted after flash).
- **Note**: if you run `firstboot -y` on a live system, reboot before expecting `/etc` writes or
  SSH to work; see `../docs/limitations.md`.

## v1.0 (public) — 2026-12-27

- `openwrt-6.18.71-rtl960x-dlink_g416-a1-squashfs-sysupgrade-v1.0.bin` — 29,778,175 B
  (SHA-256 `49e0af6b857a5735acd7b09d0be2c87d03052f01dd0937435601497f116e3838`)
- `openwrt-6.18.71-rtl960x-dlink_g416-a1-initramfs-stage1-v1.0.bin` — 35,196,019 B
  (SHA-256 `22431ee6107d9f181359e64e4ca0e30f5f5ee59056595d074dfd2052c974d7e4`)
- Initial public release; kept here for reference and rollback.

## Common notes

- Flashing and rollback: [`../research/CHANGE_COOKBOOK.md`](../research/CHANGE_COOKBOOK.md) and
  [`../research/NAND_WRITE_PLAN.md`](../research/NAND_WRITE_PLAN.md); serial rollback
  `setenv sw_commit 1; saveenv; reset`.
- Never install a plain upstream OpenWrt image on this device — you would lose the LTE/LED/NAND glue
  and update path.
