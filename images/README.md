# Screenshots and artwork (G416)

Files here are linked from the main `README.md`. Keep filenames stable.

## Artwork (hand-crafted, stays in the repo)

| File | Purpose |
|---|---|
| `logo-g416.svg` | Hero image at the top of the README (dark theme, G416 router + LTE bars + SIM) |
| `badges/*.svg` | Shields-style badges: OpenWrt, kernel, SoC, Wi-Fi, LTE, RAM, flash |
| `uart-header-crop.jpg`, `uart-wiring.svg` | Annotated J2 UART header location and 3.3 V USB-TTL wiring diagram for `docs/install-from-stock.md` (cropped from owner's PCB photo; no IMEI/serial/sticker visible) |

## Live captures (2026-12-27, headless Chromium on rea)

Captured from the running unit at `http://192.168.1.1` (production gateway). Personal data was hidden
before saving:

- `g416-page.png` — `/g416.html` project dashboard (Wi-Fi join QR section hidden — QR codes encode the
  private Wi-Fi key)
- `g416-lte.png` — `/lte.html` Mobile / SIM page (IP, SMS list and live AT detail block hidden)
- `g416-ledmap.png` — `/ledmap.html` LED / GPIO map
- `luci-login.png` — LuCI login (Proton2025 theme, branded "D-Link G416")
- `luci-overview.png` — LuCI Status → Overview after login (IPs/long IDs masked as `<ip>`/`<id>`)
- `untangled-login.png` — UnTangled companion UI login

Re-capture recipe (needs Playwright + Chromium on the machine reaching the router):

```python
# see work/ or the session log for the script: Playwright sync API, 1280x900 viewport,
# hide the Wi-Fi join section on /g416.html, mask IP/IDs on /lte.html and LuCI overview,
# then page.screenshot(path="images/<name>.png")
```

## Rules

- No Wi-Fi keys, QR payloads, ICCID/IMSI/phone numbers, LTE IPs or MACs in committed images.
- Screenshots show the public/placeholder vocabulary (`WiFi 5 GHz` / `WiFi 2.4 GHz`), not private SSIDs.
