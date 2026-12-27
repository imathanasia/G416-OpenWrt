# Second pre-build review (2026-12-27) — G416 OpenWrt

READ-ONLY. Do NOT edit anything. Do NOT touch the live router or network. Only read the exact files below and write your report to
`/root/projects/g416-firmware/research/CODEMAN_REVIEW2_20261227.md`.
Do NOT search the build_dir tree; read ONLY these paths:

- `work/openwrt-build/target/linux/realtek/base-files/etc/init.d/g416_lte`
- `work/openwrt-build/files/usr/bin/g416-log-archive`
- `work/openwrt-build/files/etc/crontabs/root`
- `work/openwrt-build/files/etc/ppp/options-g416`
- `work/openwrt-build/files/usr/bin/g416-cli-menu`
- `work/openwrt-build/files/www/g416.html`

Context: G416 A1, RTL9607C, Quectel EG060V-EAAA A20 on USB 2c7c:6004, OpenWrt 6.18.71, LAN 192.168.1.1/24, BusyBox ash.
Known issue: cold boots sometimes camp on Orange 260,03 (Play SIM 260,06) → ppp0 gets an IP but no data. `g416_lte start()` must recover automatically.
Latest g416_lte logic: wait AT OK up to 40s → `AT+COPS=0,0` → AT cache → start_pppd → wait ppp0 inet up to 35s → sleep 10 → while data_ok fails (max 2): stop pppd, sleep 2, free lock, `AT+CFUN=1,1`, poll AT OK up to 45s, `AT+COPS=0,0`, sleep 2, start_pppd, wait inet 30s, sleep 10.
`data_ok` = ping -I ppp0 -c 5 -W 2 1.1.1.1 ≥4 replies AND `wget http://example.com`.

Check and report concrete bugs only:
1. g416_lte recovery ordering/waits/races (AT port busy, ttyUSB0 re-enumeration during CFUN, looping/hanging, false data_ok, start_pppd lock, killall timing).
2. g416-log-archive: awk delta logic, rotation, busybox awk compatibility, state file, concurrency, permissions.
3. Any shell portability bugs under BusyBox ash; stale text in files.

Output: numbered findings with severity Critical/Important/Minor, exact file:line, what's wrong, one-line fix; end with GO/NO-GO for lab flash. Keep under 80 lines.
