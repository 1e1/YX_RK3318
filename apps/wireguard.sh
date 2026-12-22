#!/usr/bin/env bash
# WireGuard — VPN server to reach the home network (and Home Assistant) from outside.
# Installed by Armbian's own module (armbian-config WRG001 = module_wireguard server):
# linuxserver/wireguard container, UDP port 51820, one configuration + QR code per "peer".
# Data (server and client keys): /armbian/wireguard/config — never commit or share it.
#
# Usage: sudo apps/wireguard.sh install [clients]     clients: comma-separated, letters and digits only
#        sudo apps/wireguard.sh list                  client names, one per line
#        sudo apps/wireguard.sh add NAME | delete NAME | rename OLD NEW
#        sudo apps/wireguard.sh qrcode [NAME]
#        sudo apps/wireguard.sh update|status|remove
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

CONF_DIR="$SOFTWARE_FOLDER/wireguard/config"
DEFAULT_PEERS=phone,laptop

current_peers() {
	docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' wireguard 2>/dev/null | sed -n 's/^PEERS=//p'
}

valid_name() {
	[[ $1 =~ ^[a-zA-Z0-9]+$ ]] || die "Invalid name: \"$1\" (letters and digits only)."
}

has_peer() { [[ ,$(current_peers), == *,$1,* ]]; }

# Recreates the server with this client list through Armbian's module. Existing keys are kept.
set_peers() {
	info "armbian-config: module_wireguard server $1"
	armbian-config --api module_wireguard server "$1" </dev/null # no prompt waits for a keyboard
	container_running wireguard || die "The wireguard container is not running: docker logs wireguard"
	# Armbian's module returns before the container has rebuilt the server configuration
	# (~20 s later): wait until wg0.conf lists exactly these clients.
	local want _
	want=$(tr ',' '\n' <<<"$1" | sort | paste -sd, -)
	for _ in $(seq 1 90); do
		[[ "$(sed -n 's/^# peer_//p' "$CONF_DIR/wg_confs/wg0.conf" 2>/dev/null | sort | paste -sd, -)" == "$want" ]] && return 0
		sleep 1
	done
	die "The server did not pick up the clients \"$1\" within 90 s: docker logs wireguard"
}

cmd_list() { tr ',' '\n' <<<"$(current_peers)"; }

cmd_add() {
	require_root
	local name=${1:?Usage: $0 add NAME}
	valid_name "$name"
	has_peer "$name" && die "Client \"$name\" already exists."
	set_peers "$(current_peers),$name"
	ok "Client \"$name\" added. Its QR code: sudo $0 qrcode $name"
}

cmd_delete() {
	require_root
	local name=${1:?Usage: $0 delete NAME} rest
	has_peer "$name" || die "Unknown client: \"$name\". Clients: $(current_peers)"
	rest=$(tr ',' '\n' <<<"$(current_peers)" | grep -vx "$name" | paste -sd, -)
	[[ -n $rest ]] || die "Cannot delete the last client: use \"$0 remove\" to remove the VPN."
	ask "Delete \"$name\"? Its device will no longer be able to connect." y || die "Aborted."
	# The container rebuilds the server from the peer_* folders still present: remove it first.
	local trash
	trash=$(mktemp -d "$CONF_DIR/../.deleted.XXXXXX")
	docker stop wireguard >/dev/null
	mv "$CONF_DIR/peer_$name" "$trash/"
	if ! set_peers "$rest"; then
		mv "$trash/peer_$name" "$CONF_DIR/"
		die "Failed: client \"$name\" put back."
	fi
	rm -rf "$trash" # its keys are revoked for good
	grep -q "peer_$name\$" "$CONF_DIR/wg_confs/wg0.conf" && die "\"$name\" is still listed in wg0.conf: docker logs wireguard"
	ok "Client \"$name\" deleted, keys erased."
}

