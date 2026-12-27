#!/usr/bin/env bash
# G416 CLI menu: submenus with example pre-launch commands for built-in apps.
# Pure display/menu helper; does not itself modify the device or tailnet.

BASE="$(cd "$(dirname "$0")/.." && pwd)"
QR_HELPER="$(dirname "$0")/gen_qr.py"

pause() {
  read -r -p "Press Enter to continue..." _
}

show_examples() {
  # $1 = title, remaining args = lines to print
  echo
  echo "---- $1 ----"
  shift
  for line in "$@"; do
    echo "  $line"
  done
  echo
  pause
}

diagnostics_menu() {
  while true; do
    echo
    echo "=== Diagnostics ==="
    echo "1) Device read-only diag (diag.sh)"
    echo "2) LTE / AT diagnostics"
    echo "3) Service / log checks"
    echo "b) Back"
    read -r -p "Select: " ans
    case "$ans" in
      1) show_examples "Read-only device diagnostics (example commands)" \
        "On the G416 (RO shell):  sh /tmp/diag.sh" \
        "From this host over serial/console:  work/uart_watch_g416.sh" \
        "Collect output:  scp root@<g416-ip>:/tmp/diag.log ." ;;
      2) show_examples "LTE / AT diagnostics (example commands)" \
        "Host-side AT read:  python3 work/at_probe.py" \
        "LTE data check:  python3 work/lte_data.py" \
        "Signal check:  work/lte_verify.py" ;;
      3) show_examples "Service / log checks (example commands)" \
        "On device:  logread -e lte" \
        "On device:  /etc/init.d/network status" \
        "On device:  ubus list | grep -E 'network|system'" ;;
      b|B) return ;;
      q|Q) exit 0 ;;
      *) echo "Unknown option" ;;
    esac
  done
}

tailscale_menu() {
  while true; do
    echo
    echo "=== Tailscale ==="
    echo "1) Authentication (tailscale up) - show login URL"
    echo "2) Show status / IP"
    echo "3) Wrap login URL in QR code (PNG)"
    echo "b) Back"
    read -r -p "Select: " ans
    case "$ans" in
      1) show_examples "Tailscale login (example commands)" \
        "Run on host/device:  tailscale up" \
        "It prints a https://login.tailscale.com/... URL." \
        "Copy that URL into option 3 here to create a QR PNG." ;;
      2) show_examples "Tailscale status (example commands)" \
        "tailscale status" \
        "tailscale ip -4" \
        "tailscale netcheck" ;;
      3)
        echo
        read -r -p "Paste Tailscale login URL: " ts_url
        if [ -z "$ts_url" ]; then
          echo "No URL entered."
          pause
          continue
        fi
        if [ -f "$QR_HELPER" ]; then
          python3 "$QR_HELPER" "$ts_url" --out "$BASE/work/tailscale_login_qr.png"
          echo "QR written to: $BASE/work/tailscale_login_qr.png"
        else
          echo "QR helper missing: $QR_HELPER"
        fi
        pause ;;
      b|B) return ;;
      q|Q) exit 0 ;;
      *) echo "Unknown option" ;;
    esac
  done
}

uart_menu() {
  while true; do
    echo
    echo "=== UART / serial ==="
    echo "1) UART watcher"
    echo "2) Catch U-Boot (OpenWrt RAM boot)"
    echo "3) Serial RF-safe wrapper"
    echo "b) Back"
    read -r -p "Select: " ans
    case "$ans" in
      1) show_examples "UART watcher (example commands)" \
        "work/uart_watch_g416.sh" \
        "tail -f /home/agent/g416-uart/*.log" ;;
      2) show_examples "Catch U-Boot / RAM boot (example commands)" \
        "work/catch_openwrt.sh" \
        "work/catch_openwrt_strict.sh" \
        "work/ram_boot_openwrt.py" ;;
      3) show_examples "RF-safe serial wrapper (example commands)" \
        "python3 work/serial/g416_openwrt_serial_rf_safe.py" \
        "Keep wifi down / LTE down / SIM removed for RF safety." ;;
      b|B) return ;;
      q|Q) exit 0 ;;
      *) echo "Unknown option" ;;
    esac
  done
}

led_menu() {
  while true; do
    echo
    echo "=== LED map ==="
    echo "1) LED map server"
    echo "2) LED probe"
    echo "b) Back"
    read -r -p "Select: " ans
    case "$ans" in
      1) show_examples "LED map server (example commands)" \
        "work/launch_led_map.sh" \
        "python3 work/led_map_server.py" ;;
      2) show_examples "LED probe (example commands)" \
        "python3 work/probe_leds.py" \
        "python3 work/led_driver_live.py" ;;
      b|B) return ;;
      q|Q) exit 0 ;;
      *) echo "Unknown option" ;;
    esac
  done
}

nand_menu() {
  while true; do
    echo
    echo "=== NAND / flash info ==="
    echo "1) NAND dump helper examples"
    echo "2) NAND manifest / audit info"
    echo "b) Back"
    read -r -p "Select: " ans
    case "$ans" in
      1) show_examples "NAND dump (example commands)" \
        "python3 work/nand_full_dump3.py" \
        "python3 work/nand_probe.py" \
        "See research/NAND_WRITE_PLAN.md for write policy." ;;
      2) show_examples "NAND audit (example commands)" \
        "ls research/NAND_DUMP_MANIFEST_2026-12-24.json" \
        "python3 -m json.tool research/NAND_DUMP_MANIFEST_2026-12-24.json" ;;
      b|B) return ;;
      q|Q) exit 0 ;;
      *) echo "Unknown option" ;;
    esac
  done
}

while true; do
  echo
  echo "===== G416 CLI MENU ====="
  echo "1) Diagnostics"
  echo "2) Tailscale (login URL + QR)"
  echo "3) UART / serial capture"
  echo "4) LED map"
  echo "5) NAND / flash info"
  echo "q) Quit"
  read -r -p "Select: " ans
  case "$ans" in
    1) diagnostics_menu ;;
    2) tailscale_menu ;;
    3) uart_menu ;;
    4) led_menu ;;
    5) nand_menu ;;
    q|Q) exit 0 ;;
    *) echo "Unknown option" ;;
  esac
done
