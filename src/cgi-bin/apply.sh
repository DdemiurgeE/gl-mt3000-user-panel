#!/bin/sh
echo "Content-Type: application/json"
echo ""

# Читаем POST данные
read -r POST_DATA

# URL decode
url_decode() {
  printf '%b' "$(echo "$1" | sed 's/+/ /g; s/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')"
}

# Парсим параметры
get_param() {
  echo "$POST_DATA" | tr '&' '\n' | grep "^$1=" | head -1 | cut -d= -f2-
}

PROTO=$(url_decode "$(get_param proto)")
USERNAME=$(url_decode "$(get_param username)")
PASSWORD=$(url_decode "$(get_param password)")
SSID=$(url_decode "$(get_param ssid)")
WKEY=$(url_decode "$(get_param wkey)")
APN=$(url_decode "$(get_param apn)")
PIN=$(url_decode "$(get_param pin)")
MTU=$(url_decode "$(get_param mtu)")
SERVICE=$(url_decode "$(get_param service)")

case "$PROTO" in
  dhcp)
    uci set network.wan.proto='dhcp'
    uci set network.wan.device='eth0'
    uci -q delete network.wan.username
    uci -q delete network.wan.password
    uci -q delete wireless.wwan
    uci commit network wireless
    wifi reload
    ifup wan
    printf '{"ok":true,"msg":"DHCP applied"}'
    ;;

  pppoe)
    [ -z "$USERNAME" ] && printf '{"ok":false,"msg":"username required"}' && exit 0
    [ -z "$MTU" ] && MTU="1492"
    uci set network.wan.proto='pppoe'
    uci set network.wan.device='eth0'
    uci set network.wan.username="$USERNAME"
    uci set network.wan.password="$PASSWORD"
    uci set network.wan.mtu="$MTU"
    if [ -n "$SERVICE" ]; then
      uci set network.wan.service="$SERVICE"
    else
      uci -q delete network.wan.service
    fi
    uci -q delete wireless.wwan
    uci commit network wireless
    wifi reload
    ifup wan
    printf '{"ok":true,"msg":"PPPoE applied"}'
    ;;

  wificlient)
    [ -z "$SSID" ] && printf '{"ok":false,"msg":"ssid required"}' && exit 0
    uci set wireless.wwan=wifi-iface
    uci set wireless.wwan.device='radio1'
    uci set wireless.wwan.mode='sta'
    uci set wireless.wwan.network='wan'
    uci set wireless.wwan.ssid="$SSID"
    uci set wireless.wwan.disabled='0'
    if [ -n "$WKEY" ]; then
      uci set wireless.wwan.encryption='psk2'
      uci set wireless.wwan.key="$WKEY"
    else
      uci set wireless.wwan.encryption='none'
    fi
    uci set network.wan.proto='dhcp'
    uci set network.wan.device='wlan1'
    uci -q delete network.wan.username
    uci -q delete network.wan.password
    uci commit network wireless
    wifi reload
    sleep 3
    ifup wan
    printf '{"ok":true,"msg":"WiFi client applied"}'
    ;;

  modem)
    [ -z "$APN" ] && APN="internet"
    # Определяем интерфейс модема (обычно первый из /sys/class/net/usb* или wwan*)
    MODEM_DEV=$(ls /sys/class/net/ 2>/dev/null | grep -E '^(usb[0-9]|wwan[0-9]|eth[1-9])' | head -1)
    [ -z "$MODEM_DEV" ] && MODEM_DEV="usb0"
    uci set network.wan.proto='dhcp'
    uci set network.wan.device="$MODEM_DEV"
    uci -q delete network.wan.username
    uci -q delete network.wan.password
    uci -q delete wireless.wwan
    # Если модем требует AT-команд (proto=3g) — потребует доп. пакеты
    # Пока настраиваем как RNDIS (DHCP over USB ethernet — работает для большинства LTE модемов)
    uci commit network wireless
    wifi reload
    ifup wan
    printf '{"ok":true,"msg":"Modem (USB) applied, device: %s"}' "$MODEM_DEV"
    ;;

  *)
    printf '{"ok":false,"msg":"unknown proto"}'
    ;;
esac
