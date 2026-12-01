#!/usr/bin/env bash
set -x
if [ ! $EUID -eq 0 ]; then
    if command -v sudo > /dev/null 2>&1; then
        exec sudo $0 $*
    else
        exit 1
    fi
fi




default_file=$(mktemp)

echo "qm list|grep running|awk '{print \$1}'|xargs -i qm stop {}" >> $default_file
echo "poweroff" >> $default_file

echo "#qm list|grep running|awk '{print \$1}'|grep -v 101|grep -v 103|xargs -i qm stop {}" >> $default_file

SCRIPT=$(dialog --title "command input" \
                    --editbox "$default_file" 10 60 \
                    3>&1 1>&2 2>&3)
rm -rf $default_file
if [ ! $? -eq 0 ] || [ ! "$USER_INPUT" ]; then
    exit 1
fi
echo $USER_INPUT
mkdir -p /opt/udr
if [ ! -e "/opt/udr/udr.sh" ]; then
cat > /opt/udr/udr.sh <<EOF
#!/usr/bin/env bash
KEEP="true"
while [ \$KEEP == "true" ]; do
    sleep 2
    if [ "\$(lsusb|grep -F '$USBID')" ]; then
        echo "usb detected, keep" > /dev/null
    else
        $USER_INPUT
        KEEP="false"
    fi
    sleep 1
done
EOF
chmod +x /opt/udr/udr.sh
fi

if [ ! -e "/etc/systemd/system/udr.service" ]; then
cat > /etc/systemd/system/udr.service <<EOF
[Unit]
Description=USB detect reboot
After=network.target

[Service]
ExecStart=/opt/udr/udr.sh
WorkingDirectory=/opt/udr
User=root
Type=simple
Restart=always

[Install]
WantedBy=multi-user.target
EOF
systemctl enable --now udr
fi

fi