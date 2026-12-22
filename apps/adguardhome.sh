#!/usr/bin/env bash
# AdGuard Home — network-wide ad and tracker blocking (DNS).
# Installed by Armbian's own module (armbian-config ADG001), which also frees port 53 from
# systemd-resolved. Data: /armbian/adguardhome.
#
# Usage: sudo apps/adguardhome.sh install|update|status|remove
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

cmd_install() {
	require_root
	require_board
	ensure_docker
	if container_running adguardhome; then
		ok "AdGuard Home is already installed."
	else
		armbian_cmd ADG001
	fi
	wait_http "http://localhost:3000" 120 || wait_http "http://localhost:80" 30 ||
		die "AdGuard Home is not responding: docker logs adguardhome"
	if [[ ! -s $SOFTWARE_FOLDER/adguardhome/confdir/AdGuardHome.yaml ]]; then
		info "First-time setup to do in the browser: http://$(lan_ip):3000"
		info "Keep the suggested ports for the web interface (80) and DNS (53). Guide: docs/adguard-home.md"
	fi
	ok "AdGuard Home ready. DNS to give to devices: $(lan_ip)"
}

cmd_update() {
	require_root
	# Armbian's way: remove the container and image (data kept), then reinstall the latest image.
	armbian_cmd ADG002
	armbian_cmd ADG001
	ok "AdGuard Home updated."
}

cmd_status() {
	if container_running adguardhome; then
		if [[ -s $SOFTWARE_FOLDER/adguardhome/confdir/AdGuardHome.yaml ]]; then
			ok "AdGuard Home: running — http://$(hostname).local (DNS: $(lan_ip))"
		else
			warn "AdGuard Home: running, setup wizard to complete — http://$(lan_ip):3000"
		fi
	else
		warn "AdGuard Home: stopped."
		return 1
	fi
}

cmd_remove() {
	require_root
	armbian_cmd ADG002
	ok "AdGuard Home removed (data kept). Remember to set the internet router's DNS back."
}

case "${1:-}" in
install | update | status | remove) "cmd_$1" ;;
*) die "Usage: $0 install|update|status|remove" ;;
esac
