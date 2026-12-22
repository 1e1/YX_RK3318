#!/usr/bin/env bash
# install.sh — base installation of a YX_RK3318 box (H96 Max RK3318…) on a freshly flashed Armbian.
#   1. checks the board and Armbian, 2. updates the system the Armbian way (apt full-upgrade),
#   3. installs Docker through armbian-config (with live-restore), 4. installs the front display tools.
# It never touches users, passwords, network or Armbian defaults. Next step: ./first-config.sh
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

require_root
require_board
# shellcheck disable=SC1091
source /etc/armbian-release
ok "Armbian $VERSION ($BOARD_NAME, branch $BRANCH), kernel $(uname -r)"

info "Updating the system (apt update + full-upgrade)…"
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get -y full-upgrade
apt-get install -y --no-install-recommends curl ca-certificates
ok "System up to date."

ensure_docker
ok "Docker $(docker version --format '{{.Server.Version}}') ready (compose: $(docker compose version --short))."

enable_live_restore
ok "Docker live-restore enabled: containers keep running while Docker Engine is upgraded."

info "Installing the front display tool (yx-display)…"
install_display_tools
ok "yx-display services enabled (they start as soon as the display overlay is active)."

if [[ -f /var/run/reboot-required ]] || [[ "$(readlink -f /boot/Image)" != *"$(uname -r)"* ]]; then
	warn "A new kernel was installed: reboot required (sudo reboot)."
fi

echo
ok "Base installation complete."
info "Next step, the guided first configuration:  sudo $HERE/first-config.sh"
