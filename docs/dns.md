# DNS: choosing a filtering "directory" with DNS4EU

This guide is for someone who has never set up a DNS server. It explains how to use **DNS4EU**, the European public DNS service, first for the H96 Max box (YX_RK3318 board) with the `dns.sh` script, then for the other devices in the home. Finally, it compares DNS4EU and [AdGuard Home](adguard-home.md).

## Contents

1. [The idea in two minutes](#1-the-idea-in-two-minutes)
2. [The five DNS4EU variants](#2-the-five-dns4eu-variants)
3. [Part 1: the box itself (`dns.sh`)](#3-part-1-the-box-itself-dnssh)
4. [Part 2: the other devices in the home](#4-part-2-the-other-devices-in-the-home)
   - [A. For the whole home (internet router)](#a-for-the-whole-home-via-the-internet-router)
   - [B. Device by device](#b-device-by-device)
5. [Check that it works](#5-check-that-it-works)
6. [Part 3: DNS4EU or AdGuard Home?](#6-part-3-dns4eu-or-adguard-home)
7. [Troubleshooting](#7-troubleshooting)

Throughout this guide, `192.168.1.50` is an **example** address for the H96 box (written `<box-IP>`). The examples use the **noads** variant (ad blocking); replace it with the variant you choose.

---

## 1. The idea in two minutes

When a device wants to open `example.com`, it first asks a **DNS server**: "what is the address of example.com?". It is the directory of the internet. By default, this directory is the internet provider's one, announced automatically by the internet router (**DHCP**).

**DNS4EU** is a public directory, backed by the European Union, intended for individuals (the official site states that it is not suitable for organisations, because of a rate limit). Depending on the variant chosen, it refuses to give the address of malicious sites, adult sites or ad networks.

```mermaid
sequenceDiagram
    participant A as Device (phone, PC, H96 box…)
    participant D as DNS4EU (noads variant)

    A->>D: Address of example.com?
    D-->>A: 93.184.x.x (allowed)
    Note over A: The page is displayed

    A->>D: Address of doubleclick.net?
    Note over D: Known advertising domain
    D-->>A: 0.0.0.0 (blocked)
    Note over A: The ad does not load
```

Advantage: nothing to install, nothing to maintain. Limits: the blocklist is DNS4EU's, **it cannot be changed**, and it does not block every advertising domain.

---

## 2. The five DNS4EU variants

Source: [joindns4.eu/for-public](https://www.joindns4.eu/for-public). All variants except "unfiltered" block known malicious sites (phishing, malware).

| Variant (`dns.sh` name) | What is blocked | IPv4 | IPv6 | Hostname (encrypted DNS DoT / Android Private DNS) | DoH address |
|---|---|---|---|---|---|
| `protective` | malicious sites | `86.54.11.1`<br/>`86.54.11.201` | `2a13:1001::86:54:11:1`<br/>`2a13:1001::86:54:11:201` | `protective.joindns4.eu` | `https://protective.joindns4.eu/dns-query` |
| `child` | + adult content (parental control) | `86.54.11.12`<br/>`86.54.11.212` | `2a13:1001::86:54:11:12`<br/>`2a13:1001::86:54:11:212` | `child.joindns4.eu` | `https://child.joindns4.eu/dns-query` |
| `noads` | + ads | `86.54.11.13`<br/>`86.54.11.213` | `2a13:1001::86:54:11:13`<br/>`2a13:1001::86:54:11:213` | `noads.joindns4.eu` | `https://noads.joindns4.eu/dns-query` |
| `child-noads` | + parental control + ads | `86.54.11.11`<br/>`86.54.11.211` | `2a13:1001::86:54:11:11`<br/>`2a13:1001::86:54:11:211` | `child-noads.joindns4.eu` | `https://child-noads.joindns4.eu/dns-query` |
| `unfiltered` | nothing | `86.54.11.100`<br/>`86.54.11.200` | `2a13:1001::86:54:11:100`<br/>`2a13:1001::86:54:11:200` | `unfiltered.joindns4.eu` | `https://unfiltered.joindns4.eu/dns-query` |

Each variant has **two IPv4 addresses**: the first as primary DNS, the second as secondary DNS.

### Which one to choose?

```mermaid
flowchart TD
    Q1{Do children use<br/>the devices?}
    Q1 -- Yes --> Q2{Also block<br/>ads?}
    Q2 -- Yes --> CN[child-noads]
    Q2 -- No --> C[child]
    Q1 -- No --> Q3{Block ads?}
    Q3 -- Yes --> N[noads]
    Q3 -- No --> Q4{Does filtering get in the way<br/>of a specific use?}
    Q4 -- No --> P[protective]
    Q4 -- Yes --> U[unfiltered]
```

- **General case**: `noads` (protection + fewer ads).
- **Children at home**: `child-noads`, or `child` if ads are not a problem.
- **A legitimate site or app is broken by ad blocking**: `protective`.
- `unfiltered` offers no protection: only useful for troubleshooting or a specific need.

---

## 3. Part 1: the box itself (`dns.sh`)

The `dns.sh` script, at the root of the repository, sets **the DNS of the H96 box only** (and therefore that of Home Assistant and of the WireGuard clients, see below). It changes **nothing** for the other devices in the home: that is the subject of [part 2](#4-part-2-the-other-devices-in-the-home).

### The commands

From the repository folder on the box:

```bash
cd /opt/yx-rk3318
sudo ./dns.sh status                 # current mode and servers in use
sudo ./dns.sh dns4eu noads           # switch to DNS4EU, noads variant
sudo ./dns.sh dhcp                   # go back to the internet router's DNS (Armbian default)
```

Accepted variants: `protective`, `child`, `noads`, `child-noads`, `unfiltered`.

The same choice is offered during `sudo ./first-config.sh`, at the "Box DNS servers" step: `0` = DHCP DNS (default choice), `1` to `5` = a DNS4EU variant. In non-interactive mode: option `--dns dhcp` or `--dns dns4eu-<variant>` (for example `--dns dns4eu-noads`).

Actual `status` output on a box on WiFi set to "noads" (interface names vary):

```
Mode: DNS4EU noads — protection + ad blocking
Global: 86.54.11.13#noads.joindns4.eu 86.54.11.213#noads.joindns4.eu
        2a13:1001::86:54:11:13#noads.joindns4.eu
        2a13:1001::86:54:11:213#noads.joindns4.eu
Link 3 (wlan0): 86.54.11.13 86.54.11.213 2a13:1001::86:54:11:13
        2a13:1001::86:54:11:213
```

### What the script changes

```mermaid
flowchart LR
    S["sudo ./dns.sh dns4eu noads"] --> F1["/etc/netplan/60-yx-dns.yaml<br/>DNS4EU on each interface,<br/>DHCP DNS ignored"]
    S --> F2["/etc/systemd/resolved.conf.d/60-yx-dns.conf<br/>DNS-over-TLS 'opportunistic'"]
    F1 --> V{"Does netplan accept<br/>the file?"}
    V -- No --> R["Nothing is changed"]
    V -- Yes --> A["Apply, resolution test,<br/>restart of the Docker containers"]
```

- **Only two files**, created next to Armbian's: Armbian's network files are **not modified**.
  - `/etc/netplan/60-yx-dns.yaml`: sets the DNS4EU addresses (IPv4 and IPv6) for WiFi and Ethernet, and asks to ignore the DNS servers announced by the internet router.
  - `/etc/systemd/resolved.conf.d/60-yx-dns.conf`: enables **DNS-over-TLS in "opportunistic" mode**: queries are encrypted when the network allows it, and fall back to plain text otherwise (rather than cutting internet access).
- **Safety**: the netplan file is checked before being applied. If it is rejected, nothing is changed.
- **Test**: the script then checks that name resolution works. If not, it stops and shows the command to roll back.
- **Short interruption**: Docker copies the box's DNS settings when each container starts. The script therefore restarts the running containers: **Home Assistant is unavailable for about a minute**, and the WireGuard VPN drops briefly.

If AdGuard Home is installed, the script says so: in that case, it is better to set DNS4EU as the upstream server in AdGuard Home (see [part 3](#6-part-3-dns4eu-or-adguard-home)).

### Changing variant

A single command, with the new variant. For example, to switch from "noads" to
"child-noads" (adding parental control):

```bash
sudo /opt/yx-rk3318/dns.sh dns4eu child-noads
```

The command simply replaces the previous variant. Nothing needs to be undone first. You can also
run `sudo /opt/yx-rk3318/first-config.sh` again and choose another variant at the DNS step. To
check the result: `sudo /opt/yx-rk3318/dns.sh status` (first line: "Mode: DNS4EU child-noads…").

Other devices set up by hand (internet router, phone with "Private DNS"…) do not follow: their
addresses or hostname must be replaced with those of the new variant (table in
section 2).

### Rolling back

```bash
sudo ./dns.sh dhcp
```

This command deletes the two files above and restores the default Armbian setting (DNS announced by the internet router). The containers are restarted in the same way.

### Bonus: WireGuard benefits too

Devices connected to the [WireGuard](wireguard.md) VPN use the H96 box's DNS (address `10.13.13.1` inside the tunnel). With the `noads` variant on the box, a phone on 4G/5G connected to the VPN therefore gets ad blocking, with no other setting.

```mermaid
flowchart LR
    T["Phone on 4G<br/>(WireGuard client)"] -- "VPN tunnel<br/>DNS = 10.13.13.1" --> B["H96 box"]
    B -- "DNS4EU noads" --> D["DNS4EU"]
```

---

## 4. Part 2: the other devices in the home

Two ways to do it, as for [AdGuard Home](adguard-home.md#4-using-adguard-home-two-ways), with the DNS4EU addresses instead of the H96 box's IP.

| | A. Internet router (DHCP) | B. Device by device |
|---|---|---|
| Effort | A single setting | One setting per device |
| Coverage | All devices, including guests | Only the devices that are set up |
| Encryption | No (classic DNS) | Possible on Android, Windows 11, Linux, iOS (profile) |
| Possible everywhere? | No: some routers forbid it | Yes |

Here, the H96 box is **not** in the path: if it is switched off, internet keeps working normally.

### A. For the whole home, via the internet router

This is the **preferred** solution when the internet router allows it.

1. Open the internet router's interface in a browser (often `http://192.168.1.1` or `http://192.168.0.1`; the address is usually printed under the router or in its manual).
2. Log in with the router's administrator password.
3. Look for a section such as **Local network**, **LAN**, **DHCP** or **Advanced settings**.
4. Find the **Primary DNS** / **Secondary DNS** fields of the DHCP server.
5. Enter the two IPv4 addresses of the chosen variant, for example for `noads`: primary `86.54.11.13`, secondary `86.54.11.213`.
6. If the router also offers **IPv6** DNS fields, enter the IPv6 addresses of the same variant (otherwise devices may keep using the provider's IPv6 DNS).
7. Save, then disconnect and reconnect the WiFi on each device (or restart them).

```
┌ Internet router ─ Local network ─ DHCP ──────────┐
│ DHCP server         : (•) Enabled  ( ) Disabled   │
│ Primary DNS         : [ 86.54.11.13      ]        │
│ Secondary DNS       : [ 86.54.11.213     ]        │
│                                        [ Save ]   │
└──────────────────────────────────────────────────┘
```

> **Warning**: **some provider routers do not allow changing the DNS they hand out**. In that case, use option B, device by device.

### B. Device by device

The principle is always the same: replace the "automatic" DNS with the DNS4EU addresses. The detailed menu paths (with screen sketches) are those of the [AdGuard Home guide, section 4.B](adguard-home.md#b-device-by-device); just enter the DNS4EU addresses instead of `192.168.1.50`. The points specific to DNS4EU, especially **encrypted DNS**, are detailed below.

#### macOS

**System Settings** → **Network** → connection in use (**Wi-Fi** or **Ethernet**) → **Details…** → **DNS** tab → with **+**, add `86.54.11.13` then `86.54.11.213` (and the IPv6 addresses if the network uses IPv6); remove the other entries with **−** → **OK**.

macOS has no "encrypted DNS" box in these settings: encryption goes through a configuration profile, as on iOS (see below).

#### Windows 10 and 11

**Classic DNS (Windows 10 and 11)**: `Windows + R` → `ncpa.cpl` → right-click the connection → **Properties** → **Internet Protocol Version 4 (TCP/IPv4)** → **Properties** → **Use the following DNS server addresses**: preferred `86.54.11.13`, alternate `86.54.11.213`. Do the same in **TCP/IPv6** with the IPv6 addresses if the network uses IPv6.

**Encrypted DNS (Windows 11 only)**: Windows 11 can encrypt DNS (DNS-over-HTTPS, "DoH").

1. **Settings** → **Network & internet** → **Wi-Fi** (or **Ethernet**) → **Hardware properties** (or the connection name).
2. **DNS server assignment** → **Edit** → **Manual** → turn on **IPv4**.
3. Preferred DNS: `86.54.11.13`, then in the **DNS over HTTPS** list:
   - if Windows recognises the server, choose **On (automatic template)**;
   - otherwise, choose **On (manual template)** and enter the template `https://noads.joindns4.eu/dns-query`.
4. Same for the alternate DNS (`86.54.11.213`), then **Save**.

```
┌ Edit DNS settings ────────────────────────────────┐
│ [ Manual ▾ ]                                      │
│ IPv4                                        [■ On]│
│ Preferred DNS         : [ 86.54.11.13          ]  │
│ DNS over HTTPS        : [ On (manual template) ▾] │
│ DNS over HTTPS template: [ https://noads.joindns4.eu/dns-query ]│
│ Alternate DNS         : [ 86.54.11.213         ]  │
│                              [ Save ] [ Cancel ]  │
└───────────────────────────────────────────────────┘
```

The labels and availability of these options **vary between Windows 11 versions**; if the DoH option does not appear, classic DNS works too.

#### Linux

**NetworkManager, graphical interface** (Ubuntu, Fedora, Mint…): Settings → **Network** or **Wi-Fi** → gear icon → **IPv4** tab → turn off **Automatic** DNS → enter `86.54.11.13, 86.54.11.213` → **Apply**, then turn the connection off and on again.

**NetworkManager, command line** (replace `HomeWiFi` with the name shown by `nmcli connection show`):

```bash
nmcli connection modify "HomeWiFi" ipv4.dns "86.54.11.13 86.54.11.213" ipv4.ignore-auto-dns yes
nmcli connection up "HomeWiFi"
```

Back to automatic DNS:

```bash
nmcli connection modify "HomeWiFi" ipv4.dns "" ipv4.ignore-auto-dns no
nmcli connection up "HomeWiFi"
```

**systemd-resolved with encrypted DNS (DNS-over-TLS)**: create (with administrator rights) the file `/etc/systemd/resolved.conf.d/dns4eu.conf`:

```ini
[Resolve]
DNS=86.54.11.13#noads.joindns4.eu 86.54.11.213#noads.joindns4.eu
DNSOverTLS=yes
Domains=~.
```

then `sudo systemctl restart systemd-resolved` and check with `resolvectl status`. The `#noads.joindns4.eu` part allows the server's certificate to be verified. `DNSOverTLS=yes` enforces encryption (no plain-text fallback); `opportunistic`, used by `dns.sh` on the box, encrypts when possible and falls back to plain text otherwise. `Domains=~.` makes these servers take precedence over those announced by DHCP.

#### Android (9 and later)

The best option is **Private DNS**, encrypted, which applies **to all networks** (home WiFi, other WiFi, 4G/5G):

1. Settings → **Network & internet** (or **Connections** → **More connection settings**) → **Private DNS**.
2. Choose **Private DNS provider hostname**.
3. Enter `noads.joindns4.eu` (or the hostname of the chosen variant, "Hostname" column of the [table](#2-the-five-dns4eu-variants)), **without** `https://`.
4. **Save**.

```
┌ Private DNS ─────────────────────────────────┐
│ ( ) Off                                      │
│ ( ) Automatic                                │
│ (•) Private DNS provider hostname            │
│     [ noads.joindns4.eu                 ]    │
│                         [ Cancel ] [ Save ]  │
└──────────────────────────────────────────────┘
```

Menus vary by brand (Samsung, Pixel, Xiaomi…). If internet stops working after this setting, check the spelling of the hostname.

#### iPhone and iPad (iOS / iPadOS)

**Classic DNS, network by network**: **Settings** → **Wi-Fi** → **(i)** to the right of the home network → **Configure DNS** → **Manual** → delete the existing servers → **Add Server**: `86.54.11.13`, then `86.54.11.213` → **Save**.

This setting applies **only to that WiFi network** (not on 4G/5G, not on another WiFi).

**Encrypted DNS**: iOS and iPadOS have no "encrypted DNS" field in Settings; a DNS **configuration profile** must be installed. Check the official site [joindns4.eu](https://www.joindns4.eu/for-public) to see whether a profile is offered there, and only install a profile from a trusted source. Another simple solution: the box's [WireGuard VPN](wireguard.md), if the box uses DNS4EU (see the [bonus](#bonus-wireguard-benefits-too)).

#### Other devices (TV, console, TV box, printer…)

In the **network settings**, look for a **Manual / advanced configuration** option with a **DNS** or **Primary / secondary DNS** field, and enter the two IPv4 addresses of the variant. If the device has no such field, only [option A](#a-for-the-whole-home-via-the-internet-router) can cover it.

---

## 5. Check that it works

### On a configured device

In a terminal (macOS, Linux) or a command prompt (Windows):

```bash
nslookup doubleclick.net
```

- With `noads` or `child-noads`, the answer must be **`0.0.0.0`** (advertising domain blocked).
- The `Server:` line at the top shows the server actually queried. With option A, it is sometimes the internet router's IP (which relays to DNS4EU): that is normal.

To query DNS4EU directly, whatever the device's setting:

```bash
nslookup doubleclick.net 86.54.11.13     # expected: 0.0.0.0
nslookup example.com 86.54.11.13         # expected: a real address
```

On Android or iOS, opening a site known for its ads gives a visual check.

### On the H96 box

```bash
sudo ./dns.sh status
resolvectl query doubleclick.net        # with noads: 0.0.0.0
```

### Limits to know

- **Not every advertising domain is blocked**: for example, `googleadservices.com` still resolves with `noads`. Some ads may therefore still appear.
- **The blocklist cannot be changed**: you cannot add a domain or unblock one. For that, you need [AdGuard Home](adguard-home.md).
- A DNS server does not block ads served from the same domain as the content (some video ads, for example), and does not replace an antivirus.

---

## 6. Part 3: DNS4EU or AdGuard Home?

| | DNS4EU (`noads`) | AdGuard Home on the H96 box |
|---|---|---|
| Installation | None | A container to install and keep up to date |
| Encryption towards the internet | DoT / DoH possible | Possible, via the upstream server |
| Blocklist | DNS4EU's, cannot be changed | Lists of your choice, customisable |
| Unblock a site (allowlist) | No (change variant) | Yes, in one click |
| Dashboard, per-device log | No | Yes |
| If the H96 box fails | No effect on the home | No more DNS for the devices that use it |
| Dependency | An external service (DNS4EU) | The H96 box (+ its upstream server) |

In short: **DNS4EU is enough for most homes** and needs no maintenance. AdGuard Home is useful to customise filtering or see per-device statistics, at the cost of one more service to look after. That is why `first-config.sh` offers AdGuard Home with "no" as the default.

### Combining both

AdGuard Home can use DNS4EU as its **upstream DNS server**: AdGuard filters with its own lists, then DNS4EU applies its own.

```mermaid
flowchart LR
    A["Home devices"] -- "DNS" --> G["AdGuard Home<br/>(H96 box)"]
    G -- "encrypted upstream" --> D["DNS4EU noads"]
```

In the AdGuard Home interface: **Settings** → **DNS settings** → **Upstream DNS servers**, replace the content with one of the following lines (labels may vary by version):

```
https://noads.joindns4.eu/dns-query
tls://noads.joindns4.eu
```

Click **Test upstreams**, then **Apply**. In this case, do not use `dns.sh dns4eu` on the box: the home devices are set to the H96 box's IP, as described in the [AdGuard Home guide](adguard-home.md#4-using-adguard-home-two-ways).

---

## 7. Troubleshooting

| Symptom | Likely cause | Solution |
|---|---|---|
| The H96 box can no longer reach the internet after `dns.sh dns4eu …` | DNS4EU unreachable from this network | `sudo ./dns.sh dhcp` to go back to the default setting |
| Home Assistant unavailable right after the change | The script is restarting the containers | Wait about a minute |
| A device has no internet after a manual setting | Mistyped address, or wrong Private DNS hostname (Android) | Re-check the addresses in the [table](#2-the-five-dns4eu-variants), or set DNS back to "automatic" |
| A legitimate site or app no longer works | Blocked by DNS4EU's list (cannot be changed) | Switch to the `protective` variant (box: `sudo ./dns.sh dns4eu protective`), or set another DNS on the affected device only |
| Ads are not blocked | Variant without ad blocking, device using another DNS (provider's IPv6 DNS, VPN, private relay, browser with its own encrypted DNS) | Check with `nslookup doubleclick.net`; also enter the IPv6 addresses; see the [limits](#limits-to-know) |
| `dns.sh` reports "netplan rejects the DNS configuration" | Unusual network configuration | Nothing was changed; the box keeps its previous setting |

See also: [AdGuard Home](adguard-home.md), [WireGuard](wireguard.md), and the repository [README](../README.md).
