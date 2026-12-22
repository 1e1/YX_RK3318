#!/usr/bin/env bash
# Unit tests of display/yx-display against a fake sysfs (runs anywhere, used by CI).
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
FAKE=$(mktemp -d)
trap 'rm -rf "$FAKE"' EXIT
L=$FAKE/leds
mkdir -p "$L/display"
echo 4 >"$L/display/num_chars"
echo 8 >"$L/display/max_brightness"
echo 8 >"$L/display/brightness"
: >"$L/display/message"
# Character map: 128 bytes, one per ASCII code (here only "8" = all 7 segments).
map=''
for ((i = 0; i < 128; i++)); do if ((i == 56)); then map+='\x7f'; else map+='\x00'; fi; done
# shellcheck disable=SC2059
printf "$map" >"$L/display/map_seg7"
for led in usb lan wlan play pause alarm colon; do
	mkdir -p "$L/display::$led"
	echo 0 >"$L/display::$led/brightness"
	echo "none" >"$L/display::$led/trigger"
done
export YX_LEDS_DIR=$L YX_STATE=$FAKE/state/state.conf
yx() { "$ROOT/display/yx-display" "$@"; }
val() { cat "$L/$1"; }
conf() { sed -n "s/^$1=//p" "$YX_STATE" | tail -n 1; }
fails=0
expect() { # expect "name" actual wanted
	if [[ $2 == "$3" ]]; then echo "ok   - $1"; else
		echo "FAIL - $1: got '$2' instead of '$3'"
		fails=$((fails + 1))
	fi
}

grep -q "icon NAME on|off|auto" <<<"$(yx help)"
expect "help describes the icons" $? 0
yx show 1234
expect "show writes 4 characters" "$(val display/message)" 1234
expect "show switches to text mode" "$(yx mode)" text
yx show ABCDEFG
expect "show truncates to 4 characters" "$(val display/message)" ABCD
yx clear
expect "clear blanks the digits" "$(val display/message)" "    "

yx icon wifi on
expect "icon wifi on → wlan LED on" "$(val display::wlan/brightness)" 1
expect "icon wifi on → trigger removed" "$(val display::wlan/trigger)" none
expect "icon wifi on → saved" "$(conf ICON_wlan)" on
yx icon wire off
expect "icon wire off → lan LED off" "$(val display::lan/brightness)" 0
yx icon timer on
expect "icon timer → alarm LED" "$(val display::alarm/brightness)" 1
yx icon usb auto
expect "icon usb auto → usb-host trigger" "$(val display::usb/trigger)" usb-host
yx icon wire auto
expect "icon wire auto → Ethernet link" "$(val display::lan/trigger)" "stmmac-0:00:link"
yx icon all off
expect "icon all off → play off" "$(val display::play/brightness)" 0
expect "icon all off → saved for pause" "$(conf ICON_pause)" off
if yx icon bogus on 2>/dev/null; then expect "unknown icon rejected" 0 2; else expect "unknown icon rejected" "$?" 2; fi
if yx icon usb blink 2>/dev/null; then expect "unknown state rejected" 0 2; else expect "unknown state rejected" "$?" 2; fi

yx brightness 3
expect "brightness 3" "$(val display/brightness)" 3
expect "brightness read" "$(yx brightness)" 3
if yx brightness 9 2>/dev/null; then expect "brightness > max rejected" 0 2; else expect "brightness > max rejected" "$?" 2; fi
yx off
expect "off → brightness 0" "$(val display/brightness)" 0
expect "off → saved" "$(conf POWER)" off
yx on
expect "on → saved brightness restored" "$(val display/brightness)" 3

yx mode clock
expect "mode clock" "$(yx mode)" clock

