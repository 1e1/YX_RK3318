# WireGuard: reach your home from outside (VPN)

This guide is for someone who has never installed a VPN. It explains how to turn the H96 Max box (YX_RK3318 board) into a WireGuard VPN server, then how to set up phones and computers to connect to it from anywhere.

## Contents

1. [What is this VPN for?](#1-what-is-this-vpn-for)
2. [Internet router prerequisites](#2-internet-router-prerequisites)
   - [Forward UDP port 51820](#21-forward-udp-port-51820)
   - [Fixed public IP or DynDNS name](#22-fixed-public-ip-or-dyndns-name)
   - [The CGNAT trap](#23-the-cgnat-trap-shared-public-ip)
3. [Installation](#3-installation)
4. [Get the client configurations](#4-get-the-client-configurations)
5. [Configure each device](#5-configure-each-device)
6. [Test](#6-test)
7. [Manage clients afterwards](#7-manage-clients-afterwards)
8. [Troubleshooting](#8-troubleshooting)
9. [Update, check status, remove](#9-update-check-status-remove)

Throughout this guide, `192.168.1.50` is an **example** address for the H96 box on the home network (written `<box-IP>`): replace it with the real one. To find it, on the box: `hostname -I` (the first number shown).

---

## 1. What is this VPN for?

Home Assistant, AdGuard Home and the other services of the H96 box are only reachable **from the home network**. This is deliberate: they are not exposed directly on the internet.

A **VPN** (virtual private network) creates an **encrypted tunnel** between a device outside (phone on 4G, computer at a hotel) and the home. Once the tunnel is open, the device behaves as if it were plugged in at home: it can open Home Assistant at its usual address.

```mermaid
flowchart LR
    T["Phone on 4G/5G<br/>(WireGuard app)"] -- "encrypted tunnel<br/>UDP 51820" --> I((Internet))
    I --> R["Internet router<br/>(UDP port 51820<br/>forwarded)"]
    R --> H["H96 box<br/>WireGuard server"]
    H --> HA["Home Assistant<br/>http://box-IP:8123"]
    H --> LAN["Rest of the<br/>home network"]
```

Things to know:

- Each authorised device ("client" or "peer") has **its own key**. A lost device can be removed without touching the others.
- In this setup, **all of the client's traffic** goes through the tunnel when it is active (web browsing included): on public WiFi, browsing therefore goes out through the home connection.
- The tunnel is only active when you turn it on in the WireGuard app (or automatically, if you set up the app to do so).
- Connected devices get an address in the VPN network `10.13.13.0/24` (for example `10.13.13.2`).

---

## 2. Internet router prerequisites

This is the trickiest step, and the cause of almost all failures. It is done **only once**.

### 2.1 Forward UDP port 51820

From the internet, only the internet router is visible. You have to tell it: "whatever arrives on UDP port 51820, send it to the H96 box".

Generic steps (menus differ by provider and model):

1. **First reserve a fixed IP** for the H96 box in the **DHCP** section of the internet router ("static lease", "reservation"). Otherwise forwarding will stop working the day the IP changes.
2. Open the internet router's interface (often `http://192.168.1.1` or `http://192.168.0.1`) and log in.
3. Look for a section such as **NAT / PAT**, **Port forwarding**, **Firewall** or **Network → Advanced**.
4. Create a rule:

```
┌ New port forwarding rule ─────────────────────────┐
│ Name            : [ wireguard        ]            │
│ Protocol        : [ UDP           ▾ ]             │
│ External port   : [ 51820 ]                       │
│ Internal port   : [ 51820 ]                       │
│ Device / IP     : [ 192.168.1.50     ]            │
│ Enabled         : [x]                             │
│                                          [ Save ] │
└───────────────────────────────────────────────────┘
```

5. Save. Careful: **UDP**, not TCP.

No other port needs to be opened. In particular, **do not open** Home Assistant's port 8123 to the internet: the whole point of the VPN is to avoid that.

### 2.2 Fixed public IP or DynDNS name

To reach the home, devices must know its **public address** (the internet router's address as seen from the internet).

- The script sets up the server in automatic mode: it detects the public address **when the service starts** and writes it into the client configurations.
- If the provider gives a **fixed public IP**: nothing else to do.
- If the public IP **changes** (the case with many consumer plans, often after the internet router restarts), the client configurations point to an old address and stop working. Solutions:
  - check in the provider's customer area whether a fixed IP is offered (often free, sometimes on request);
  - or use a **DynDNS name**: a free or paid service gives a name (such as `my-home.example-dyndns.net`) that automatically follows the public address. Many internet routers have a **DynDNS** / **Dynamic DNS** section to keep it up to date. The scripts in this repository do not set up DynDNS: if you use one, replace the IP address on the `Endpoint =` line of the client files with that name (keeping `:51820`).

To find the current public address: it is shown in the internet router's interface (**Status** / **Internet** section), or on a "what is my IP" site opened from home.

### 2.3 The CGNAT trap (shared public IP)

Some providers (common with some fibre providers, 4G/5G "home routers", satellite) **share a single public IP between several customers**: this is **CGNAT**. In that case, no port forwarding is possible and **this VPN cannot work** as is.

How to detect it:

1. Note the **WAN address** (or "internet IP address") shown in the internet router's interface.
2. Compare it with the address shown by a "what is my IP" site visited from home.

| Result | Meaning |
|---|---|
| Both addresses are identical | No CGNAT: the VPN can work |
| They are different | Probably CGNAT |
| The WAN address starts with `100.64.` to `100.127.`, or with `10.`, `172.16.`–`172.31.`, `192.168.` | CGNAT (or router behind another router) |

With CGNAT: ask the provider for a **dedicated public IP** ("full-stack IPv4", "fixed IP"). Many grant it on simple request from the customer area or customer service.

---

## 3. Installation

Prerequisite: the repository's base installation is done (`sudo ./install.sh`, see the [README](../README.md)). From the repository folder on the box (`/opt/yx-rk3318`), give the list of client devices:

```bash
cd /opt/yx-rk3318
sudo apps/wireguard.sh install phone,laptop
```

Rules for client names:

- **letters and digits only** (no space, no accent, no hyphen);
- separated by **commas** with no space;
- one name per device: for example `phone1,phone2,laptop,tablet`.

Without a list, the script asks for one (suggested value: `phone,laptop`). The list can then be changed at any time, client by client: see [section 7](#7-manage-clients-afterwards).

What the script does:

- it uses Armbian's official module (`armbian-config`, WireGuard module), which runs the server in a Docker container;
- it creates a configuration and a key pair **per client**;
- it listens on **UDP port 51820**;
- the data (server and client keys) is stored in `/armbian/wireguard/config`.

Example of the end of the output:

```
WireGuard server ready (UDP 51820). Clients: phone,laptop
To do on the internet router: forward UDP port 51820 to 192.168.1.50. Guide: docs/wireguard.md
QR codes to scan with the WireGuard app: sudo apps/wireguard.sh qrcode
```

The installation can also be chosen during `sudo ./first-config.sh` ("applications" step).

---

## 4. Get the client configurations

> **The configuration files contain private keys.** Anyone who has a client's file can get into the home network. **Never** send them by e-mail or messaging, do not put them on an online sharing service, do not publish them (and never add them to a git repository).

### For a phone or tablet: the QR code

In a terminal connected to the H96 box (SSH), enlarge the window then run:

```bash
sudo apps/wireguard.sh qrcode
```

A QR code is shown for each client, preceded by its name and the path of its file:

```
━━ peer_phone ━━  (file: /armbian/wireguard/config/peer_phone/peer_phone.conf)
█▀▀▀▀▀█ ▄▀▄ █▀█▄ █▀▀▀▀▀█
█ ███ █ ▀█▄▀▀ ▄  █ ███ █
█ ▀▀▀ █ █▀▄ ▀█▀▄ █ ▀▀▀ █
...
```

If the QR code is cut off or unreadable, enlarge the terminal window or reduce the font size, then run the command again. Clear the screen (`clear`) once the QR codes have been scanned.

### For a computer: the `.conf` file

Each client has its file: `/armbian/wireguard/config/peer_<name>/peer_<name>.conf`.

It belongs to the administrator: first copy it to a readable place, on the box:

```bash
sudo install -m 600 -o "$USER" /armbian/wireguard/config/peer_laptop/peer_laptop.conf ~/
```

Then, **from the computer** (macOS, Linux, or Windows with PowerShell), fetch it over SSH with `scp` (replace `user` with your account on the box):

```bash
scp user@rk3318-box.local:peer_laptop.conf .
```

Finally, **delete the copy** left on the box:

```bash
rm ~/peer_laptop.conf
```

Once the file has been imported into the computer's WireGuard app, delete it from the computer too (the app keeps its own copy).

---

## 5. Configure each device

The principle is the same everywhere: install the **official** WireGuard app, import the configuration (QR code or file), turn on the tunnel.

### Android

1. Install **WireGuard** (publisher: WireGuard Development Team) from the Play Store (or F-Droid).
2. Open the app → **+** button → **Scan from QR code**.
3. Scan the QR code of the client intended for this phone (for example `peer_phone`).
4. Give the tunnel a name (for example `home`).
5. Turn on the switch next to the tunnel. Android asks for permission to create a VPN: accept.

```
┌ WireGuard ──────────────────────┐
│  home                     [ ●] │
│                                 │
│                           ( + ) │
└─────────────────────────────────┘
```

### iPhone and iPad (iOS / iPadOS)

1. Install **WireGuard** (publisher: WireGuard Development Team) from the App Store.
2. Open it → **Add a tunnel** (or **+**) → **Create from QR code**.
3. Allow camera access and scan the QR code.
4. Give the tunnel a name (for example `home`).
5. Accept adding the VPN configuration (iOS asks for the device passcode or Face ID).
6. Turn on the tunnel's switch. The **VPN** icon appears in the status bar.

### macOS

1. Install **WireGuard** from the Mac App Store (publisher: WireGuard Development Team).
2. Open the app (icon in the menu bar) → **Import tunnel(s) from file…**.
3. Choose the `peer_laptop.conf` file fetched in [section 4](#for-a-computer-the-conf-file).
4. Accept adding the VPN configuration when macOS asks.
5. Click **Activate**.
6. Delete the `.conf` file from the folder it was copied to.

### Windows 10 and 11

1. Download the installer **from the official site** `https://www.wireguard.com/install/` and install it.
2. Open WireGuard → **Import tunnel(s) from file**.
3. Choose `peer_laptop.conf`.
4. Click **Activate**.
5. Delete the `.conf` file from the folder it was copied to.

```
┌ WireGuard ───────────────────────────────────────────┐
│ Tunnels          │ Interface: peer_laptop            │
│ ● peer_laptop    │  Status: Active                   │
│                  │  Addresses: 10.13.13.x/32         │
│                  │            [ Deactivate ]         │
│ [Import tunnel(s) from file ▾]                       │
└──────────────────────────────────────────────────────┘
```

### Linux

First install the tools (Debian/Ubuntu: `sudo apt install wireguard-tools`; Fedora: `sudo dnf install wireguard-tools`).

**`wg-quick` method** (command line):

```bash
sudo install -m 600 peer_laptop.conf /etc/wireguard/wg0.conf
rm peer_laptop.conf
sudo wg-quick up wg0       # open the tunnel
sudo wg show               # check
sudo wg-quick down wg0     # close the tunnel
```

To open it automatically at startup: `sudo systemctl enable --now wg-quick@wg0`.

Note: the configuration contains a `DNS = 10.13.13.1` line: inside the tunnel, the device uses the box's DNS. If the box is set to DNS4EU "ad blocking" ([DNS](dns.md)), ad blocking therefore follows the device even on 4G.

On some Linux distributions, `wg-quick` needs the `resolvconf` (or `openresolv`) package to apply the `DNS =` line; an error message says so.

**NetworkManager method** (Ubuntu, Fedora, Mint desktop…):

```bash
nmcli connection import type wireguard file peer_laptop.conf
rm peer_laptop.conf
nmcli connection up peer_laptop      # open
nmcli connection down peer_laptop    # close
```

The connection name is the file name without `.conf`. It then appears in the desktop's network menu. By default, NetworkManager may reactivate it automatically at startup: `nmcli connection modify peer_laptop connection.autoconnect no` prevents that.

### Others (router, NAS, TV box…)

Many routers (for example those running OpenWrt, some consumer routers) and NAS devices offer a **WireGuard client**: look for a **VPN → WireGuard → Client** section and **import the `.conf` file** of a client dedicated to that device (give it its own name, see [section 7](#7-manage-clients-afterwards)). Labels depend heavily on the manufacturer.

---

## 6. Test

The test must be done **from outside**: from the home WiFi, it proves nothing.

1. On the phone, **turn off WiFi** to switch to 4G/5G.
2. Open the WireGuard app and **turn on the tunnel**.
3. In the phone's browser, open `http://<box-IP>:8123` (for example `http://192.168.1.50:8123`). The Home Assistant login page should appear.
4. Turn off the tunnel, reload the page: it should no longer open. This proves that access really goes through the VPN.

Note: on 4G, the name `rk3318-box.local` generally does not work through the VPN; use the IP address. In the Home Assistant mobile app, enter the same address `http://<box-IP>:8123`.

On the H96 box side, check that the client has established the link ("handshake"):

```bash
sudo apps/wireguard.sh status
```

```
WireGuard: running — clients: phone,laptop
   phone: last connection 2026-01-15 18:42:07
   laptop: never connected
```

- A **recent date**: this client is connected (or was at that date).
- **never connected**: this client has never established a link yet.

In the client's WireGuard app, the tunnel detail screen also shows "Latest handshake" and received/sent data counters: if "received" stays at 0, the link is not established.

---

## 7. Manage clients afterwards

A "client" is a device allowed to connect. Each client has its name, its keys and its QR code.

| Need | Command |
|---|---|
| List client names | `sudo apps/wireguard.sh list` |
| Add a client | `sudo apps/wireguard.sh add tablet` |
| Show the QR code of a single client | `sudo apps/wireguard.sh qrcode tablet` |
| Show all QR codes | `sudo apps/wireguard.sh qrcode` |
| Rename a client | `sudo apps/wireguard.sh rename tablet livingRoomTablet` |
| Delete a client (lost, sold, stolen) | `sudo apps/wireguard.sh delete tablet` |
| See who connected and when | `sudo apps/wireguard.sh status` |

Names contain only letters and digits (no space, hyphen or accent).

```mermaid
flowchart LR
    A["add tablet"] --> S["The server is recreated<br/>with the new list<br/>(VPN down ~30 s)"]
    R["rename tablet livingRoomTablet"] --> S
    D["delete tablet"] --> X["Keys of 'tablet'<br/>erased first"] --> S
    S --> V["The script waits until the<br/>server configuration<br/>lists exactly these clients"]
```

- **Add**: existing clients keep their keys, they have nothing to redo. The new one gets
  its configuration: scan `qrcode tablet`.
- **Rename**: the client keeps the **same keys** and the same address in the tunnel. Nothing to redo
  on the device, only the name changes on the box side (the name shown in the device's app
  stays the one chosen at import).
- **Delete**: the client's keys are erased **before** the server is recreated. The device
  therefore can no longer connect, even if it keeps its old configuration. The script checks this and
  reports it if the client still appears in the server configuration. The last client cannot
  be deleted this way: to remove the VPN, use `remove` (section 9).
- Each operation recreates the server: running tunnels are cut for about thirty seconds,
  then the devices reconnect on their own.

In case of **theft**, delete the client, then also change the passwords of the services reachable
through the VPN (Home Assistant).

---

## 8. Troubleshooting

```mermaid
flowchart TD
    A[The tunnel is on<br/>but nothing works] --> B{status: recent<br/>handshake for this client?}
    B -- "never / old" --> C[The client does not reach the home]
    C --> C1[UDP 51820 forwarded<br/>to the right IP?]
    C --> C2[CGNAT?<br/>see 2.3]
    C --> C3[Public IP changed?<br/>see 2.2]
    C --> C4[Tested from outside<br/>and not from the home WiFi?]
    B -- "yes, recent" --> D[The tunnel works,<br/>traffic does not get through]
    D --> D1[Restart the server:<br/>sudo apps/wireguard.sh update]
    D --> D2[Check:<br/>sudo docker logs wireguard]
```

| Symptom | Likely cause | Solution |
|---|---|---|
| `status` shows "never" for the client | Port forwarding missing or wrong | Check the rule: **UDP**, port **51820**, to the **current** IP of the H96 box |
| Still "never" despite correct forwarding | CGNAT | See [section 2.3](#23-the-cgnat-trap-shared-public-ip) |
| Used to work, stopped after the internet router restarted | The public IP changed | See [section 2.2](#22-fixed-public-ip-or-dyndns-name); check the client's `Endpoint =` line |
| Recent handshake but no page opens (neither internet nor Home Assistant) | Routing or DNS problem inside the tunnel | `sudo docker logs --tail 50 wireguard`; restart the service with `sudo apps/wireguard.sh update` |
| Recent handshake, internet works, but not `http://<box-IP>:8123` | Wrong address or Home Assistant stopped | Check the IP; `sudo apps/homeassistant.sh status` |
| The QR code does not scan | Window too small | Enlarge the terminal or reduce the font, run `qrcode` again |
| `Invalid names` during installation | Space, hyphen or accent in a name | Letters and digits only, separated by commas |

Some networks (corporate or hotel WiFi) block unusual UDP ports: if the VPN works on 4G but not on a particular WiFi, that network is probably the cause.

---

## 9. Update, check status, remove

From `/opt/yx-rk3318` on the box:

```bash
sudo apps/wireguard.sh status   # running? client list, latest handshakes
sudo apps/wireguard.sh qrcode [name]   # show the QR codes again (all, or a single one)
sudo apps/wireguard.sh update   # latest server version (clients and keys kept)
sudo apps/wireguard.sh remove   # removes the server (keys kept in /armbian/wireguard/config)
```

After removing it, remember to **delete the UDP port 51820 forwarding rule** in the internet router, and to delete the tunnel in the devices' WireGuard apps. To also permanently erase the keys: `sudo rm -r /armbian/wireguard/config` (irreversible: all devices will have to be set up again after a reinstall).

The system itself is updated with the usual Armbian method:

```bash
sudo apt update && sudo apt full-upgrade
```

See also: [AdGuard Home](adguard-home.md) and the [README](../README.md) of the repository.
