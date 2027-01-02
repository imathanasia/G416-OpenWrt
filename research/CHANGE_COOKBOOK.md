# G416 change cookbook (public)

One edit → one place → one test → one bake. The full OpenWrt build tree, preflight/rollback
tooling and NAND dumps are kept outside this repository (only public staged files and the
resulting release images are published). Paths below are relative to a full local build tree
(`files/` is mirrored in `work/files/` here). Staged `files/` overrides the squashfs;
`files/etc/uci-defaults/*` set UCI at first boot. For a normal upgrade flash a release image;
this page is for building from source or hand-patching a running unit.

## What to change

| What to change | File(s) | Quick test | Undo |
|---|---|---|---|
| `/mnt/data` mount for logs/state/backups | `etc/config/fstab` (`ubi0_3` → `/mnt/data`, `fstype=ubifs`) | `mount \| grep /mnt/data`; `df -h /overlay /mnt/data`; survives `firstboot`/`sysupgrade -n` | restore prior `/etc/config/fstab`, `umount /mnt/data` |
| LTE dial / recovery / AT cache | `target/linux/realtek/base-files/etc/init.d/g416_lte` | `sh -n`; `/usr/bin/g416-lte-watchdog --check`; `tail /mnt/data/logs/lte-events.log`; `g416-cli-menu` → Diagnostics → LTE | restore prior script; disable watchdog |
| LTE watchdog + backoff | `usr/bin/g416-lte-watchdog`, `etc/init.d/g416_lte_watchdog`, `etc/uci-defaults/99-g416-lte-watchdog.sh` | `--check`; kill `pppd` on a test unit and watch recovery | `/etc/init.d/g416_lte_watchdog disable; stop` |
| WebUI Mobile/SIM refresh | `www/cgi-bin/g416` (`modem_query`), `www/lte.html` | `wget -qO- -T 25 http://127.0.0.1/cgi-bin/g416?lteinfo` | restore file |
| Live status / cache age | `www/cgi-bin/g416` (`?stat`), `www/g416.html` | `curl http://192.168.1.1/cgi-bin/g416?stat` | restore file |
| CLI menu | `usr/bin/g416-cli-menu` | `printf '1\nq\n' \| g416-cli-menu` (device only) | restore prior script |
| Dynamic Wi-Fi QR | `usr/bin/g416-wifi-qr` | `g416-wifi-qr` → `/mnt/data/qr-*.svg` + `/www` symlinks | remove symlinks/files |
| Hardened tinyproxy defaults | `etc/config/tinyproxy` (disabled by default) | `uci show tinyproxy` on device; enable only from CLI menu | restore `/rom/etc/config/tinyproxy` |
| uhttpd / LuCI dispatch | `etc/config/uhttpd` (keep `cgi_prefix /cgi-bin`, `ubus_prefix /ubus`, no `lua_prefix` for ucode LuCI) | `/cgi-bin/luci` → login page; `POST /ubus` → 200 | restore file + `/etc/init.d/uhttpd restart` |
| LED map page | `www/ledmap.html`, `www/cgi-bin/g416-led`, `www/luci-static/resources/view/g416_ledmap.js` | `/cgi-bin/g416-led?status` | restore file |
| Untangled | `www/untangled/`, `www/luci-static/resources/view/untangled.js`, `usr/share/luci/menu.d/luci-app-untangled.json` | `/untangled/` | restore files |
| Branding / defaults | `etc/uci-defaults/99-g416-branding.sh`, `99-g416-app-defaults.sh`, `etc/config/network`, `etc/config/wireless` | `uci show luci.main proton2025.settings` | revert UCI or restore `/rom/etc/config/*` |
| Log hygiene | `etc/uci-defaults/98-g416-log-hygiene.sh` (`cronloglevel=7`, `rebind_domain=plex.direct`) | `uci get system.@system[0].cronloglevel` | revert UCI |
| Log archiving | `usr/bin/g416-log-archive`, `etc/crontabs/root` (`*/5`), `usr/bin/g416-led-status` (`* * * * *`) | `tail /mnt/data/logs/messages.log` | remove cron entries |
| Optional IRQ/RPS tuning | `usr/bin/g416-net-tune` (manual/opt-in, not enabled) | `g416-net-tune --check` | do not run it |

## Build (maintainer recipe; full tree not included here)

