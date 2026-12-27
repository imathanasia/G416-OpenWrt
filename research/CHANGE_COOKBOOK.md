# G416 change cookbook

One edit → one place → one test → one bake. All paths are relative to
`/root/projects/g416-firmware/work/openwrt-build/files/` unless noted.
Staged `files/` overrides the squashfs; `files/etc/uci-defaults/99-g416-branding.sh`
sets UCI at first boot; `/tmp/sysupgrade.tgz` on the router can override
`etc/config/network` for the lab link during `-n` flash.

LAN is permanently 192.168.1.1/24; lab access from pve via `enx00e04c682d12` `192.168.1.2/32` + host route `192.168.1.1/32`.
Preview: `http://<tailnet-ip>:8091` (WebUI), `http://<tailnet-ip>:7681` (ttyd).
Baked LAN default is `192.168.1.1/24` (D664) — do NOT add `192.168.1.2/24`
to the pve USB LAN; `192.168.1.1` is the home gateway on `vmbr0`.

| What to change | File(s) to edit | Quick test (live, no rebuild) | Undo |
|---|---|---|---|
| CLI menu items / examples / Tailscale QR | `usr/bin/g416-cli-menu` | `printf '2\n2\ny\nb\nq\n' \| g416-cli-menu`; QR option 3 writes `/mnt/data/qr-tailscale-login.svg` | restore prior script from build backup |
| Dynamic WiFi QR | `usr/bin/g416-wifi-qr` | `g416-wifi-qr` → `/mnt/data/qr-G416-*.svg` + `/www` symlinks | per-file symlink removal |
| Static project WebUI / branding / warning | `www/g416.html` | `curl http://<tailnet-ip>:8091/g416.html` | keep a copy before edit |
| LED map page / diagnostic text | `www/ledmap.html`, `www/cgi-bin/g416-led`, `/etc/g416-ledmap.notes` (user data, overlay) | `/cgi-bin/g416-led?status` | restore file |
| LuCI LED view | `www/luci-static/resources/view/g416_ledmap.js` | LuCI Services → G416 LED / GPIO map | restore file |
| Untangled iframe view | `www/luci-static/resources/view/untangled.js`, `usr/share/luci/menu.d/luci-app-untangled.json` | LuCI Services → UnTangled | restore file |
| Untangled branding / repo link | `www/untangled/index.html`, `www/untangled/assets/index-*.js` (literal text substitutions only) | `curl .../untangled/`; login with `root` / blank | restore file |
| uhttpd CGI / ubus / LuCI dispatch | `etc/config/uhttpd` (keep `cgi_prefix /cgi-bin`, `ubus_prefix /ubus`, NO `lua_prefix` — LuCI is ucode) | `curl -X POST .../ubus` login → 200; `/cgi-bin/luci` → 403 login page | restore file + `/etc/init.d/uhttpd restart` |
| Login/theme branding, LAN default, services | `etc/uci-defaults/99-g416-branding.sh`, `etc/config/network`, `etc/config/wireless` | `uci show luci.main proton2025.settings` | revert UCI or restore `/rom/etc/config/*` |
| MOTD (3 banners → 2) | `etc/profile.d/00-passwordless-root.sh.hush` (empty marker disables the warning; keep `/etc/banner` + `10-g416-motd.sh` Tux) | login via ttyd | remove `.hush` |
| Firmware packages (qrencode, tailscale, etc.) | `work/openwrt-build/.config` (`CONFIG_PACKAGE_libqrencode=y`, `CONFIG_PACKAGE_qrencode=y` required together) | `make -j12`, check `.manifest` | `.config.bak-*` |

## Bake & flash (only when needed)

```sh
cd /root/projects/g416-firmware/work/openwrt-build
env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY make -j12 \
  > /root/projects/g416-firmware/work/<name>-build.log 2>&1
python3 ../safe_update_preflight/safe_update_preflight.py --mode os-creation \
  --image bin/targets/realtek/rtl960x/openwrt-realtek-rtl960x-dlink_g416_install-squashfs-sysupgrade.bin \
  --sha256sums bin/targets/realtek/rtl960x/sha256sums \
  --manifest ../../research/NAND_DUMP_MANIFEST_2026-12-24.json \
  --dump-dir ../nand_dump3 \
  --rollback-plan ../safe_update_preflight/rollback_plan.txt \
  --report ../safe_update_preflight/last_os_creation.json
```

Flash over pve USB LAN (`192.168.1.2/32` → `192.168.1.1/32`), keeping LAN 1.x; no 4.x override
while baking everything else:

```sh
# on router: tar -czf /tmp/sysupgrade.tgz -C / etc/config/network etc/g416-ledmap.notes
sysupgrade -n -v /tmp/fw.bin          # BusyBox has no nohup; run directly, expect disconnect
```

First post-boot step: `wifi down; iw dev` (must be empty). If Orange PPP has no data,
`g416_lte restart` re-registers Play. Rollback: serial `setenv sw_commit 1; saveenv; reset`.

## Storage reality
- `ubi0_0` overlay 3.3 MiB (1.0M free), `ubi0_3` `/mnt/data` 44.1 MiB (35.8M free),
  12 LEBs (1.4 MiB) free UBI pool, squashfs `ubi_r0` 35.1 MiB (~5.3 MiB headroom
  over the 29.8 MiB image). Keep bulk data on `/mnt/data` + symlinks; do not pull
  `ubi_app` into overlay. See `research/NAND_USAGE_EVALUATION.md`.

Power plug (Tasmota): store the plug address privately; DHCP reservations can change.

Modem AT recovery (stock `3g-modemchk-restart` equivalent): `insmod /root/projects/g416-firmware/work/mdm_pwr/mdm_pwr.ko hold=8000` (GPIO 60 = chip1 bit28 low 8s → high, kernel hog owns it). Never keep important artifacts in `/tmp` on rea — wiped every boot by `/usr/lib/tmpfiles.d/tmp.conf:11` (`D /tmp 1777 root root -`); keep them under `/root/projects`.

## Private WiFi settings (2026-12-26)
Present WiFi config (SSIDs/keys) and QR PNGs are stored in `private/` (mode 700/600), NOT in the build tree.
Staged tree uses placeholders `G416-PLACEHOLDER` / `CHANGE_ME_WIFI_KEY` and has no `files/www/qr*.png`.
For a private default build, copy from `private/` into the build tree before `make` (see `private/README.md`);
never publish `private/` or those files.


## Handling rule (2026-12-26)
- Never print secrets (WiFi keys, passwords, session tokens) in commands or output. Inspect masked; store real values only in `private/` (mode 700/600).
- After every change update `research/WORKLOG.md`, `research/DECISIONS.md`, `research/HISTORY_INDEX.md`, and `RESUME_LATEST.md`.
