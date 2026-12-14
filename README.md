# N60 Pro honk 版 — ImmortalWrt 25.12 + honk

基于官方 ImmortalWrt 源码（openwrt-25.12 分支，最新版）的定制固件，面向磊科 N60 Pro（512MB 内存 / 128MB 闪存），有线主路由用途，无线默认关闭。代理工具基于 honk（eBPF 透明代理）；其余配置参考官方版标准版（ley370/n60pro-immortalwrt HEAD 89fc120）。

**未实机验证**：本库 2026-12-14 新建，首编 run #1 已于 2026-12-14 19:15 触发，未刷机、未实机验证。honk 为 early alpha（上游明示不建议生产）；官方 25.12 镜像为 UBI/FIT 布局（.itb），与现机社区版 U-Boot 分区布局不兼容，刷机前必须先换 fit 版 U-Boot 并备份 factory 分区与现行配置，不得直接刷入。

## 一、固件配置

### 底版

- ImmortalWrt 25.12（openwrt-25.12 分支最新提交，工作流记录实际 SHA），内核 6.12，包管理 apk
- honk 内核前提：`CONFIG_KERNEL_DEBUG_INFO_BTF`、`CGROUP_BPF`、`BPF_EVENTS`、`BPF_STREAM_PARSER` 及 kmod-sched-bpf/veth/nft-queue（借鉴 go-laoji/netcore-n60-pro-honk 同机型配置）
- 软件/硬件 flow offload 默认关闭（99 脚本）：honk eBPF 路径要求流量可见，直连加速让位于分流正确性
- 标准 mac80211 无线驱动（已装，默认关闭）

### 默认设置

- LAN：192.168.10.1/24，DHCP 192.168.10.100–249，租期 7 天
- IPv6：WAN6 DHCPv6 前缀委派，LAN RA + DHCPv6 分 /64
- 无线：默认关闭（遍历全部 wifi-device 节区）
- root：无密码，首次进 LuCI 后立即设置
- 时区：Asia/Shanghai（CST-8），NTP 为国内服务器
- LuCI：Argon 主题，简体中文
- 每周日 03:00 定时重启（cron，可关）
- honk：默认不启用，刷后在 LuCI 服务 > Honk 里加节点、开服务（Doona 界面 127.0.0.1:9527）
- adblock-fast：预置五列表但默认关闭（与 honk DNS 映射共存未实测，honk 跑通后再手动开启）

### 文件说明

- `.github/workflows/build.yml`：GitHub Actions 工作流（手动触发永远编；每周日 03:00 检查上游，有更新才编；含 honk 在位、内核 BTF 未丢弃、openclash 无残留等门禁）
- `n60-pro.config`：编译配置（目标机型 + 软件包清单，71 个包）
- `diy-part1.sh`：honk 钉版 clone（kenzok8/openwrt-honk commit 8fbcf031，只拷 honk/luci-app-honk 两目录进 package/，借鉴 zpzo9 同机型做法）+ luci-app-temp-status clone
- `diy-part2.sh`：编译后处理（Rust 编译修复、adblock-fast 补丁2、p910nd 菜单移动）
- `files/etc/uci-defaults/99-n60pro-defaults-20261214`：首次启动设置（LAN 10.1、DHCP、IPv6、关无线、关 flow offload、Argon、中文、时区、adblock-fast 预置默认关、自定义命令、定时重启）
- `files/usr/bin/n60pro-extroot.sh`：U盘一键扩容 /overlay（extroot）
- `files/etc/sysupgrade.conf`：升级保留清单（保 /etc/honk/，精确路径待首次编译后按 rootfs 核对）
- `last-built-upstream-sha.txt`：上次编进的上游提交（工作流自动写，供定时检查比对）

## 二、功能效果

| 功能 | 插件与效果 |
|---|---|
| 代理 | honk（daeuniverse/honk 核心，kenzok8/openwrt-honk 打包线 2026.12.04.4 钉版）+ luci-app-honk + Doona 界面；eBPF 真直连、无 FakeIP、Score 分组选路；OpenClash/Mihomo 不包含 |
| 去广告 | adblock-fast（五列表预置，默认关闭，见默认设置） |
| 其余 | 与官方版标准版相同：WireGuard、DDNS、nlbwmon+statistics、UPnP（默认关）、WoL、eqos、igmpproxy+udpxy、temp-status、USB 存储/extroot、p910nd 打印机、ttyd、banip、watchcat、zram 等 |

## 三、使用方法

### 编译

GitHub Actions 手动触发 Build ImmortalWrt N60 Pro（branch 输入 openwrt-25.12）。每周日 03:00 检查上游、有更新自动编。产物为 sysupgrade .itb。

### 刷机

**先换 U-Boot**：本固件为官方 UBI/FIT 布局，现机社区版 U-Boot（NMBM 布局）不能直接刷。刷前备份 mtd 全分区与现行配置，换 fit 版 U-Boot 后再刷 .itb，不保留设置。未实机验证，风险自担。

### 刷后检查

- LAN 192.168.10.1 能进 LuCI，系统日志搜 `n60pro-defaults`
- 服务 > Honk 在位，加节点后开启，Doona 界面可开
- 直连/代理分流、DNS、IPv6、BT 流量是否绕过代理（honk 规则需按 dae 语法重写，标准版 OpenClash 规则不适用）
- adblock-fast 手动开启后 DNS 是否正常（与 honk 共存验证项）

### 注意事项

- honk early alpha，无 FakeIP，订阅/规则格式与 Mihomo 不同，节点需重新导入
- flow offload 默认关，千兆直连 CPU 占用高于标准版
- 升级保留 /etc/honk/（sysupgrade.conf），U-Boot 恢复刷机不保留设置

## 四、配置调整变更历史

### 修订记录

- 2026-12-14 v1 新建（用户定：官方最新版底版、代理基于 honk、其他参考官方版标准版，借鉴同类库）：以官方标准版 HEAD 89fc120 为底，OpenClash/Mihomo 全删（包、feed、内核注入、files/etc/openclash、99 核心匹配段、相关门禁）；honk 走 kenzok8/openwrt-honk 钉 commit 8fbcf031、只拷两目录进 package/（借鉴 zpzo9/n60-pro-fanchmwrt-build；go-laoji 同机型为 feed 方式，未采用）；内核开 BTF/CGROUP_BPF/BPF_EVENTS/BPF_STREAM_PARSER（借鉴 go-laoji）；99 脚本关 flow offload、adblock-fast 预置默认关、自定义命令改重启 honk；build.yml 加 honk/BTF/openclash 无残留门禁，产物名改 Honk。方案经多模型协同流程（架构双推演+审查+生成）后由主代理裁决：模型建议的预编译二进制混合路线未采用（同机型无实证、复杂度高）。尚未编译、未实机验证。
- 2026-12-14 储备定版（用户定）：先不编译，build.yml 移除每周日定时触发，只留手动触发；库改名 ley370/n60pro-immortalwrt-honk。
- 2026-12-14 恢复自动编译（用户定）：build.yml 加回每周日 03:00 上游检查定时触发，并手动触发首次编译。
- 2026-12-14 同步官方版清理项（用户定）：99 迁移块加 upper/内部 overlay 残留自动清理（sysupgrade.tgz、Geo/core 副本、zashboard、meta-backup，源自官方库 1e8e84c/4ff7089）；route-audit 去 OpenClash 链口径。推库不影响在编 run #1，下次编译带入。
