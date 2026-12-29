#!/usr/bin/env bash
# validate-apps.sh — checks that the installed apps answer, run ON the box (sudo).
# Exit code = number of failed checks. Apps that are not installed are skipped.
set -uo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

fail=0
run() { "$@" || fail=$((fail + 1)); }

run bash -c 'docker info >/dev/null 2>&1' && ok "Docker is responding."
for app in homeassistant adguardhome wireguard musicassistant; do
	if docker inspect "$app" >/dev/null 2>&1; then
		run "$HERE/apps/$app.sh" status
	else
		info "$app: not installed (skipped)."
	fi
done
if container_running adguardhome && [[ -s $SOFTWARE_FOLDER/adguardhome/confdir/AdGuardHome.yaml ]]; then
	if getent ahostsv4 example.com >/dev/null && timeout 5 bash -c "exec 3<>/dev/tcp/$(lan_ip)/53"; then
		ok "AdGuard Home: DNS port 53 open on $(lan_ip)."
	else
		warn "AdGuard Home: DNS port 53 is not responding."
		fail=$((fail + 1))
	fi
fi
if container_running wireguard; then
	if grep -q ':51820 ' <<<"$(ss -uln)"; then ok "WireGuard: UDP port 51820 open on the box."; else
		warn "WireGuard: UDP port 51820 closed."
		fail=$((fail + 1))
	fi
fi
exit "$fail"