```sh
cd work/openwrt-build
env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY make -j12 \
  > ../../work/build.log 2>&1
python3 ../safe_update_preflight/safe_update_preflight.py --mode os-creation \
  --image bin/targets/realtek/rtl960x/openwrt-realtek-rtl960x-dlink_g416_install-squashfs-sysupgrade.bin \
  --sha256sums bin/targets/realtek/rtl960x/sha256sums \
  --manifest ../../research/NAND_DUMP_MANIFEST_2026-12-24.json \
  --dump-dir ../nand_dump3 \
  --rollback-plan ../safe_update_preflight/rollback_plan.txt \
  --report ../safe_update_preflight/last_os_creation.json
```

Verify the built rootfs before publishing: `unsquashfs` the sysupgrade `root`, confirm the expected
config/scripts, public Wi-Fi defaults (`G416-2G`/`G416-5G`/`g416router`) and public QRs, and that no
APK/state/credentials/keys are present. Requires `util-linux`/`squashfs-tools`.

## Flash

LAN is `192.168.1.1/24`; keep it. On the router:
```sh
sysupgrade -n -v /tmp/fw.bin     # BusyBox has no nohup; expect disconnect and reboot
```
On boot, check `mount | grep /mnt/data`, `/usr/bin/g416-lte-watchdog --check`, and WebUI/`?stat`.
If old overlay files shadow the new image, `firstboot -y` can clear them — **but always `reboot -f`
immediately after `firstboot -y`**: while mounted, it removes `/overlay/work` and breaks overlayfs
copy-up (`/etc` writes fail, root password stays empty, dropbear has no host keys). The next boot
recreates `/overlay/work` and re-runs first-boot defaults (`g416admin` root hash, SSH keys).
Serial console `ttyS0`/USB-TTL works for recovery (send a newline to wake login).

Rollback: serial U-Boot `setenv sw_commit 1; saveenv; reset` (OEM Bank 1 untouched).

## Storage reality

- `rootfs_data` overlay: 3.3 MiB volume (~1.0 MB free) — UCI configs and small files only.
- `ubi_data`: 44.1 MiB volume (39 MiB usable, ~34 MB free) → `/mnt/data` via baked `/etc/config/fstab`;
  logs, LTE state, backups, generated QRs. Survives `sysupgrade -n` and factory reset.
- `ubi_r0` rootfs: 35.1 MiB squashfs (~5.3 MB headroom over the ~29.8 MB image); `ubi_k0` 10 MiB;
  `ubi_Config`/`ubi_mydlink`/`ubi_app` retained so the device's update guard accepts upgrades.
- Do not put bulk data in the overlay; use `/mnt/data` and symlinks.

## Known behavior notes (v1.1)

- LTE dials in the background after early init release; cold boot can take up to ~1–2 minutes if the
  modem latches a roaming operator. The watchdog checks every 15 s (link) / 60 s (HTTP) and retries
  with backoff 60 s → 1 h; `g416_lte` recovery is layered (PDP redial → radio cycle → full reset) and
  rate-limited. Event history is in `/mnt/data/logs/lte-events.log`.
- AT cache `/tmp/g416_modem.cache` `ts` is **uptime seconds**, not wall clock, so pre-NTP clock skew
  cannot produce a bogus cache age. `lte-events.log` lines carry `[+uptime]`.
- `modem_query` in the CGI pauses 1 s after stopping `pppd` before its AT batch, so CSQ/CEREG/CGDCONT
  are populated on the first try.
- LTE is IPv4-only (PPP `noipv6`); the odhcpd "No default route" warning is harmless.
- CPUFreq clock ops are staged but disabled; `g416-net-tune` is opt-in only.
- Never publish owner-specific WiFi credentials/QRs, MACs, serials, Tailscale keys/state, or
  `/mnt/data` contents.

## v1.2 package/security baseline (2027-01-02)

- Fixed package versions baked: procd `2026.12.14~e9c33ebe`, ustream-ssl/libustream
  `2026.12.16~56be6cb4`, iwinfo/libiwinfo `2026.12.16~fddb8642` (see CHANGELOG for
  advisories). rpcd/libubox/cgi-io/hostapd APuP/odhcpd hostname escaping already fixed in
  the earlier base.
- Kernel 6.18.71 remains the latest 6.18 longterm as of 2027-01-02. Two realtek driver fixes
  are carried in-tree: RTL9607 thermal sign extension (`sign_extend32(val, 18) >> 10`;
  negative °C must not trip the 105 °C critical shutdown) and `clk-rtl83xx` clearing
  `rtcl_ccu` after `kfree()` on early-probe failure.
