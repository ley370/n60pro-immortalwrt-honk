#!/bin/sh
# honk-hw-offload.sh - experimental selective flow offload for honk builds.
#
# Default OFF. Nothing runs this at boot; enable manually after honk is up
# and baseline (no-offload) speed/CPU numbers are recorded.
#
# Why selective: honk proxy flows are redirected to dae0 in LAN TC ingress
# and never enter the nft forward chain as the original tuple. Only flows
# honk finally decided as direct reach forward, tagged with
# CLASSIFIED_MARK (0x40000000). This script offloads only those marked,
# established TCP/UDP flows, so proxy/sniff-pending/DNS-pending flows stay
# on the honk datapath. Do NOT enable fw4 global flow_offloading instead:
# that offloads every forwarded flow without the mark condition.
#
# Usage: honk-hw-offload.sh sfo|hfo|off|status
#   sfo    software flowtable offload (CPU fast path, no PPE)
#   hfo    hardware flowtable offload (PPE; falls back to error, not sfo)
#   off    remove the honk_offload nft table
#   status show table, counters and PPE bind entries
#
# Env overrides (for off-router tests): SYS_NET, UCI_CMD, NFT_CMD.

SYS_NET="${SYS_NET:-/sys/class/net}"
UCI_CMD="${UCI_CMD:-uci}"
NFT_CMD="${NFT_CMD:-nft}"
TABLE="honk_offload"
MARK="0x40000000"
NFT_FILE="/tmp/honk-offload.nft"

die() { echo "honk-hw-offload: ERROR: $*" >&2; exit 1; }

detect_devices() {
	# LAN bridge lower ports (DSA ports behind br-lan).
	for d in "$SYS_NET"/br-lan/brif/*; do
		[ -e "$d" ] && basename "$d"
	done
	# WAN physical device (strip pppoe- logical prefix and VLAN suffix
	# if present: flowtable/PPE binding wants the physical ingress port,
	# e.g. eth1.41 -> eth1; nft -c in enable() still guards bad devices).
	wan="$($UCI_CMD -q get network.wan.device 2>/dev/null)"
	wan="${wan#pppoe-}"
	wan="${wan%%.*}"
	[ -n "$wan" ] && echo "$wan"
}

device_list() {
	devs=""
	for d in $(detect_devices | sort -u); do
		[ -d "$SYS_NET/$d" ] || die "device $d not found under $SYS_NET"
		devs="${devs:+$devs, }\"$d\""
	done
	[ -n "$devs" ] || die "no LAN/WAN devices detected (br-lan members / network.wan.device)"
	echo "$devs"
}

check_global_off() {
	g="$($UCI_CMD -q get firewall.@defaults[0].flow_offloading 2>/dev/null)"
	[ "$g" = "1" ] && die "fw4 global flow_offloading is ON; turn it off first (selective offload only)"
}

write_ruleset() {
	mode="$1"
	flags=""
	[ "$mode" = "hfo" ] && flags="flags offload;"
	cat > "$NFT_FILE" <<EOF
table inet $TABLE {
	flowtable ft {
		hook ingress priority 0;
		devices = { $(device_list) };
		counter;
		$flags
	}
	chain forward {
		type filter hook forward priority filter + 1; policy accept;
		meta mark & $MARK != 0 meta l4proto { tcp, udp } ct state established flow offload @ft counter comment "honk direct selective offload ($mode)"
	}
}
EOF
}

enable() {
	mode="$1"
	check_global_off
	write_ruleset "$mode"
	$NFT_CMD -c -f "$NFT_FILE" || die "nft check failed for $mode (devices unsupported? try sfo); nothing applied"
	$NFT_CMD delete table inet "$TABLE" 2>/dev/null
	$NFT_CMD -f "$NFT_FILE" || die "nft apply failed for $mode"
	logger -t honk-hw-offload "selective $mode offload enabled (mark $MARK)"
	echo "honk-hw-offload: $mode enabled; verify with: $0 status"
}

case "${1:-}" in
	sfo|hfo) enable "$1" ;;
	off)
		$NFT_CMD delete table inet "$TABLE" 2>/dev/null
		logger -t honk-hw-offload "selective offload disabled"
		echo "honk-hw-offload: off"
		;;
	status)
		echo "fw4 global flow_offloading: $($UCI_CMD -q get firewall.@defaults[0].flow_offloading 2>/dev/null) / hw: $($UCI_CMD -q get firewall.@defaults[0].flow_offloading_hw 2>/dev/null) (must stay 0)"
		echo "packet_steering: $($UCI_CMD -q get network.globals.packet_steering 2>/dev/null)"
		$NFT_CMD list table inet "$TABLE" 2>/dev/null || echo "table inet $TABLE: not present (off)"
		for b in /sys/kernel/debug/ppe0/bind /sys/kernel/debug/ppe1/bind; do
			if [ -r "$b" ]; then echo "--- $b (bound entries) ---"; grep -c BND "$b" 2>/dev/null; head -n 20 "$b"; fi
		done
		if [ -r /proc/net/nf_conntrack ]; then
			echo "conntrack OFFLOAD flows: $(grep -c OFFLOAD /proc/net/nf_conntrack 2>/dev/null)"
		elif command -v conntrack >/dev/null 2>&1; then
			echo "conntrack OFFLOAD flows: $(conntrack -L 2>/dev/null | grep -c OFFLOAD)"
		else
			echo "conntrack OFFLOAD flows: unavailable (no procfs, no conntrack tool)"
		fi
		_pid="$(pidof honk-core 2>/dev/null | awk '{print $1}')"
		if [ -n "$_pid" ] && [ -r "/proc/$_pid/limits" ]; then
			echo "honk-core pid $_pid limits:"; grep -i 'open files' "/proc/$_pid/limits"
		else
			echo "honk-core: not running (nofile limit unverifiable until started)"
		fi
		;;
	*)
		echo "usage: $0 sfo|hfo|off|status" >&2
		exit 1
		;;
esac
