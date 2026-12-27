# G416 A1 OpenWrt v1.0 (public)

- Images: `openwrt-6.18.71-rtl960x-dlink_g416-a1-squashfs-sysupgrade-v1.0.bin` (29,778,175 B, NAND install)
  and `openwrt-6.18.71-rtl960x-dlink_g416-a1-initramfs-stage1-v1.0.bin` (temporary RAM OS needed to install from stock)
- SHA-256: see `SHA256SUMS`
- **Install from stock**: `../../docs/install-from-stock.md` (4-pin UART header, 3.3 V USB-TTL, TFTP RAM boot; stock web UI cannot flash OpenWrt)
- Public defaults: LAN `192.168.1.1/24`; Wi-Fi `G416-2G` / `G416-5G`, WPA2 password `g416router` (change after first boot); LTE APN `auto` by SIM MCC/MNC (fallback `internet`); root `g416admin`; WebUI `/g416.html`, `/lte.html`, `/ledmap.html`, `/cgi-bin/luci`, `/untangled/`.
- Sanitized: no owner MAC/Wi-Fi secrets/serials.
- Flashing and rollback: see `../../research/CHANGE_COOKBOOK.md`, `../../research/NAND_WRITE_PLAN.md`; rollback serial `setenv sw_commit 1; saveenv; reset`.
- Verified built with preflight `os-creation` PASS + warnings. Lab flash/cold-boot validation still pending.
