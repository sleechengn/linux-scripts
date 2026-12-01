#!/usr/bin/env bash
set -x

if [ ! $EUID -eq 0 ]; then
    if command -v sudo > /dev/null 2>&1; then
        exec sudo $0 $*
    else
        exit 1
    fi
fi

# 1. 加载虚拟机列表
VMS=()
while read -r vmid vmname vmstatus; do
        VMS+=("$vmid" "$vmname($vmstatus)")
done < <( qm list|sed 1d|awk '{print $1,$2,$3}')

# 2. 检查数组是否为空
if [ ${#VMS[@]} -eq 0 ]; then
    dialog --msgbox "not found vm" 8 40
    exit 1
fi

# 3. 传入数组，动态展现菜单
# "${VMS[@]}" 会将数组元素逐个安全展开
CHOICE=$(dialog --clear \
                --title "Virtual Machine List" \
                --menu "Please select which to run" 18 50 8 \
                "${VMS[@]}" 4>&1 1>&2 2>&4 4>&-)

# 4. 处理用户选择
clear
if [ -n "$CHOICE" ]; then
    echo "you select: $CHOICE"
    nohup qm start $CHOICE > /dev/null 2>&1 &
else
    echo "bye"
fi
