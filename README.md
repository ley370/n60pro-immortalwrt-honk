# Netcore N60 Pro 固件（官方版 · honk 实验版）

基于官方 ImmortalWrt 25.12 的 N60 Pro 有线主路由固件：代理为 honk（dae 系 eBPF 透明分流），无线为开源 MT76 驱动。本版为实验版，honk 上游为 early alpha，未经实机验证。

## 固件概览

- 设备：Netcore N60 Pro（MT7986，512MB RAM / 128MB Flash）
- 底版：ImmortalWrt 25.12（官方源码），内核 6.12
- 包管理：apk
- 镜像：sysupgrade.itb（FIT 格式）
- 定位：有线主路由，无线默认关闭（可手动开启）

## 插件与功能

### 代理

- **honk**：dae 系 eBPF 透明代理，内核态分流，带 LuCI 界面；节点与分流规则不预置，刷机后自行配置；进程文件描述符上限已拉高到 65535
- **硬件转发实验（exp-hw-offload 分支）**：fw4 全局 flow offload 默认关闭；选择性卸载脚本 `/usr/sbin/honk-hw-offload.sh`（`sfo|hfo|off|status`）默认不运行，只卸载 honk 已判定 direct 并带标记的已建立流，未经实机验证，启用前先测无卸载基线并做代理泄漏验收；`status` 一次输出卸载表、PPE 绑定计数、conntrack OFFLOAD 流数、Packet Steering 现值与 honk 文件描述符上限
- **预研验收工具**：iperf3、ethtool、conntrack 已编入；irqbalance 已编入但默认禁用，与 autocore 做中断亲和 A/B 后再决定启用哪套

### 去广告与 DNS

- **AdBlock-Fast**：预置五条列表（StevenBlack、1Hosts-Lite、AdAway、anti-AD、Hagezi DoH 绕过）与每周更新，但默认关闭——与 honk 的 DNS 映射共存未经实测，确认无冲突后再手动开启

### 网络

- **MT76**：开源无线驱动
- **EQoS**：带宽限速（默认关）
- **WireGuard**、**DDNS**（默认关）、**UPnP**（默认关）、**banip** IP 黑名单（默认关）
- **udpxy + igmpproxy**：IPTV 组播转单播
- **WoL**：网络唤醒

### 系统与维护

- **nlbwmon** 流量统计、**statistics** 系统监控、**temp-status** CPU 温度
- **watchcat**：断网自动重启（预置国内 DNS 探测）
- **ttyd** 网页终端、**commands** 自定义命令、**package-manager** 软件包管理
- **p910nd**：USB 打印机共享

### 存储

- USB 存储与 ext4/vfat/exFAT/NTFS3/F2FS 文件系统、parted/e2fsprogs 分区工具，支持 U 盘 extroot 扩容 /overlay

## 默认配置

- LAN 192.168.10.1/24，DHCP 192.168.10.100–249，租期 7 天
- IPv6：WAN6 DHCPv6 前缀委派，LAN 以 RA + DHCPv6 分发 /64
- 无线默认关闭；时区 Asia/Shanghai，国内 NTP；Argon 主题，简体中文
- 每周日 03:00 自动重启
- zram 压缩交换 128MB；extroot 上存在 swapfile 时开机自动启用
- 内核调优：conntrack 上限 65536，UDP 超时 30/60 秒，TCP TIME_WAIT 30 秒，收发缓冲上限 10MB，TCP 拥塞控制默认 BBR；Packet Steering 预置开启（可改回 0 对照测速）
- 日志归档到 extroot：系统与内核日志保留 30 天（无 extroot 时不归档）
- 默认关闭：UPnP、banip、EQoS、DDNS、AdBlock-Fast（均已编入，按需开启）

## 使用说明

- 首次刷机请不保留设置，默认 LAN 等配置才会生效；保留设置升级会保留现有配置
- 代理节点：刷机后在 LuCI → honk 自行添加节点与分流规则
- U 盘扩容：U 盘第一分区格式化为 ext4 后，在 LuCI → 系统 → 自定义命令运行「U盘扩容 /overlay (extroot)」
- 自定义命令还预置了重启 honk、重启网络、静态 IP 自检、路由统一查看

## 刷机注意

- sysupgrade.itb 为 FIT 镜像，须使用支持 FIT 布局的 U-Boot 刷入；原厂 U-Boot 恢复页不支持 .itb，不要用恢复页刷本固件
- 本版未经实机验证，刷机前请备份 factory 分区与现行配置，并备好救砖手段
