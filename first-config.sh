#!/usr/bin/env bash
# first-config.sh — friendly first configuration, step by step.
# Every system setting goes through Armbian's own tools (armbian-config, rk3318-config):
# this script only guides, it does not replace Armbian's defaults.
#   --yes             accept the recommended answer for every question (unattended run)
#   --dns MODE        dhcp (default) or dns4eu-protective|-child|-noads|-child-noads|-unfiltered
#   --apps LIST       apps to install, comma-separated (default asked; with --yes: homeassistant,wireguard)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

dns_mode='' apps=''
while (($#)); do
	case $1 in
	--yes) exec </dev/null ;; # ask() then takes every default
	--dns) dns_mode=${2:?--dns: missing value} && shift ;;
	--apps) apps=${2:?--apps: missing value} && shift ;;
	*) die "Unknown option: $1 (see the script header)" ;;
	esac
	shift
done
require_root
require_board
need_reboot=no

step() { printf '\n%s━━━ %s ━━━%s\n' "$C_INFO" "$*" "$C_OFF"; }

# Same edit rk3318-config does on the overlays= line, limited to the LED/display choice:
# every other overlay (wifi, eMMC, CPU) is kept.
set_led_overlay() {
	local current new
	current=$(sed -n 's/^overlays=//p' "$ARMBIAN_ENV")
	new=$(tr ' ' '\n' <<<"$current" | grep -v -e '^rk3318-box-led-conf' -e '^$' | tr '\n' ' ')
	new="${new}${YX_LED_OVERLAY}"
	[[ "$current" == "$new" ]] && return 1
	cp -a "$ARMBIAN_ENV" "$ARMBIAN_ENV.$(date +%Y%m%d-%H%M%S).bak"
	sed -i '/^overlays=/d' "$ARMBIAN_ENV"
	echo "overlays=$new" >>"$ARMBIAN_ENV"
}

step "1/7  Time zone"
tz=$(system_tz)
echo "Current time zone: $tz (the front-panel clock shows local time)."
if [[ $tz == Etc/UTC || $tz == UTC ]] && ask "Choose your time zone now (armbian-config)?" y; then
	if [[ -t 0 ]]; then armbian_cmd GTZ001; else warn "Unattended mode: time zone unchanged. Later: sudo armbian-config --cmd GTZ001"; fi
fi

step "2/7  Network name"
echo "Current name: $(hostname) — reachable as $(hostname).local if avahi is installed."
if ! dpkg -s avahi-daemon >/dev/null 2>&1 && ask "Install avahi (access through $(hostname).local)?" y; then
	armbian_cmd AVH001
fi
if [[ -t 0 ]] && ask "Change the box's name (armbian-config)?" n; then armbian_cmd HOS001; fi

step "3/7  Front-panel display"
if grep -q "$YX_LED_OVERLAY" "$ARMBIAN_ENV"; then
	ok "Overlay $YX_LED_OVERLAY already active."
elif [[ -t 0 ]] && ask "Open rk3318-config (Armbian tool)? Choose \"YX_RK3318 boards\" on the LED/display screen." y; then
	rk3318-config
	need_reboot=yes
elif ask "Enable the $YX_LED_OVERLAY overlay automatically (YX_RK3318, FD6551 chip)?" y; then
	set_led_overlay && need_reboot=yes
	ok "Overlay added to $ARMBIAN_ENV (a .bak copy was kept)."
fi

step "4/7  Box DNS servers"
cat <<TXT
By default, Armbian uses the DNS servers given by the internet router (DHCP).
DNS4EU (https://www.joindns4.eu, a European public service) offers 5 variants:
  1) protective    protection against malicious sites
  2) child         + parental control
  3) noads         + ad blocking
  4) child-noads   + parental control + ad blocking
  5) unfiltered    no filtering
TXT
if [[ -z $dns_mode && -t 0 ]]; then
	read -r -p "Choice: 0 = keep the DHCP DNS, 1 to 5 = DNS4EU [0] " answer
	case ${answer:-0} in
	1) dns_mode=dns4eu-protective ;; 2) dns_mode=dns4eu-child ;; 3) dns_mode=dns4eu-noads ;;
	4) dns_mode=dns4eu-child-noads ;; 5) dns_mode=dns4eu-unfiltered ;; *) dns_mode=dhcp ;;
	esac
fi
case ${dns_mode:-dhcp} in
dhcp)
	if [[ -f /etc/netplan/60-yx-dns.yaml ]]; then "$HERE/dns.sh" dhcp; else ok "DHCP DNS kept."; fi
	;;
dns4eu-*) "$HERE/dns.sh" dns4eu "${dns_mode#dns4eu-}" ;;
*) die "--dns: unknown value \"$dns_mode\"" ;;
esac

step "5/7  Automatic updates"
cat <<TXT
What may the box install on its own, every night?
  1) Docker Engine only (recommended): Docker updates itself without stopping the apps
     (live-restore); OS updates stay in your hands (sudo $HERE/update.sh) and the front
     display plays a short animation while some are waiting
  2) the whole system (Armbian defaults), with an automatic reboot when a kernel requires it
  3) nothing
The applications (containers) are never updated automatically: sudo $HERE/update.sh
TXT
"$HERE/auto-updates.sh" status || true
answer=1
if [[ -t 0 ]]; then read -r -p "Choice [1] " answer; fi
case ${answer:-1} in
2) "$HERE/auto-updates.sh" all ;; 3) "$HERE/auto-updates.sh" off ;; *) "$HERE/auto-updates.sh" docker ;;
esac
if [[ ${answer:-1} != [23] ]] && [[ -x /usr/local/sbin/yx-display ]]; then
	cat <<TXT
Animation shown on the display when OS updates are waiting (it alternates with the clock,
same brightness): curtain (suggested), k2000, equalizer, wave, rain, snake, pacman, random, off.
Try one any time: yx-display animate pacman 5
TXT
	alert=curtain
	if [[ -t 0 ]]; then read -r -p "Animation [curtain] " alert; fi
	/usr/local/sbin/yx-display update-alert "${alert:-curtain}" || /usr/local/sbin/yx-display update-alert curtain
	ok "Update alert: $(/usr/local/sbin/yx-display update-alert)"
fi

step "6/7  Applications"
cat <<TXT
  homeassistant  home automation (recommended)
  wireguard      remote access through a VPN
  adguardhome    ad blocking for the whole home — often unnecessary: the DNS4EU "noads"
                 variants do the same job without installing anything (docs/dns.md)
  musicassistant music server; shows DLNA-only speakers as AirPlay 2 speakers to
                 iPhones and Macs (docs/music-assistant.md)
TXT
want_app() { # want_app NAME DEFAULT
	if [[ -n $apps ]]; then [[ ,$apps, == *,$1,* ]]; else ask "Install $1?" "$2"; fi
}
for app in homeassistant:y wireguard:y adguardhome:n musicassistant:n; do
	if want_app "${app%:*}" "${app#*:}"; then
		"$HERE/apps/${app%:*}.sh" install || warn "${app%:*}: failed, see the messages above."
	fi
done

step "7/7  Summary"
"$HERE/tests/validate-apps.sh" || true
if [[ $need_reboot == yes ]]; then
	warn "Reboot required to enable the display."
	if [[ -t 0 ]] && ask "Reboot now?" y; then systemctl reboot; fi
	info "After the reboot: sudo $HERE/tests/validate-display.sh"
else
	info "Test the display: sudo $HERE/tests/validate-display.sh"
fi
