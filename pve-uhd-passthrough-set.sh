#!/usr/bin/env bash
set -x
if [ ! $EUID -eq 0 ]; then
    if command -v sudo > /dev/null 2>&1; then
        exec sudo $0 $*
    else
        exit 1
    fi
fi
if [ "$1" ]; then
        VMID=$1
        EVDEV_MOUSE=$(find /dev/input/by-path|grep usb|grep event-mouse|head -n 1)
        if [ ! "$EVDEV_MOUSE" ]; then
                echo "dowgrade mouse"
                EVDEV_MOUSE=$(find /dev/input/by-path|grep event-mouse|head -n 1)
        fi
        EVDEV_KBD=$(find /dev/input/by-path|grep event-kbd|grep -v usb|head -n 1)
        if [ ! "$EVDEV_KBD" ]; then
            echo "downgrade kb"
            EVDEV_KBD=$(find /dev/input/by-path|grep event-kbd|head -n 1)
        fi
        echo "keyboard mouse usage:"
        echo kbd=$EVDEV_KBD
        echo mouse=$EVDEV_MOUSE
        echo "set vm $VMID"
        if [ -e "/opt/vm/ssdt-battery.aml" ]; then
                qm set $VMID --args "-acpitable file=/opt/vm/ssdt-battery.aml -set device.hostpci0.bus=pcie.0 -set device.hostpci0.addr=0x02.0 -set device.hostpci0.x-igd-gms=0x2 -set device.hostpci0.x-igd-opregion=on -set device.hostpci0.x-igd-lpc=on -object input-linux,id=kbd,evdev=$EVDEV_KBD,grab_all=on,repeat=on -object input-linux,id=mouse1,evdev=$EVDEV_MOUSE,grab_all=on"
        else
                qm set $VMID --args "-set device.hostpci0.bus=pcie.0 -set device.hostpci0.addr=0x02.0 -set device.hostpci0.x-igd-gms=0x2 -set device.hostpci0.x-igd-opregion=on -set device.hostpci0.x-igd-lpc=on -object input-linux,id=kbd,evdev=$EVDEV_KBD,grab_all=on,repeat=on -object input-linux,id=mouse1,evdev=$EVDEV_MOUSE,grab_all=on"
        fi
        qm set $VMID -hostpci0 0000:00:02.0,pcie=1,romfile=vbios/fx50gd.rom,x-vga=1
        qm set $VMID -hostpci1 0000:00:1f.3,pcie=1
        qm set $VMID -vga none
        qm set $VMID -hookscript pvevm-hooks-uhd:snippets/pvevm-hooks-uhd.sh
        qm set $VMID -tablet 0
        echo "please install https://github.com/sleechengn/pvevm-hooks-uhd and set romfile"
else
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
        if [ $? -eq 0 ] && [ "$CHOICE" ]; then
                $0 $CHOICE
        else
                echo "usage $0 vmid"
        fi
fi