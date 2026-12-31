# Known quirks and limitations (G416 A1, OpenWrt 6.18 build)

* **Cold-boot LTE camp-on.** Some boots let the modem latch a roaming operator first (e.g. Orange
  260,03 on a Play SIM). `g416_lte` uses HTTP connectivity checks and a layered recovery (PDP
  redial `AT+CGACT=0,1` → radio cycle `AT+CFUN=0/1` → full reset `AT+CFUN=1,1`) with throttling,
  while the `g416-lte-watchdog` service keeps checking link + data and retries with backoff.
  LTE can take up to ~1–2 minutes after a cold boot; a healthy link is never disturbed.
* **Public default Wi-Fi credentials** are `G416-2G` / `G416-5G` with WPA2 password `g416router`.
  Change them in LuCI → Network → Wireless immediately after first boot. Custom builds can bake
  their own SSID/key; never publish those credentials.
* **LTE is IPv4-only** (`noipv6` on PPP). LAN IPv4 routing works; no IPv6 default route (odhcpd logs a
  harmless "No default route present" warning).
* **Small overlay.** `rootfs_data` is 3.3 MB (~1 MB free). Bulk data/config/logs belong on
  `/mnt/data` (44 MiB `ubi_data` volume, ~34 MB free), which `/etc/config/fstab` auto-mounts on
  every boot and which survives `sysupgrade -n` and factory reset. Do not pull `ubi_app` into the overlay.
* **`firstboot -y` quirk.** Running `firstboot -y` on a live system removes `/overlay/work` while
  overlayfs is mounted, so `/etc` writes fail (root password, SSH host keys, config commits) until
  the next boot. After `firstboot -y`, always reboot: preinit recreates `/overlay/work` and
  first-boot scripts regenerate SSH keys and defaults.
* **QR images.** Public build ships QR PNGs matching the default SSIDs/key above. Custom Wi-Fi
  credentials/QRs are never part of the public image.
* **Default root password** is `g416admin` (SSH/LuCI); change it with `passwd` on first boot.
* **`rtw89` firmware warning.** `rtw8852a_fw-1.bin` is not shipped; if the optional firmware probe
  logs a miss the driver falls back to `rtw8852a_fw.bin` and Wi-Fi works on both bands.
* **No attended sysupgrade.** Flash a new image from this repository instead; do not install a plain
  OpenWrt image (it would drop the custom LTE/LED/NAND glue).
* **Minor log noise.** `g416-led-status` cron runs every minute (BusyBox crond logs a `cron.err`
  line); `S19g416_modem_power` logs a harmless GPIO572 busy line at boot; odhcpd logs the IPv4-only
  RA warning. All harmless.
* **Screenshots.** Captured from a live unit with IPs, IDs and Wi-Fi QRs redacted.

Technical details: [`research/`](../research/) — `KERNEL_6.18.71_AUDIT.md`,
`CHANGE_COOKBOOK.md`, `NAND_WRITE_PLAN.md`, `README.md`.
