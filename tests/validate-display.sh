#!/usr/bin/env bash
# validate-display.sh — validation tests of the front LED display, run ON the box.
#   sudo tests/validate-display.sh                automatic checks (driver, sysfs, read-back, clock)
#   sudo tests/validate-display.sh --interactive  + visual checks V1–V8, a human answers what the display shows
# Exit code = number of failed checks (0 = all green).
set -uo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

D=/sys/class/leds/display
ICONS=(alarm usb pause play colon lan wlan) # names given by the YX_RK3318 overlay (conf5)
pass=0 fail=0
check() { # check "description" command…
	local name=$1
	shift
	if "$@" >/dev/null 2>&1; then
		ok "$name"
		pass=$((pass + 1))
	else
		printf '%s ✘ %s %s\n' "$C_ERR" "$C_OFF" "$name"
		fail=$((fail + 1))
	fi
}
# shellcheck disable=SC2329  # see/readback are called through check()
see() { # see "what the display should show" -> human verdict
	local answer
	read -r -p "   👀 Does the front panel show $1? [y/n] " answer
	[[ $answer =~ ^([yY]|[yY][eE][sS])$ ]]
}
write() { printf '%s' "$2" >"$1"; }
# shellcheck disable=SC2329
readback() { [[ "$(cat "$1")" == "$2" ]]; }

require_root
clock_was_active=no
if systemctl is-active -q yx-display-clock; then
	clock_was_active=yes
	systemctl stop yx-display-clock
fi
saved_brightness=$(cat $D/brightness 2>/dev/null || echo 8)

info "Automatic checks"
check "D1  RK3318 board (device tree rockchip,rk3318-box)" grep -q 'rockchip,rk3318-box' /proc/device-tree/compatible
check "D2  overlay $YX_LED_OVERLAY declared in $ARMBIAN_ENV" grep -Eq "^overlays=.*\b$YX_LED_OVERLAY\b" "$ARMBIAN_ENV"
check "D3  tm16xx kernel module loaded" grep -q '^tm16xx ' /proc/modules
check "D4  FD6551 chip bound to the driver (address 0x24)" bash -c 'ls -d /sys/bus/i2c/devices/*-0024/driver'
check "D5  display exposed in $D" test -w $D/message
check "D6  4 characters" readback $D/num_chars 4
check "D7  adjustable brightness (max > 0)" test "$(cat $D/max_brightness 2>/dev/null || echo 0)" -gt 0
for icon in "${ICONS[@]}"; do
	check "D8  icon \"$icon\" present" test -w "/sys/class/leds/display::$icon/brightness"
done
write $D/message "8888"
check "D9  message \"8888\" written and read back" readback $D/message "8888"
write $D/message "12"
check "D10 short message \"12\" accepted" readback $D/message "12"
write $D/brightness 1
check "D11 brightness (1) written and read back" readback $D/brightness 1
write $D/brightness "$saved_brightness"
check "D12 yx-display tool installed" test -x /usr/local/sbin/yx-display
check "D13 clock service enabled at boot" systemctl is-enabled -q yx-display-clock

if [[ ${1:-} == --interactive ]]; then
	info "Visual checks (look at the front panel)"
	write $D/message "8888"
	for icon in "${ICONS[@]}"; do write "/sys/class/leds/display::$icon/brightness" 1; done
	check "V1  \"88:88\", all segments and all icons lit" see "\"88:88\" with all the icons"
	for icon in "${ICONS[@]}"; do write "/sys/class/leds/display::$icon/brightness" 0; done
	write $D/message "1234"
	check "V2  order of the digits from left to right" see "\"1234\", icons off"
	write $D/message "0567"
	check "V3  shapes of the digits 0, 5, 6, 7" see "\"0567\""
	write $D/message "HA 9"
	check "V4  letters and space" see "\"HA 9\""
	write $D/brightness 1
	check "V5  minimum brightness" see "\"HA 9\" noticeably dimmer"
	write $D/brightness "$saved_brightness"
	Y=/usr/local/sbin/yx-display
	"$Y" icon all off >/dev/null
	for icon in usb wire wifi play pause timer; do
		"$Y" icon "$icon" on >/dev/null
		check "V6  icon \"$icon\" alone (yx-display icon $icon on)" see "the \"$icon\" icon (and only that one)"
		"$Y" icon "$icon" off >/dev/null
	done
	"$Y" off >/dev/null
	check "V7  yx-display off" see "a completely dark display"
	"$Y" on >/dev/null
	check "V8  yx-display on" see "\"HA 9\" lit again"
	# V6–V8 went through yx-display, which saved the icon states: hand them back to the kernel.
	sed -i '/^ICON_/d' /var/lib/yx-display/state.conf 2>/dev/null || true
fi

# Back to the saved settings (icons under their kernel triggers unless set otherwise).
/usr/local/sbin/yx-display apply >/dev/null 2>&1 || true
if [[ $clock_was_active == yes ]]; then
	systemctl start yx-display-clock
	# The OS-updates alert may be playing its animation: wait for the clock (cycle ≤ 15 s).
	for _ in $(seq 1 30); do
		sleep 0.5
		[[ $(cat "$D/message") == "$(date +%H%M)" ]] && break
	done
	check "D14 clock shows the current time ($(date +%H%M))" readback $D/message "$(date +%H%M)"
else
	warn "Clock service stopped before the test: D14 not checked (sudo systemctl start yx-display-clock)."
fi

echo
if ((fail == 0)); then ok "Display: $pass checks passed."; else warn "Display: $fail check(s) failed, $pass passed."; fi
exit "$fail"
