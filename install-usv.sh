#!/usr/bin/env bash
set -x
if [ ! $EUID -eq 0 ]; then
    if command -v sudo > /dev/null 2>&1; then
        exec sudo $0 $*
    else
        exit 1
    fi
fi
if ! command -v dialog > /dev/null 2>&1; then
    if command -v apt > /dev/null 2>&1; then
        apt install -y dialog
    fi
fi
UserName=$(dialog --title "user" \
                   --inputbox "user:" 8 45 "" \
                   3>&1 1>&2 2>&3)
ERR=$?
if [ ! $ERR -eq 0 ] || [ ! "$UserName" ]; then
    exit 1
fi
if ! id -u $UserName > /dev/null 2>&1; then
    echo "$UserName not exists"
    exit 1
fi
ServiceN=$(dialog --title "service" \
                   --inputbox "service:" 8 45 "" \
                   3>&1 1>&2 2>&3)
ERR=$?
if [ ! $ERR -eq 0 ] || [ ! "$ServiceN" ]; then
    exit 1
fi
if systemctl --user -M $UserName@ list-unit-files $ServiceN.service > /dev/null 2>&1; then
    systemctl --user -M $UserName@ stop $ServiceN
    systemctl --user -M $UserName@ disable $ServiceN
fi
HOME=$(getent passwd $UserName|awk -F : '{print $6}')
GROUPN=$(id -g $UserName)
mkdir -p $HOME/.config/systemd/user
chown -R $UserName:$GROUPN $HOME/.config
ServiceFile=$HOME/.config/systemd/user/$ServiceN.service
ScriptFile=/opt/boot/$ServiceN
if [ -e "$ScriptFile" ]; then
    default_file=$ScriptFile
else
    default_file=$(mktemp)
    echo "#!/usr/bin/env bash" >> $default_file
    echo "set -x" >> $default_file
fi
SCRIPT=$(dialog --title "command input" \
                    --editbox "$default_file" 10 60 \
                    3>&1 1>&2 2>&3)
rm -rf $default_file
if [ ! $? -eq 0 ] || [ ! "$SCRIPT" ]; then
    exit 1
fi
mkdir -p /opt/boot
if [ ! -e "$ScriptFile" ]; then
cat > $ScriptFile <<EOF
$SCRIPT
EOF
chown $UserName:$GROUPN $ScriptFile
chmod +x $ScriptFile
fi
cat > $ServiceFile <<EOF
[Unit]
Description=boot $ServiceN
After=network.target

[Service]
ExecStart=$ScriptFile
WorkingDirectory=/opt/boot
User=$UserName
Type=simple

[Install]
WantedBy=default.target
EOF
systemctl --user enable -M $UserName@ --now $ServiceN