cmd_rename() {
	require_root
	local old=${1:?Usage: $0 rename OLD NEW} new=${2:?Usage: $0 rename OLD NEW} f
	has_peer "$old" || die "Unknown client: \"$old\". Clients: $(current_peers)"
	valid_name "$new"
	has_peer "$new" && die "Client \"$new\" already exists."
	docker stop wireguard >/dev/null
	mv "$CONF_DIR/peer_$old" "$CONF_DIR/peer_$new"
	for f in "$CONF_DIR/peer_$new"/*"peer_$old"*; do mv "$f" "${f//peer_$old/peer_$new}"; done
	set_peers "$(tr ',' '\n' <<<"$(current_peers)" | sed "s/^$old\$/$new/" | paste -sd, -)"
	ok "Client \"$old\" renamed \"$new\": same keys, nothing to redo on the device."
}

cmd_install() {
	require_root
	require_board
	ensure_docker
	local peers=${1:-}
	if [[ -z $peers ]]; then
		peers=$(current_peers)
		peers=${peers:-$DEFAULT_PEERS}
		if [[ -t 0 ]]; then
			read -r -p "Client devices (letters and digits, comma-separated) [$peers]: " answer
			peers=${answer:-$peers}
		fi
	fi
	[[ $peers =~ ^[a-zA-Z0-9]+(,[a-zA-Z0-9]+)*$ ]] || die "Invalid names: \"$peers\" (letters and digits only)."
	# Existing keys are kept: the container only generates the peers it does not know yet.
	set_peers "$peers"
	ok "WireGuard server ready (UDP 51820). Clients: $peers"
	warn "To do on the internet router: forward UDP port 51820 to $(lan_ip). Guide: docs/wireguard.md"
	info "QR codes to scan with the WireGuard app: sudo $0 qrcode"
}

cmd_qrcode() {
	require_root
	local conf pattern="peer_*/peer_*.conf"
	if [[ -n ${1:-} ]]; then
		has_peer "$1" || die "Unknown client: \"$1\". Clients: $(current_peers)"
		pattern="peer_$1/peer_$1.conf"
	fi
	for conf in "$CONF_DIR"/$pattern; do
		[[ -f $conf ]] || die "No client found in $CONF_DIR."
		printf '\n%s━━ %s ━━%s  (file: %s)\n' "$C_INFO" "$(basename "$conf" .conf)" "$C_OFF" "$conf"
		docker exec wireguard qrencode -t ansiutf8 <"$conf"
	done
}

cmd_update() {
	require_root
	local peers
	peers=$(current_peers)
	[[ -n $peers ]] || die "WireGuard is not installed."
	docker pull lscr.io/linuxserver/wireguard:latest
	set_peers "$peers"
	ok "WireGuard updated (clients kept: $peers)."
}

cmd_status() {
	if container_running wireguard; then
		ok "WireGuard: running — clients: $(current_peers)"
		local dir name pub ts
		for dir in "$CONF_DIR"/peer_*/; do
			name=$(basename "$dir")
			name=${name#peer_}
			pub=$(cat "$dir/publickey-peer_$name" 2>/dev/null) || continue
			ts=$(docker exec wireguard wg show wg0 latest-handshakes 2>/dev/null | awk -v k="$pub" '$1 == k {print $2}')
			if [[ ${ts:-0} -gt 0 ]]; then
				echo "   $name: last connection $(date -d "@$ts" '+%F %T')"
			else
				echo "   $name: never connected"
			fi
		done
	else
		warn "WireGuard: stopped."
		return 1
	fi
}

cmd_remove() {
	require_root
	armbian_cmd WRG003
	ok "WireGuard removed (keys kept in $CONF_DIR)."
}

case "${1:-}" in
install) cmd_install "${2:-}" ;;
list | update | status | remove) "cmd_$1" ;;
add | delete | qrcode) "cmd_$1" "${2:-}" ;;
rename) cmd_rename "${2:-}" "${3:-}" ;;
*) die "Usage: $0 install [clients] | list | add NAME | delete NAME | rename OLD NEW | qrcode [NAME] | update | status | remove" ;;
esac
