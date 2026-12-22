#!/usr/bin/env bash
# Shared helpers for the YX_RK3318 scripts. Source it, do not run it.
# shellcheck disable=SC2034  # variables used by the scripts that source this file

# Armbian keeps third-party software under /armbian (SOFTWARE_FOLDER in armbian-config).
SOFTWARE_FOLDER="${SOFTWARE_FOLDER:-/armbian}"
YX_LED_OVERLAY="${YX_LED_OVERLAY:-rk3318-box-led-conf5}" # "YX_RK3318 boards" in rk3318-config
ARMBIAN_ENV=/boot/armbianEnv.txt

if [[ -t 1 ]]; then
	C_OK=$'\e[32m' C_WARN=$'\e[33m' C_ERR=$'\e[31m' C_INFO=$'\e[36m' C_OFF=$'\e[0m'
else
	C_OK='' C_WARN='' C_ERR='' C_INFO='' C_OFF=''
fi

info() { printf '%s==>%s %s\n' "$C_INFO" "$C_OFF" "$*"; }
ok() { printf '%s ✔ %s %s\n' "$C_OK" "$C_OFF" "$*"; }
warn() { printf '%s ⚠ %s %s\n' "$C_WARN" "$C_OFF" "$*" >&2; }
die() {
	printf '%s ✘ %s %s\n' "$C_ERR" "$C_OFF" "$*" >&2
	exit 1
}

require_root() {
	[[ $EUID -eq 0 ]] || die "Run this script with sudo: sudo $0"
}

# Fails unless we run on an RK3318/RK3328 box with Armbian.
require_board() {
	[[ -f /etc/armbian-release ]] || die "Armbian not found (/etc/armbian-release is missing)."
	tr '\0' ' ' </proc/device-tree/compatible 2>/dev/null | grep -q 'rockchip,rk3318-box' ||
		die "This machine is not an RK3318 box (device tree rockchip,rk3318-box not found)."
}

# ask "Question?" [default y|n] -> 0 for yes. Non-interactive runs take the default.
ask() {
	local question=$1 default=${2:-y} answer
	if [[ ! -t 0 ]]; then
		[[ $default == y ]]
		return
	fi
	local hint='[Y/n]'
	[[ $default == n ]] && hint='[y/N]'
	read -r -p "$question $hint " answer
	answer=${answer:-$default}
	[[ $answer =~ ^([yY]|[yY][eE][sS])$ ]]
}

# Runs an armbian-config menu entry (same code path as the interactive menu).
armbian_cmd() {
	info "armbian-config --cmd $1"
	armbian-config --cmd "$1"
}

container_running() {
	[[ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" == true ]]
}

ensure_docker() {
	if command -v docker >/dev/null && docker info >/dev/null 2>&1; then
		return
	fi
	info "Docker not found: installing it through armbian-config (CON001)."
	armbian_cmd CON001
	docker info >/dev/null 2>&1 || die "Docker does not respond after installation."
}

# Debian 13 no longer keeps /etc/timezone in sync with timedatectl: ask systemd first.
system_tz() {
	timedatectl show -p Timezone --value 2>/dev/null || cat /etc/timezone 2>/dev/null || echo Etc/UTC
}

lan_ip() {
	ip -4 route get 1.1.1.1 2>/dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "src") print $(i + 1)}'
}

# wait_http URL SECONDS -> 0 once URL answers.
wait_http() {
	local url=$1 timeout=${2:-300} waited=0
	until curl -fsS -o /dev/null "$url" 2>/dev/null; do
		((waited >= timeout)) && return 1
		sleep 5
		waited=$((waited + 5))
	done
}

# Installs (or refreshes) the front display tool, its services and its apt hook.
# Restarts the renderer only when something changed. Safe to run again.
install_display_tools() {
	local src=$HERE/display changed=no f
	mkdir -p /var/lib/yx-display
	cmp -s "$src/yx-display" /usr/local/sbin/yx-display || {
		install -m 755 "$src/yx-display" /usr/local/sbin/yx-display
		changed=yes
	}
	for f in yx-display-clock.service yx-display-updates.service yx-display-updates-refresh.service yx-display-updates-refresh.timer; do
		cmp -s "$src/$f" "/etc/systemd/system/$f" || {
			install -m 644 "$src/$f" "/etc/systemd/system/$f"
			changed=yes
		}
	done
	install -m 644 "$src/99-yx-display-updates" /etc/apt/apt.conf.d/99-yx-display-updates
	systemctl daemon-reload
	systemctl enable --quiet yx-display-clock.service yx-display-updates-refresh.timer
	systemctl start --no-block yx-display-updates-refresh.timer || true
	if [[ $changed == yes ]] && systemctl is-active --quiet yx-display-clock; then
		systemctl restart yx-display-clock
	fi
}

# Docker "live-restore": containers keep running while Docker Engine itself is restarted or
# upgraded (measured on the box: Home Assistant stays reachable). Merged into an existing
# /etc/docker/daemon.json, never overwriting other settings.
enable_live_restore() {
	local f=/etc/docker/daemon.json
	if [[ "$(docker info --format '{{.LiveRestoreEnabled}}' 2>/dev/null)" == true ]]; then return 0; fi
	mkdir -p /etc/docker
	python3 - "$f" <<'PY'
import json, os, sys
path = sys.argv[1]
conf = {}
if os.path.exists(path) and os.path.getsize(path) > 0:
    with open(path) as fh:
        conf = json.load(fh)
conf["live-restore"] = True
with open(path + ".tmp", "w") as fh:
    json.dump(conf, fh, indent=2)
    fh.write("\n")
os.replace(path + ".tmp", path)
PY
	systemctl reload docker # live-restore is one of the options dockerd reloads without a restart
}
