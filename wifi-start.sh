#!/usr/bin/env bash
set -x
if [ ! $EUID -eq 0 ]; then
    if command -v sudo > /dev/null 2>&1; then
        exec sudo $0 $*
    else
        exit 1
    fi
fi
if command -v apt > /dev/null 2>&1; then
    if ! command -v iw > /dev/null 2>&1; then
        apt install -y iw
    fi
    if ! command -v dhclient > /dev/null 2>&1; then
        apt install -y isc-dhcp-client
    fi
    if ! command -v wpa_supplicant > /dev/null 2>&1; then
        apt install -y wpasupplicant
    fi
    if ! command -v iptables > /dev/null 2>&1; then
        apt install -y iptables
    fi
    if ! command -v dialog > /dev/null 2>&1; then
        apt install -y dialog
    fi
fi
if command -v pacman > /dev/null 2>&1; then
    pacman -S --noconfirm iw dialog dhclient wpa_supplicant iptables
fi
IFNAMES=()
while IFS= read -r value; do
    IFNAMES+=("$value" "")
done < <(iw dev|grep Interface|awk '{print $2}')
if [ ${#IFNAMES[@]} -eq 0 ]; then
    dialog --msgbox "not found dev" 8 40
    exit 1
fi
if [ "$1" ]; then
    IFNAME=${IFNAMES[0]}
else
    IFNAME=$(dialog --clear \
                        --title "devices" \
                        --menu "Please select which" 18 99 8 \
                        "${IFNAMES[@]}" 4>&1 1>&2 2>&4 4>&-)

    ERR=$?
    if [ ! $ERR -eq 0 ] || [ ! "$IFNAME" ]; then
        exit 1
    fi
fi
NAME=""
if [ ! "$1" ]; then
    NAME=$(dialog --title "wifi ssid" \
                   --inputbox "ssid:" 8 40 "" \
                   3>&1 1>&2 2>&3)
    ERR=$?
    echo "wifi name: $NAME"
    if [ ! "$NAME" ] && [ $ERR -eq 0 ]; then
        killall -9 wpa_supplicant
        ssids=()
        ip link set $IFNAME up
        while IFS= read -r li; do
            ssids+=("$li" "")
        done < <(iw $IFNAME scan|grep SSID|awk -F '^[[:space:]]*SSID:[[:space:]]*' '{print $2}')
        if [ ${#ssids[@]} -eq 0 ]; then
            dialog --msgbox "ssid empty" 8 40
            exit 1
        fi
        CHOICE=$(dialog --clear \
                    --title "SSID" \
                    --menu "Please select which" 18 99 8 \
                    "${ssids[@]}" 4>&1 1>&2 2>&4 4>&-)
        ERR=$?
        echo "selected $CHOICE"
        if [ $ERR -eq 0 ] && [ "$CHOICE" ]; then
            NAME=$CHOICE
        else
            echo "please input ssid"
            exit 1
        fi
    elif [ "$NAME" ] && [ $ERR -eq 0 ]; then
        killall -9 wpa_supplicant
        ssids=()
        ip link set $IFNAME up
        while IFS= read -r li; do
            ssids+=("$li" "")
        done < <(iw $IFNAME scan|grep -F SSID|grep -F "$NAME"|awk -F '^[[:space:]]*SSID:[[:space:]]*' '{print $2}')
        if [ ${#ssids[@]} -eq 0 ]; then
            dialog --msgbox "ssid empty" 8 40
            exit 1
        fi
        CHOICE=$(dialog --clear \
                    --title "SSID" \
                    --menu "Please select which" 18 99 8 \
                    "${ssids[@]}" 4>&1 1>&2 2>&4 4>&-)
        ERR=$?
        echo "selected $CHOICE"
        if [ $ERR -eq 0 ] && [ "$CHOICE" ]; then
            NAME=$CHOICE
        else
            echo "please input ssid"
            exit 1
        fi
    else
        exit 1
    fi
else
    NAME=$1
fi
PASSWD=""
if [ ! "$2" ]; then
    PFILENAME=$HOME/.config/wifi/$(echo -n "$NAME"|md5sum|awk "{print \$1}")
    if [ -e "$PFILENAME" ]; then
        PASSWD=$(< $PFILENAME)
    else
        PASSWD=$(dialog --title "passwd" \
                   --inputbox "passwd:" 8 45 "" \
                   3>&1 1>&2 2>&3)
        ERR=$?
        echo "wifi passwd: $PASSWD"
        if [ ! "$PASSWD" ] || [ ! $ERR -eq 0 ]; then
            echo "please input pwd"
            exit 1
        fi
    fi
else
    PASSWD=$2
fi
echo "./wifi-start.sh SSID PASSWORD"
echo "info -----------------------------------"
echo "ssid $NAME"
echo "password $PASSWD"
ip link set $IFNAME up
SSID=$NAME
eval "RSSID=\$'$SSID'"
SSIDR=$(echo $RSSID|iconv -f gbk -t utf-8)
echo "SSIDR=$SSIDR"
wpa_passphrase "$RSSID" "$PASSWD" > /tmp/$IFNAME_wpa_supplicant_.conf
wpa_supplicant -B -i $IFNAME -c /tmp/$IFNAME_wpa_supplicant_.conf
SETTING_LOOP=1
TRY_COUNT=0
while [ $SETTING_LOOP -eq 1 ] && [ $TRY_COUNT -lt 10 ]; do
    TRY_COUNT=$(($TRY_COUNT+1))
    echo "try count $TRY_COUNT"
    if [ "$(iw dev $IFNAME link|grep SSID)" ]; then
        echo 1 > /proc/sys/net/ipv4/ip_forward
        ip address show $IFNAME|grep inet|awk '{print $2}'|xargs -i ip address del {} dev $IFNAME
        echo "connected"
        iw dev $IFNAME link
        dhclient $IFNAME
        ERR=$?
        echo dhclient $ERR
        if [ ! "$(ip address|grep -F inet|grep -F $IFNAME)" ]; then
            echo connect failure
            exit 1
        fi
        if [ ! "$(iptables -t nat -nvL --line-numbers|grep MASQUERADE)" ]; then
            iptables -t nat -A POSTROUTING -j MASQUERADE
        fi
        SETTING_LOOP=0
        mkdir -p $HOME/.config/wifi
        PFILENAME=$HOME/.config/wifi/$(echo -n "$NAME"|md5sum|awk "{print \$1}")
        if [ $ERR -eq 0 ]; then
            echo -n "$PASSWD" > $PFILENAME
        else
            if [ -e "$PFILENAME" ]; then rm -rf "$PFILENAME"; fi
        fi
        exit 0
    else
        sleep 1
    fi
done
echo "try count over"
killall -9 wpa_supplicant
exit 1