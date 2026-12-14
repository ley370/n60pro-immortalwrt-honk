#!/bin/bash
# diy-part1.sh - add third-party feeds (runs inside openwrt/ before feeds update)
#
# 2026-12-14 honk 版（用户定）：官方标准版为底, OpenClash 源删除, 改 honk
# 钉版 clone; temp-status clone 保留（标准版同做法）。
#
# honk 打包线 (2026-12-14 用户定代理基于 honk): kenzok8/openwrt-honk 钉
# commit 8fbcf0317dfcb56270281523196eb6b7f3d6897c (2026-12-13 HEAD), 只拷 honk + luci-app-honk 两目录进
# package/ (借鉴 zpzo9/n60-pro-fanchmwrt-build 同机型做法)。不用 feed:
# 避免同名包污染与 feeds 先装先赢的优先级问题; 与下方 temp-status 的
# clone 进 package/ 是同一模式。clone 后先验 HEAD 与钉版一致再拷, 不符停编。
HONK_PIN="8fbcf0317dfcb56270281523196eb6b7f3d6897c"
if [ ! -d package/honk ]; then
  rm -rf /tmp/openwrt-honk-src
  git clone -q https://github.com/kenzok8/openwrt-honk.git /tmp/openwrt-honk-src || { echo "diy-part1: ERROR: openwrt-honk clone failed"; exit 1; }
  git -C /tmp/openwrt-honk-src checkout -q "$HONK_PIN" || { echo "diy-part1: ERROR: honk pin checkout failed ($HONK_PIN)"; exit 1; }
  [ "$(git -C /tmp/openwrt-honk-src rev-parse HEAD)" = "$HONK_PIN" ] || { echo "diy-part1: ERROR: honk HEAD != pin"; exit 1; }
  cp -a /tmp/openwrt-honk-src/honk /tmp/openwrt-honk-src/luci-app-honk package/ || { echo "diy-part1: ERROR: honk copy failed"; exit 1; }
  rm -rf /tmp/openwrt-honk-src
fi
test -f package/honk/Makefile || { echo "diy-part1: ERROR: package/honk/Makefile missing"; exit 1; }
test -f package/luci-app-honk/Makefile || { echo "diy-part1: ERROR: package/luci-app-honk/Makefile missing"; exit 1; }
grep -q '^PKG_NAME:=honk' package/honk/Makefile || { echo "diy-part1: ERROR: honk Makefile PKG_NAME mismatch"; exit 1; }
echo "diy-part1: honk pinned $HONK_PIN copied to package/"

# luci-app-temp-status clone。CPU 温度显示插件，第三方包，不在官方 feeds 里
# （24.10/25.12 官方 luci 索引均无此包，2026-12-10 核）。
# gSpotx2f/luci-app-temp-status 仓库根目录即包目录（Makefile 在根目录）。
# clone 失败或 Makefile 缺失即报错停编，不出缺温度的静默坏固件（门禁在 build.yml）。
if [ ! -d package/luci-app-temp-status ]; then
  git clone --depth=1 https://github.com/gSpotx2f/luci-app-temp-status package/luci-app-temp-status || { echo "diy-part1: ERROR: luci-app-temp-status clone failed"; exit 1; }
fi
test -f package/luci-app-temp-status/Makefile || { echo "diy-part1: ERROR: luci-app-temp-status/Makefile missing after clone"; exit 1; }

