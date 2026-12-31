# Installing v1.1 from D-Link stock firmware (G416 A1)

**Short answer: you cannot flash the `.bin` through the stock D-Link web UI.**
The stock firmware only accepts vendor-signed images, so the normal "Upload Firmware"
page refuses OpenWrt. Installation needs a **serial console** and a **TFTP transfer**
to RAM, then a NAND install from that temporary RAM OS. OEM Bank 1 and U-Boot stay
untouched, so there is a rollback path.

If you are not comfortable soldering a 4-pin header and using a USB-TTL adapter,
ask someone who is — a wrong voltage or swapped wire can permanently damage the board.

**Before you start — 5-point checklist**
1. Both v1.1 files downloaded and SHA-256 checked against `SHA256SUMS`.
2. USB-TTL set to **3.3 V** and **115200 8N1** (never 5 V on the header).
3. TX/RX crossed, GND common, VCC left unconnected unless confirmed 3.3 V.
4. A working TFTP server on `192.168.1.x` with the stage1 initramfs file ready.
5. A serial console window open **before** powering on, so you can stop U-Boot.

## What you need

* The G416 A1, powered off before soldering.
* A **3.3 V TTL USB-UART adapter** (CH340 / CP2102 / FTDI — **3.3 V only, never 5 V**).
  Set it to 115200 8N1.
* A 4-pin header (2.54 mm) soldered to the internal **J2** UART pads, in silkscreen order
  **GND, TX, RX, VCC (3.3 V)**. Cross-connect: adapter TX → board RX, adapter RX → board TX,
  GND → GND.

![J2 UART header on the G416 board](../images/uart-header-crop.jpg)

![USB-TTL to J2 wiring](../images/uart-wiring.svg)
  Do **not** feed 5 V into VCC; VCC can usually be left unconnected if the board is powered by its own supply.
* A PC with a TFTP server (e.g. `tftpd-hpa` on Linux, or Tftpd64 on Windows) on `192.168.1.x`,
  and both v1.1 files from `releases/`:
  * `openwrt-6.18.71-rtl960x-dlink_g416-a1-initramfs-stage1-v1.1.bin` (temporary RAM OS)
  * `openwrt-6.18.71-rtl960x-dlink_g416-a1-squashfs-sysupgrade-v1.1.bin` (the real image)
  * verify both against `SHA256SUMS` before starting.

## The process (overview)

1. Connect the USB-TTL adapter, open a serial terminal at 115200 8N1, and power on.
   Interrupt U-Boot when prompted to reach `9607C/9603C#`.
2. From U-Boot, load the **stage1 initramfs** into RAM over TFTP and boot it:
   ```
   tftp 0x82400000 <stage1-initramfs.bin>
   bootm 0x82400000
   ```
   This runs OpenWrt entirely in RAM — **NAND is not written yet**. If anything goes wrong
   here, just power-cycle; the stock firmware is still intact.
3. Once the RAM OS shell is up, transfer the **sysupgrade `.bin`** to `/tmp/` on the router
   (TFTP from the RAM OS or via a temporary Ethernet interface) and verify its SHA-256.
4. Run `sysupgrade -n -F /tmp/<sysupgrade-v1.1.bin>`.
   The device's `/lib/upgrade/g416.sh` writes **only Bank 0** (`ubi_k0` kernel, `ubi_r0` rootfs,
   `rootfs_data` overlay) with SHA-256 readback, and sets `sw_tryactive=0` for a trial boot.
   It never writes U-Boot or OEM Bank 1.
5. Reboot. U-Boot trial-boots Bank 0. Let it finish, confirm it comes up with LAN
   `192.168.1.1`, Wi-Fi `G416-2G`/`G416-5G`, and LTE; the commit service writes `sw_commit=0`.
   Once committed, future boots stay on OpenWrt.
6. Log in at `http://192.168.1.1/` or `ssh root@192.168.1.1` with `g416admin`, then change the
   root password (`passwd`) and the Wi-Fi password (LuCI → Network → Wireless). LTE runs in the
   background at boot and can take a minute on a fresh SIM; the watchdog handles recovery.

   If you ever reset configuration with `firstboot -y` while the router is running, **reboot before
   expecting `/etc` writes or SSH to work**: `firstboot -y` removes `/overlay/work` from the live
   overlay mount; the next boot recreates it and regenerates SSH host keys and first-boot defaults.

## What can bite, and how to handle it

| Risk | What happens | What to do |
|---|---|---|
| **5 V on UART or TX/RX swapped** | No serial output, or hardware damage | Double-check 3.3 V and cross TX/RX before powering on |
| **Wrong TFTP address / bad file** | `bootm` fails, no RAM OS | Nothing was written to NAND — re-check file, server, address `0x82400000`, retry |
| **Power loss during step 4** | Bank 0 write interrupted | Trial selector was not committed; power-cycle and U-Boot boots OEM Bank 1 — re-run step 2–4 |
| **Trial boot fails / no LTE or Wi-Fi** | OpenWrt Bank 0 not committed | Do **not** commit; power-cycle and U-Boot's `boot_by_tryactive` falls back to OEM Bank 1 |
| **Want to go back to stock later** | — | From serial U-Boot: `setenv sw_commit 1; saveenv; reset` boots OEM Bank 1 |
| **Forgotten default credentials** | — | SSH/LuCI `root` / `g416admin`; Wi-Fi `g416router` — change both immediately |
| **Flashing a plain upstream OpenWrt image** | Loses LTE/LED/NAND glue | Only flash images from this repository's Releases |

Full low-level notes (U-Boot environment, NAND volumes, watchdog quirk, rollback details)
are in `research/NAND_WRITE_PLAN.md` and
`research/CHANGE_COOKBOOK.md`.