# The clock service re-applies saved settings at start, then renders the state every second.
echo 1 >"$L/display::wlan/brightness"
yx off
"$ROOT/display/yx-display" clock &
pid=$!
sleep 2.5
expect "clock shows HHMM" "$(val display/message)" "$(date +%H%M)"
expect "clock re-applies the icons (wlan off)" "$(val display::wlan/brightness)" 0
expect "clock re-applies the power off (brightness 0)" "$(val display/brightness)" 0
yx on
yx show "HA 9"
sleep 1.2
expect "text rendered by the service" "$(val display/message)" "HA 9"
expect "colon off in text mode" "$(val display::colon/brightness)" 0
yx blink on
seen=""
for _ in 1 2 3 4 5 6; do seen+="[$(val display/message)]"; sleep 0.5; done
[[ $seen == *"[HA 9]"* && $seen == *"[    ]"* ]] && blinked=yes || blinked=no
expect "blink on: the text blinks" "$blinked" yes
yx show RAIN --blink 2
sleep 3.5
seen=""
for _ in 1 2 3 4; do seen+="[$(val display/message)]"; sleep 0.5; done
expect "show --blink 2: steady after 2 s" "$seen" "[RAIN][RAIN][RAIN][RAIN]"
yx rotate 2 clock "t 21"
seen=""
for _ in 1 2 3 4 5 6 7 8 9 10; do seen+="[$(val display/message)]"; sleep 0.5; done
[[ $seen == *"[$(date +%H%M)]"* && $seen == *"[t 21]"* ]] && rotated=yes || rotated=no
expect "rotate alternates the time and a text" "$rotated" yes
yx mode clock
sleep 1.5
expect "mode clock: back to the time" "$(val display/message)" "$(date +%H%M)"

# Animations: the message is made of re-mapped control codes (< 0x20); the curtain only lights
# vertical segments (b c e f = 0x36); printable characters of the map are left untouched.
shows_time() { # waits up to 4 s for the time (the fake sysfs file can be read mid-write)
	local _
	for _ in $(seq 1 16); do
		[[ $(val display/message) == "$(date +%H%M)" ]] && break
		sleep 0.25
	done
	val display/message
}
codes() { od -An -v -tu1 "$L/$1" | tr -s ' \n' '  '; }
expect "effects lists 7 animations" "$(yx effects | wc -l | tr -d ' ')" 7
if yx animate bogus 2>/dev/null; then expect "unknown effect rejected" 0 2; else expect "unknown effect rejected" "$?" 2; fi
yx animate curtain 3
animated=no vertical=yes
for _ in 1 2 3 4 5 6 7 8; do
	sleep 0.3
	read -r -a m <<<"$(codes display/message)"
	read -r -a map <<<"$(codes display/map_seg7)"
	for c in "${m[@]}"; do
		((c == 32)) && continue
		if ((c < 32)); then animated=yes; ((map[c] & ~0x36)) && vertical=no; fi
	done
done
expect "animate curtain: the display animates" "$animated" yes
expect "animate curtain: only vertical bars" "$vertical" yes
expect "animate keeps the printable glyphs ('8')" "${map[56]}" 127
sleep 2
expect "animate 3: back to the time afterwards" "$(shows_time)" "$(date +%H%M)"
yx animate wave 30
yx animate stop
expect "animate stop: back to the time" "$(shows_time)" "$(date +%H%M)"
yx demo 1
expect "demo plays each effect in turn" "$(conf ANIM)" "demo:1"
yx animate stop

expect "update alert: curtain by default" "$(yx update-alert)" curtain
yx update-alert pacman
expect "update-alert pacman saved" "$(yx update-alert)" pacman
if yx update-alert bogus 2>/dev/null; then expect "unknown alert rejected" 0 2; else expect "unknown alert rejected" "$?" 2; fi
expect "check-updates counts the OS updates" "$(YX_UPGRADES_CMD='echo 2' yx check-updates)" 2
printf 'ALERT_EVERY=1\nALERT_FOR=2\n' >>"$YX_STATE" # short cycle for the test
yx brightness 5
alerted=no
for _ in $(seq 1 12); do
	sleep 0.25
	read -r -a m <<<"$(codes display/message)"
	for c in "${m[@]}"; do ((c < 32)) && alerted=yes; done
done
expect "updates waiting: the alert animation plays" "$alerted" yes
expect "the alert keeps the brightness" "$(val display/brightness)" 5
YX_UPGRADES_CMD='echo 0' yx check-updates >/dev/null
sleep 3
seen=""
for _ in 1 2 3 4 5 6; do seen+="[$(val display/message)]"; sleep 0.25; done
expect "no update left: the alert stops" "$seen" "$(printf '[%s]' "$(date +%H%M)"{,,,,,})"

kill -TERM "$pid"
wait "$pid" 2>/dev/null || true
expect "clock blanks the display when stopped" "$(val display/message)" "    "
if yx bogus 2>/dev/null; then expect "unknown command rejected" 0 2; else expect "unknown command rejected" "$?" 2; fi
if yx rotate x clock 2>/dev/null; then expect "rotate without a duration rejected" 0 2; else expect "rotate without a duration rejected" "$?" 2; fi
exit "$fails"
