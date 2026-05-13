#!/bin/sh
echo "Content-Type: application/json"
echo ""

PROTO=$(uci -q get network.wan.proto 2>/dev/null || echo "unknown")
IP=$(ip -4 addr show dev eth0 2>/dev/null | awk '/inet /{print $2}' | cut -d/ -f1)
[ -z "$IP" ] && IP=$(uci -q get network.wan.ipaddr 2>/dev/null)
[ -z "$IP" ] && IP="—"

STA_SSID=$(uci -q get wireless.wwan.ssid 2>/dev/null)
[ -z "$STA_SSID" ] && STA_SSID=""

PPP_USER=$(uci -q get network.wan.username 2>/dev/null)
[ -z "$PPP_USER" ] && PPP_USER=""

printf '{"proto":"%s","ip":"%s","sta_ssid":"%s","ppp_user":"%s"}\n' \
  "$PROTO" "$IP" "$STA_SSID" "$PPP_USER"
