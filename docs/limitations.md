# Known quirks and limitations (G416 A1, OpenWrt 6.18 build)

* **Cold-boot LTE camp-on.** Some boots let the modem latch a roaming operator first (e.g. Orange
  260,03 on a Play SIM). `g416_lte` then sees an IP with no data and re-registers (`AT+CFUN=1,1`,
  `AT+COPS=0,0`, redial) — up to ~1–2 minutes after boot. A healthy link is never disturbed.
  The recovery path was verified across multiple boots; it still needs one controlled cold-boot validation on
  the next lab flash.
* **Public default Wi-Fi credentials** are `G416-2G` / `G416-5G` with WPA2 password `g416router`.
  Change them in LuCI → Network → Wireless immediately after first boot. Private builds may ship
  their owner's SSID/key instead.
* **LTE is IPv4-only** (`noipv6` on PPP). LAN IPv4 routing works; no IPv6 default route (odhcpd logs a
  harmless "No default route present" warning).
* **Small overlay.** `rootfs_data` is 3.3 MB (≈870 KB free). Put bulk data/config/backups on
  `/mnt/data` (39 MB, ≈36 MB free) via symlinks; do not pull `ubi_app` into the overlay.
* **QR images.** Public build ships QR PNGs matching the default SSIDs/key above. Private
  Wi-Fi config/QRS live only in `private/` (never published).
* **Default root password** is `g416admin` (SSH/LuCI); change it with `passwd` on first boot.
* **`rtw89` firmware warning.** `rtw8852a_fw-1.bin` is not shipped; the driver falls back to
  `rtw8852a_fw.bin` and Wi-Fi works on both bands.
* **No attended sysupgrade.** Flash a new image from this repository instead; do not install a plain
  OpenWrt image (it would drop the custom LTE/LED/NAND glue).
* **Minor log noise.** `g416-led-status` cron runs every minute (BusyBox crond logs a `cron.err`
  line); dnsmasq warns on `*.plex.direct` DNS-rebind; both harmless.
* **No physical/Wi-Fi hardware changes in the README screenshots.** Screenshots were captured from
  the live unit with IPs, IDs and Wi-Fi QRs hidden.

Technical details and history: [`research/`](../research/) — `DECISIONS.md`, `WORKLOG.md`,
`CHANGE_COOKBOOK.md`, `NAND_WRITE_PLAN.md`, `NAND_USAGE_EVALUATION.md`, `CODEMAN_REVIEW2_20261227.md`.
