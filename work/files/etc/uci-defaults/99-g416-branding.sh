#!/bin/sh
uci -q batch <<'EOF'
set uhttpd.main.ubus_prefix='/ubus'
set uhttpd.main.ubus_socket='/var/run/ubus/ubus.sock'
set luci.main.lang='en'
set luci.main.title='D-Link G416 · custom OpenWrt by ImAthanasia'
set proton2025.settings.login_branding='1'
set proton2025.settings.login_name='D-Link G416'
EOF
[ -d /www/luci-static/proton2025 ] && uci -q set luci.main.mediaurlbase='/luci-static/proton2025'
uci -q commit uhttpd
uci -q commit luci
uci -q commit proton2025
exit 0
