#!/usr/bin/env bash
# update.sh — updates everything, by hand, in one command:
#   1. the system the Armbian way (apt update + full-upgrade: Armbian, Debian, Docker engine),
#   2. the containers of the installed apps (Home Assistant, WireGuard, AdGuard Home, Music Assistant),
#   3. the front display tool from this repository.
# Automatic updates are a separate choice: sudo ./auto-updates.sh docker|all|off (see docs/installation.md);
# containers are never updated automatically: read the Home Assistant release notes first.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

require_root
require_board

if [[ -d $HERE/.git ]]; then
	info "Updating this repository (git pull)…"
	git -C "$HERE" pull --ff-only || warn "git pull failed: repository modified locally?"
fi

info "System (apt update + full-upgrade)…"
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get -y full-upgrade

if [[ -x /usr/local/sbin/yx-display ]]; then
	install_display_tools
	ok "Display tools up to date."
fi

for app in homeassistant wireguard adguardhome musicassistant; do
	if docker inspect "$app" >/dev/null 2>&1; then
		info "Application $app…"
		"$HERE/apps/$app.sh" update || warn "$app: update failed."
	fi
done
docker image prune -f >/dev/null

"$HERE/tests/validate-apps.sh" || true
if [[ -f /var/run/reboot-required ]] || [[ "$(readlink -f /boot/Image)" != *"$(uname -r)"* ]]; then
	warn "A new kernel was installed: reboot the box (sudo reboot)."
fi
ok "Updates complete."
