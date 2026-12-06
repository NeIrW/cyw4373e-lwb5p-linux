# Infineon CYW4373E (Sterling-LWB5+ USB) Linux 驱动与固件

适用于 Infineon / Cypress **CYW4373E（Ezurio / Laird Sterling-LWB5+ USB）** Wi-Fi + 蓝牙二合一网卡在现代 Linux 内核（如 Arch / CachyOS 7.x）下的完整驱动、固件与蓝牙手柄低延迟配置：
- USB Hub：`04b4:bd30`
- Wi-Fi：`04b4:bd29`（下载模式）→ `04b4:0bdc`（运行模式）
- 蓝牙：`04b4:640c`（`BCM2045A0` / `BCM4373A0`）

## 解决的问题
1. **Wi-Fi 无法加载固件（`dl cmd 5 failed: err=-110`）**：添加 `60-cyw4373-no-mtp.rules`，禁止 `libmtp` 的 `mtp-probe` 抢先探测干扰下载模式。
2. **Wi-Fi 扫不到信号（全信道 `disabled`）**：提供 Ezurio 官方 `v13.10.246.356` 固件与 `clm_blob`，并修补 `brcmfmac/usb.c` 的 `brcmf_usb_get_blob()` 使其在 USB 模式下加载 `brcm/brcmfmac4373.clm_blob`。
3. **蓝牙无法识别 / 无限复位循环**：修补 `btusb_main.c` 加入 `04b4`（`ff/01/01`）的 `BTUSB_BCM_PATCHRAM` 匹配，并修补 `btbcm.c` 在 `CYW4373`（`001.001.025`）`build != 0` 时跳过 `HCI_RESET` 和重复下载。
4. **蓝牙手柄连上无输入 / 断连 / 延迟优化**：
   - `/etc/bluetooth/input.conf`：`ClassicBondedOnly=false`
   - `/etc/bluetooth/main.conf`：`MinConnectionInterval=6`、`MaxConnectionInterval=9`、`ConnectionLatency=0`
   - `/etc/modprobe.d/btusb.conf`：`options btusb enable_autosuspend=n`
   - `/etc/udev/rules.d/60-cyw4373-bt-power.rules`：禁用 `04b4:640c` USB 自动休眠

## 目录结构
- `dkms/`：已打补丁的 `btusb`、`btbcm`、`brcmfmac` 内核模块源码与 `dkms.conf`（支持自动识别 `CONFIG_CC_IS_CLANG=y` 附加 `LLVM=1`）
- `firmware/brcm/`：Ezurio 官方 CYW4373E USB Wi-Fi 固件、`clm_blob` 与蓝牙 `.hcd` 固件
- `config/`：`udev` 规则与 `modprobe.d` 配置
- `install.sh`：一键安装脚本

## 一键安装
请先确保已安装 `dkms` 以及当前内核的 `headers` 包（例如 Arch/CachyOS：`sudo pacman -S --needed dkms linux-headers`），然后执行：

```bash
chmod +x install.sh
./install.sh
```

安装完成后，卸载旧模块并重新插拔 USB 网卡（或直接重启系统）：
```bash
sudo modprobe -r brcmfmac_wcc brcmfmac btusb btbcm
```

## 使用建议
- 优先插在 **USB 2.0 接口**（或使用 USB 2.0 延长线），可避开 USB 3.0 的 2.4 GHz 射频干扰。
- 如果已接有线网且不需要同时用 Wi-Fi，建议在系统设置中关闭 Wi-Fi 开关，减少后台 2.4 GHz 扫描对蓝牙手柄造成的偶发延迟尖峰。

## 卸载 / 回滚
```bash
sudo dkms remove -m cyw4373e-usb -v 1.0 --all
sudo rm -rf /usr/src/cyw4373e-usb-1.0
sudo rm -f /etc/udev/rules.d/60-cyw4373-no-mtp.rules /etc/udev/rules.d/60-cyw4373-bt-power.rules /etc/modprobe.d/btusb.conf
```
