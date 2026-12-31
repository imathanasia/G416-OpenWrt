#!/bin/sh
uci -q set system.@system[0].cronloglevel='7'
if ! uci -q get dhcp.@dnsmasq[0].rebind_domain 2>/dev/null | grep -q 'plex.direct'; then
	uci -q add_list dhcp.@dnsmasq[0].rebind_domain='plex.direct'
fi
uci -q commit system
uci -q commit dhcp
exit 0
