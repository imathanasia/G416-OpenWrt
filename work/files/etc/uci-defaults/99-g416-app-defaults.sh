#!/bin/sh
# G416 app defaults (D662): keep optional daemons off until user enables them;
# public build: keep both radios enabled by default (D702).
uci set wireless.radio0.disabled='0'
uci set wireless.radio1.disabled='0'
uci commit wireless

for svc in https-dns-proxy mdns-repeater ttyd tinyproxy zerotier sqm banip; do
	[ -x "/etc/init.d/$svc" ] && "/etc/init.d/$svc" disable 2>/dev/null || true
done
exit 0
