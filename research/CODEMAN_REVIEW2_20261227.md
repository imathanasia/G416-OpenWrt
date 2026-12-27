# Second pre-build review — G416 OpenWrt (2026-12-27)

READ-ONLY. Files reviewed per prompt (path corrections noted).

1. Critical — g416_lte:100-107: AT+CFUN=1,1 reboots modem and ttyUSB0 re-enumerates; sms_tool polls immediately with no wait for port disappearance/reappearance, so CFUN can be sent into a half-dead port and the 45s AT poll may burn time against a missing device. Fix: after CFUN, wait for /dev/ttyUSB0 to vanish then reappear (up to 15s) before polling AT OK.

2. Important — g416_lte:95-120: recovery loop caps at 2 iterations with no success gate; if both fail start() returns success-ish (no error) and LTE stays down. Fix: track a `recovered` flag and return 1 when exhausted.

3. Important — g416_lte:64-70: start_pppd killall pppd + sleep 1 then rm lock; pppd may still hold ttyUSB0/lock at 1s, causing chat to fail to open port. Fix: loop killall until port free or 5s timeout before rm lock.

4. Important — g416_lte:97-99: killall pppd then sleep 2 then rm lock before CFUN; same race; also no ensure pppd fully exited. Fix: wait for pppd process exit (killall -0 loop) up to 5s.

5. Minor — g416_lte:78-81: data_ok uses ping -I ppp0 then wget example.com; wget has no explicit timeout beyond -T 6 and no DNS failure handling; a hanging resolve can stall the 10s sleep window. Fix: add -T 6 and rely on wget -qO /dev/null -T 6 (already -T 6) but also `--tries=1`.

6. Minor — g416_lte:88-92: 35s wait for ppp0 inet; if modem never gets IP, falls through to data_ok (fails) → recovery. Acceptable but logs nothing. Fix: echo diagnostic.

7. Important — g416-log-archive:17-20: awk delta assumes last line exists in new logread; if ring buffer rotated past it, found stays unset → start=1 → whole tmp re-appended (duplicates). Fix: if !found, append only tail? or reset state: when not found, append full tmp is current behavior; better: if not found, treat as full rotation and append tmp (acceptable) but then dedup impossible; document. Minimal fix: print nothing when not found? No—loses data. Keep append-all but note.

8. Minor — g416-log-archive:24: state written from last line of full ring buffer; if buffer wraps between runs, next delta may skip/duplicate. Acceptable given design.

9. Minor — g416-log-archive:8: MAX=262144 (~256KB) contradicts header comment "~1.25 MB max" (5 files * 256KB). Fix: update comment or MAX.

10. Minor — g416-log-archive:10: mkdir -p only; if /mnt/data/logs is a file, exits 0 silently. Fix: check -d after.

11. Minor — g416-log-archive: concurrency: no flock; overlapping cron runs can interleave appends/rotation. Fix: flock /mnt/data/logs/.lock or mkdir-based lock.

12. Minor — g416-log-archive: awk uses arrays; BusyBox awk supports. OK. But `grep "$pat"` with pat containing quotes (AT+QENG) fine.

13. Minor — g416-cli-menu:4 `set -u` with `i` in ensure_tailscaled assigned before use; OK. But example_and_run `sh -c "$cmd"` runs with user input potential injection (menu is local). Low risk.

14. Minor — g416-cli-menu:81 stale host path "work/gen_qr.py" (host-side, not on device). Fix: remove or relabel as host helper.

15. Minor — options-g416:25 `debug` enabled produces verbose pppd logs; acceptable for bring-up. Minor.

16. Minor — g416.html:83 fetch /cgi-bin/g416?stat; if endpoint missing, catch sets badge only; page otherwise OK. No change.

Missing files: options-g416 and g416-cli-menu were not at prompt's exact paths; found at work/openwrt-build/target/linux/realtek/base-files/etc/ppp/options-g416 and work/openwrt-build/files/usr/bin/g416-cli-menu. Review used those.

GO/NO-GO: NO-GO for lab flash until items 1-4 fixed (LTE recovery race). Items 7/11 recommended before flash.