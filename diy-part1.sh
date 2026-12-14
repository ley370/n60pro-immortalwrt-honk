#!/bin/bash
# diy-part1.sh - add third-party feeds (runs inside openwrt/ before feeds update)
#
# 2026-12-14 honk 版（用户定）：官方标准版为底, OpenClash 源删除, 改 honk
# 钉版 clone; temp-status clone 保留（标准版同做法）。
#
# honk 打包线 (2026-12-14 用户定代理基于 honk): kenzok8/openwrt-honk 钉版,
# 只拷 honk + luci-app-honk 两目录进 package/ (借鉴 zpzo9/n60-pro-fanchmwrt-build
# 同机型做法)。不用 feed: 避免同名包污染与 feeds 先装先赢的优先级问题; 与下方
# temp-status 的 clone 进 package/ 是同一模式。clone 后先验 HEAD 与钉版一致再拷,
# 不符停编。
# 钉版唯一出处: 仓库根 last-built-honk-sha.txt (2026-12-15 起, 当前
# 8fbcf0317dfcb56270281523196eb6b7f3d6897c)。定时检查发现 kenzok8/openwrt-honk
# main 有新提交时, build.yml 经 HONK_COMMIT 传入新 sha 编译, 编成后回写该文件;
# 手动触发不传 HONK_COMMIT, 用文件里的钉版, 不自动追新。
HONK_PIN="${HONK_COMMIT:-}"
if [ -z "$HONK_PIN" ]; then
  for f in "${GITHUB_WORKSPACE:-}/last-built-honk-sha.txt" ./last-built-honk-sha.txt ../last-built-honk-sha.txt; do
    if [ -f "$f" ]; then HONK_PIN=$(tr -d ' \n\r' < "$f"); break; fi
  done
fi
case "$HONK_PIN" in
  *[!0-9a-f]*|'') echo "diy-part1: ERROR: honk pin missing/invalid ($HONK_PIN)"; exit 1 ;;
esac
[ "${#HONK_PIN}" -eq 40 ] || { echo "diy-part1: ERROR: honk pin not 40 hex ($HONK_PIN)"; exit 1; }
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

