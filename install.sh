#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/6] 安装 Ezurio CYW4373E 官方固件到 /lib/firmware/brcm/ ..."
if [ -f /lib/firmware/brcm/brcmfmac4373.bin.zst ] && [ ! -f /lib/firmware/brcm/brcmfmac4373.bin.zst.bak ]; then
    sudo mv /lib/firmware/brcm/brcmfmac4373.bin.zst /lib/firmware/brcm/brcmfmac4373.bin.zst.bak
fi
sudo rm -f /lib/firmware/brcm/brcmfmac4373.clm_blob.zst
sudo cp -a "${SCRIPT_DIR}/firmware/brcm/." /lib/firmware/brcm/

echo "[2/6] 安装 udev 与 modprobe 规则 ..."
sudo cp "${SCRIPT_DIR}/config/udev/"*.rules /etc/udev/rules.d/
sudo cp "${SCRIPT_DIR}/config/modprobe.d/btusb.conf" /etc/modprobe.d/
sudo udevadm control --reload-rules

echo "[3/6] 优化 BlueZ 蓝牙手柄兼容性与低延迟配置 ..."
if [ -f /etc/bluetooth/input.conf ]; then
    if grep -qE '^#*ClassicBondedOnly=' /etc/bluetooth/input.conf; then
        sudo sed -i 's/^#*ClassicBondedOnly=.*/ClassicBondedOnly=false/' /etc/bluetooth/input.conf
    else
        echo 'ClassicBondedOnly=false' | sudo tee -a /etc/bluetooth/input.conf >/dev/null
    fi
fi

if [ -f /etc/bluetooth/main.conf ]; then
    sudo sed -i 's/^#*MinConnectionInterval=.*/MinConnectionInterval=6/; s/^#*MaxConnectionInterval=.*/MaxConnectionInterval=9/; s/^#*ConnectionLatency=.*/ConnectionLatency=0/' /etc/bluetooth/main.conf
fi

echo "[4/6] 安装 DKMS 源码到 /usr/src/cyw4373e-usb-1.0 ..."
if command -v dkms >/dev/null 2>&1; then
    if dkms status -m cyw4373e-usb -v 1.0 | grep -q cyw4373e-usb; then
        sudo dkms remove -m cyw4373e-usb -v 1.0 --all || true
    fi
else
    echo "错误: 未检测到 dkms，请先安装 dkms 和当前内核 headers。"
    exit 1
fi

sudo rm -rf /usr/src/cyw4373e-usb-1.0
sudo cp -r "${SCRIPT_DIR}/dkms" /usr/src/cyw4373e-usb-1.0

echo "[5/6] 编译并安装 DKMS 模块 ..."
sudo dkms add -m cyw4373e-usb -v 1.0
sudo dkms build -m cyw4373e-usb -v 1.0
sudo dkms install -m cyw4373e-usb -v 1.0

echo "[6/6] 重启蓝牙服务 ..."
sudo systemctl restart bluetooth || true

echo ""
echo "安装完成！请卸载旧模块并重新插拔 USB 网卡（或直接重启）："
echo "  sudo modprobe -r brcmfmac_wcc brcmfmac btusb btbcm"
echo "  然后拔掉 USB 网卡再插上，执行 nmcli dev wifi list --rescan yes 与 bluetoothctl list 验证。"
