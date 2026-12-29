# YX_RK3318 — Armbian, Home Assistant, AdGuard Home, WireGuard and front-panel display

Turn an **H96 Max RK3318** TV box (motherboard printed `YX_RK3318`, and its clones) into a small, clean home-automation server:
up-to-date Armbian, Home Assistant, a DNS of your choice (DHCP or the European public DNS4EU service, which can block ads), remote access through a VPN, and the **front-panel LED display** showing the time (plus a few animations, and a reminder when OS updates are waiting).

```mermaid
flowchart LR
    subgraph Box["H96 Max RK3318 box — Armbian (Debian 13)"]
        HA["Home Assistant<br/>:8123"]
        DNS["dns.sh<br/>DHCP or DNS4EU"]
        WG["WireGuard<br/>UDP :51820"]
        LED["Front-panel display<br/>88:88 + icons"]
    end
    DNS -- "DNS-over-TLS" --> EU["DNS4EU<br/>(ad-blocking variant…)"]
    Maison["Computers, phones,<br/>TVs at home"] -- "browser / app" --> HA
    Dehors["Phone on 4G"] -- "VPN tunnel" --> WG --> HA
```

## Principle: build on Armbian, don't work around it

| Component | How it is installed | Why |
|---|---|---|
| System | Armbian `rk3318-box` image, updates with `apt full-upgrade` | official Armbian method |
| Board and display | `rk3318-config` → "YX_RK3318 boards" (overlay `rk3318-box-led-conf5`) | Armbian tool for this board |
| Docker | `armbian-config --cmd CON001` | Armbian module |
| DNS | `dns.sh`: DHCP (default) or DNS4EU, through a separate netplan file | netplan is Armbian's network tool; its own files are left untouched |
| AdGuard Home (optional) | `armbian-config --cmd ADG001` | Armbian module (frees port 53 cleanly); often unnecessary with DNS4EU "ad blocking" |
| WireGuard | `armbian-config` module `wireguard server` | Armbian module |
| Music Assistant (optional) | Container (docker compose, official image) | no Armbian module; same update path as Home Assistant |
| Home Assistant | **Container** (docker compose, official image) | the Armbian module installs *Supervised*, [no longer supported by Home Assistant since 2025.12](https://www.home-assistant.io/blog/2025/05/22/deprecating-core-and-supervised-installation-methods-and-32-bit-systems/); only HA OS and Container are |
| Display | official `tm16xx` kernel driver + a small clock service | no out-of-tree driver to compile |

No login, password or key is stored in this repository: you create them on the box at first launch.

## Quick start

On a box already flashed with Armbian ([full installation guide](docs/installation.md)):

```bash
sudo apt install -y git
sudo git clone https://github.com/1e1/YX_RK3318 /opt/yx-rk3318
sudo /opt/yx-rk3318/install.sh        # base: updates, Docker (live-restore), display tool
sudo /opt/yx-rk3318/first-config.sh   # guided: time zone, network name, display, DNS, automatic updates, apps
```

```mermaid
flowchart TD
    A[Flash Armbian to a microSD card] --> B[First boot<br/>Armbian wizard: password, user]
    B --> C[armbian-install<br/>copy to the eMMC]
    C --> D[install.sh]
    D --> E[first-config.sh]
    E --> F{Reboot}
    F --> G[tests/validate-display.sh<br/>tests/validate-apps.sh]
```

## Repository contents

| File | Purpose |
|---|---|
| [`install.sh`](install.sh) | base installation from a fresh Armbian |
| [`first-config.sh`](first-config.sh) | guided first configuration (`--yes`, `--dns`, `--apps`: no questions) |
| [`update.sh`](update.sh) | updates everything at once: system, this repository, `yx-display`, containers |
| [`auto-updates.sh`](auto-updates.sh) | what updates itself every night: `status`, `docker` (Docker Engine only, recommended), `all` (Armbian defaults), `off` |
| [`dns.sh`](dns.sh) | the box's DNS: `status`, `dhcp`, `dns4eu protective\|child\|noads\|child-noads\|unfiltered` |
| [`apps/homeassistant.sh`](apps/homeassistant.sh) | Home Assistant: `install`, `update`, `status`, `remove` (migrates an existing Supervised install) |
| [`apps/adguardhome.sh`](apps/adguardhome.sh) | AdGuard Home (optional): `install`, `update`, `status`, `remove` |
| [`apps/musicassistant.sh`](apps/musicassistant.sh) | Music Assistant (optional, shows DLNA speakers as AirPlay 2): `install [stable\|beta]`, `update`, `status`, `remove` |
| [`apps/wireguard.sh`](apps/wireguard.sh) | WireGuard: `install [clients]`, `list`, `add`, `delete`, `rename`, `qrcode [name]`, `update`, `status`, `remove` |
| [`display/yx-display`](display/yx-display) | display command: `mode`, `show [--blink]`, `blink`, `rotate`, `animate`, `demo`, `update-alert`, `icon`, `brightness`, `on`, `off`, `status`… — `yx-display help`; usable from Home Assistant |
| [`tests/validate-display.sh`](tests/validate-display.sh) | display validation tests (automatic, `--interactive` for the visual checks) |
| [`tests/validate-apps.sh`](tests/validate-apps.sh) | checks that the applications respond |
| [`tests/unit/`](tests/unit) | unit tests of `yx-display` on a fake sysfs (GitHub CI) |

## Documentation

| Guide | For whom, for what |
|---|---|
| [Installation from scratch](docs/installation.md) | flashing Armbian, first login, copying to the eMMC, scripts, automatic and manual updates |
| [Home Assistant](docs/home-assistant.md) | first steps, integrations, automations, mobile app, backups |
| [DNS: DHCP or DNS4EU](docs/dns.md) | choosing the DNS for the box and the home, blocking ads without installing anything |
| [AdGuard Home](docs/adguard-home.md) | optional: customisable blocking, per-device statistics |
| [Music Assistant](docs/music-assistant.md) | optional: play from an iPhone or a Mac (AirPlay 2) to speakers that only speak DLNA; reconfiguring, updating |
| [WireGuard](docs/wireguard.md) | remote access: port forwarding, Mac, Windows, Linux, Android, iOS clients… |
| [Front-panel display](docs/display.md) | default configuration, `yx-display` command, animations, OS updates alert, control from Home Assistant (examples), tests |

## Tested hardware

| | |
|---|---|
| Box | H96 Max RK3318, `YX_RK3318` board, 4 GB RAM, 32 GB eMMC, AP6330 WiFi |
| Display | FD6551, 4 digits + colon + 6 icons (overlay `rk3318-box-led-conf5`) |
| System | Armbian 26.11 (Debian 13 trixie), kernel 6.18 `current` |

Other RK3318 boxes wire their display differently: see [Display → other variants](docs/display.md#the-other-board-variants).

---
*Scripts and documentation written by AI (Claude Code · Opus 5.5), tried on a real box, not reviewed by a human.*
