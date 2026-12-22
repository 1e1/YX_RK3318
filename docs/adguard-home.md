# AdGuard Home: block ads and trackers for the whole home

> **AdGuard Home is optional.** To simply block ads, the
> "ad blocking" variant of the European public service **DNS4EU** does the same job with nothing to install:
> see [DNS: DHCP or DNS4EU](dns.md). AdGuard Home is still useful for custom
> blocklists, an allowlist or per-device statistics. `first-config.sh` offers
> AdGuard Home with "no" as the default. The two can be combined: DNS4EU as AdGuard's upstream server.

This guide is for someone who has never set up a DNS server. It explains what AdGuard Home does, how to install it on the H96 Max box (YX_RK3318 board), then how to tell your devices (computer, phone, TV…) to use it.

## Contents

1. [The idea in two minutes](#1-the-idea-in-two-minutes)
2. [Installation](#2-installation)
3. [First launch: the web wizard](#3-first-launch-the-web-wizard)
4. [Using AdGuard Home: two ways](#4-using-adguard-home-two-ways)
   - [A. For the whole home (internet router)](#a-for-the-whole-home-via-the-internet-router)
   - [B. Device by device](#b-device-by-device)
5. [Check that it works](#5-check-that-it-works)
6. [Recommended first settings](#6-recommended-first-settings)
7. [Unblock a site or disable temporarily](#7-unblock-a-site-or-disable-temporarily)
8. [Troubleshooting](#8-troubleshooting)
9. [Update, check status, remove](#9-update-check-status-remove)

Throughout this guide, `192.168.1.50` is an **example** address: replace it with the actual IP address of the H96 box on your network (written `<box-IP>`). To find it, on the box: `hostname -I` (the first number shown).

---

## 1. The idea in two minutes

When a device wants to open `example.com`, it first asks a **DNS server**: "what is the address of example.com?". It is the directory of the internet.

AdGuard Home acts as this directory. It answers normally for ordinary sites, but it answers "unknown address" for domains known to serve ads, tracking or malware. The page is displayed, just without those elements.

```mermaid
sequenceDiagram
    participant A as Device (phone, PC…)
    participant G as AdGuard Home (H96 box)
    participant D as Public DNS (internet)

    A->>G: Address of example.com?
    G->>D: Address of example.com?
    D-->>G: 93.184.x.x
    G-->>A: 93.184.x.x (allowed)
    Note over A: The page is displayed

    A->>G: Address of ads.adnetwork-example.net?
    Note over G: Domain found in a blocklist
    G-->>A: 0.0.0.0 (blocked)
    Note over A: The ad does not load
```

Advantages: works on **all** devices, including those where no blocker can be installed (TV, console, smart devices).
Limits: it does not block ads served from the same domain as the content (for example some embedded video ads), and it does not replace an antivirus.

---

## 2. Installation

Prerequisite: the repository's base installation is done (`sudo ./install.sh`, see the [README](../README.md)). From the repository folder on the box (`/opt/yx-rk3318`):

```bash
cd /opt/yx-rk3318
sudo apps/adguardhome.sh install
```

What the script does:

- it uses Armbian's official module (`armbian-config`, entry ADG001), which runs AdGuard Home in a Docker container;
- this module frees port 53 (the DNS port), normally used by `systemd-resolved`;
- data is kept in `/armbian/adguardhome`;
- at the end, it shows the address of the setup wizard and the DNS address to give to devices.

Example of the end of the output:

```
First-time setup to do in the browser: http://192.168.1.50:3000
Keep the suggested ports for the web interface (80) and DNS (53). Guide: docs/adguard-home.md
AdGuard Home ready. DNS to give to devices: 192.168.1.50
```

The installation can also be chosen during `sudo ./first-config.sh` ("applications" step).

---

## 3. First launch: the web wizard

On a computer on the same network, open a browser at **`http://<box-IP>:3000`** (for example `http://192.168.1.50:3000`). The wizard has five screens. The exact labels may vary slightly between AdGuard Home versions.

### Screen 1 — Welcome

```
┌──────────────────────────────────────────────────┐
│              Welcome to AdGuard Home!            │
│                                                  │
│   AdGuard Home is a network-wide DNS server      │
│   that blocks ads and tracking.                  │
│                                                  │
│                                                  │
│                [ Get Started ]                   │
└──────────────────────────────────────────────────┘
```

Click **Get Started**.

### Screen 2 — Interfaces and ports

```
┌──────────────────────────────────────────────────┐
│  Admin Web Interface                             │
│    Listen interface : [ All interfaces      ▾]   │
│    Port             : [ 80   ]                   │
│                                                  │
│  DNS server                                      │
│    Listen interface : [ All interfaces      ▾]   │
│    Port             : [ 53   ]                   │
│                                                  │
│                         [ Next ]                 │
└──────────────────────────────────────────────────┘
```

**Keep the suggested values**: port **80** for the web interface, port **53** for DNS, "All interfaces".
- Port 53 is the standard DNS port: devices cannot use another one.
- If a message says that port 53 is already in use, stop and see the [Troubleshooting](#8-troubleshooting) section.

### Screen 3 — Administrator account

```
┌──────────────────────────────────────────────────┐
│  Authentication                                  │
│    Username          : [                  ]      │
│    Password          : [                  ]      │
│    Confirm password  : [                  ]      │
│                                                  │
│                         [ Next ]                 │
└──────────────────────────────────────────────────┘
```

Choose a username and **a long password** (a sentence of several words, for example), different from your other passwords. Store it in a password manager. This account can change the filtering for the whole home.

### Screen 4 — Configure your devices

The wizard shows instructions for each type of device and reminds you of the DNS address to use (the box's). These instructions are covered in more detail in [section 4](#4-using-adguard-home-two-ways). Click **Next**.

### Screen 5 — Done

Click **Open Dashboard**. From now on, the interface is at **`http://<box-IP>`** (port 80, no more `:3000`), or at `http://rk3318-box.local` if the default network name has not been changed.

```
┌──────────────────────────────────────────────────────────────┐
│ AdGuard Home   Dashboard | Settings | Filters | Query Log    │
├──────────────────────────────────────────────────────────────┤
│  DNS Queries: 1,234        Blocked by Filters: 187           │
│  ▁▂▃▅▇▅▃▂▁                 ▁▁▂▃▂▁▁                            │
│                                                              │
│  Top clients                 Top blocked domains             │
└──────────────────────────────────────────────────────────────┘
```

At this point, AdGuard Home is running, but **no device uses it yet**. That is the subject of the next section.

---

## 4. Using AdGuard Home: two ways

```mermaid
flowchart LR
    subgraph A["Option A: the whole home"]
        BOX1[Internet router<br/>DHCP: DNS = H96 box IP] --> T1[All devices<br/>automatically]
    end
    subgraph B["Option B: device by device"]
        P[Manual DNS setting<br/>on each device] --> T2[Only the devices<br/>that are set up]
    end
```

| | Option A (internet router) | Option B (per device) |
|---|---|---|
| Effort | A single setting | One setting per device |
| Coverage | All devices, including guests | Only the devices that are set up |
| Possible everywhere? | No: some routers do not allow it | Yes |

### A. For the whole home, via the internet router

The internet router automatically hands out network settings to devices (this is **DHCP**). You just need to tell it to announce AdGuard Home as the DNS server.

Generic steps (menus differ by provider and model):

1. Open the internet router's interface in a browser (often `http://192.168.1.1` or `http://192.168.0.1`; the address is usually printed under the router or in its manual).
2. Log in with the router's administrator password.
3. Look for a section such as **Local network**, **LAN**, **DHCP** or **Advanced settings**.
4. Find the **Primary DNS** / **Secondary DNS** fields of the DHCP server.
5. Enter the H96 box's IP (example: `192.168.1.50`) as primary DNS. For the secondary, see the box below.
6. Save.
7. On each device, disconnect and reconnect the WiFi (or restart it) so it receives the new setting.

> **Important tip**: reserve a fixed IP address for the H96 box in the DHCP section of the internet router ("static lease", "fixed IP", "DHCP reservation"). Otherwise its address may change after a power cut, and no device will be able to resolve names any more.

> **Secondary DNS**: if you set a public DNS (for example the provider's) as secondary, internet keeps working when the H96 box is off, **but** devices also sometimes use it while the H96 box is on, and some ads then get through. Leaving the secondary empty (or entering the same IP again) gives complete blocking, at the cost of losing browsing if the H96 box fails. See [Troubleshooting](#8-troubleshooting).

**Some provider routers do not allow changing the DNS they hand out.** In that case:
- either use **option B**, device by device;
- or (advanced users) disable the internet router's DHCP and enable AdGuard Home's (**Settings → DHCP settings**). Never leave two DHCP servers active at the same time on the same network.

### B. Device by device

In every case, you replace the "automatic" DNS server with the H96 box's IP.

#### macOS

1.  menu → **System Settings** → **Network**.
2. Select the connection in use (**Wi-Fi** or **Ethernet**) → **Details…** button (for WiFi: next to the name of the connected network).
3. **DNS** tab.
4. Under "DNS Servers", click **+** and enter `192.168.1.50`. Remove the other entries with **−** if you want complete blocking.
5. **OK**, then **Apply** if asked.

```
┌ Wi-Fi "HomeWiFi" ───────────────────────────────┐
│ TCP/IP │ DNS │ WINS │ 802.1X │ Proxies │ Hardware│
│ DNS Servers:            Search Domains:          │
│ ┌──────────────────┐                             │
│ │ 192.168.1.50     │                             │
│ └──────────────────┘                             │
│  [+] [−]                         [Cancel] [ OK ] │
└─────────────────────────────────────────────────┘
```

On older versions (System Preferences), the path is: **Network → Advanced… → DNS**.

#### Windows 10 and 11

Method that works on both versions (Control Panel):

1. Press **Windows + R**, type `ncpa.cpl`, **Enter**.
2. Right-click the connection in use (**Wi-Fi** or **Ethernet**) → **Properties**.
3. Select **Internet Protocol Version 4 (TCP/IPv4)** → **Properties**.
4. Tick **Use the following DNS server addresses**.
5. Preferred DNS server: `192.168.1.50`. Alternate DNS server: empty (or see the box about the secondary DNS).
6. **OK**, **Close**.

```
┌ Internet Protocol Version 4 (TCP/IPv4) Properties ──────┐
│ ( ) Obtain DNS server address automatically              │
│ (•) Use the following DNS server addresses:              │
│     Preferred DNS server:    [ 192.168.1.50   ]          │
│     Alternate DNS server:    [                ]          │
│                                       [ OK ] [ Cancel ]  │
└──────────────────────────────────────────────────────────┘
```

On Windows 11, the same setting is also in **Settings → Network & internet → Wi-Fi (or Ethernet) → Hardware properties → DNS server assignment → Edit → Manual → IPv4 on**.

If the network uses IPv6, Windows may keep querying the IPv6 DNS announced by the internet router and thus bypass AdGuard Home. The simplest fix is then option A; failing that, unticking **Internet Protocol Version 6 (TCP/IPv6)** in the connection properties (step 2) solves the problem in most homes.

#### Linux

**With the NetworkManager graphical interface** (Ubuntu, Fedora, Debian desktop, Mint…):

1. Settings → **Network** (or **Wi-Fi**) → gear icon next to the connection.
2. **IPv4** tab.
3. Turn off **Automatic** DNS.
4. In the DNS field, enter `192.168.1.50`.
5. **Apply**, then turn the connection off and on again.

**On the command line with `nmcli`** (replace `HomeWiFi` with the connection name, shown by `nmcli connection show`):

```bash
nmcli connection modify "HomeWiFi" ipv4.dns 192.168.1.50 ipv4.ignore-auto-dns yes
nmcli connection up "HomeWiFi"
```

To go back to automatic DNS:

```bash
nmcli connection modify "HomeWiFi" ipv4.dns "" ipv4.ignore-auto-dns no
nmcli connection up "HomeWiFi"
```

**With `systemd-resolved` without NetworkManager**: edit `/etc/systemd/resolved.conf` (administrator rights):

```ini
[Resolve]
DNS=192.168.1.50
```

then `sudo systemctl restart systemd-resolved` and check with `resolvectl status`. Note: a DNS server provided by DHCP on an interface may keep priority; in that case, set the DNS at the connection level instead (NetworkManager above) or use option A.

#### Android

1. **First turn off "Private DNS"**: Settings → **Network & internet** (or **Connections**) → **Private DNS** → **Off** (or "Automatic" on some models, but "Off" is the safest). Otherwise Android bypasses AdGuard Home. (Advanced option: AdGuard Home can also serve encrypted Private DNS, but that requires a domain name and a certificate, beyond the scope of this guide.)
2. Settings → **Wi-Fi** → long press (or gear icon) on the home network → **Modify** / **Advanced options**.
3. **IP settings**: change from **DHCP** to **Static**.
4. Copy the phone's current IP address, the gateway (the internet router's IP) and the network prefix length (often 24), then **DNS 1**: `192.168.1.50`. Leave **DNS 2** empty or identical.
5. **Save**.

Menus vary by brand (Samsung, Pixel, Xiaomi…). This setting applies **only to that WiFi network**: on 4G/5G or on another WiFi, the phone does not use AdGuard Home.

> Warning: a badly chosen static IP may conflict with another device. For this reason, option A remains preferable when possible.

#### iPhone and iPad (iOS / iPadOS)

1. **Settings** → **Wi-Fi**.
2. Tap the **(i)** to the right of the home network.
3. At the very bottom: **Configure DNS**.
4. Choose **Manual**.
5. Delete the existing servers (red **−** sign), then **Add Server** → `192.168.1.50`.
6. **Save**.

```
┌ Configure DNS ───────────────────────────── Save ┐
│  Automatic                                       │
│  Manual                                      ✓   │
│                                                  │
│  DNS SERVERS                                     │
│  ⊖ 192.168.1.50                                  │
│  ⊕ Add Server                                    │
└──────────────────────────────────────────────────┘
```

As on Android, this setting only applies to that WiFi network. If an "encrypted DNS" / VPN profile or app is active, it may take over.

#### Other devices (TV, console, TV box, printer…)

Most of them have, in their **network settings**, an option such as **Manual / advanced configuration** with a **DNS** (or **Primary DNS**) field. Enter `192.168.1.50` there. If the device has no such field, only option A can cover it.

---

## 5. Check that it works

### From the AdGuard Home interface

Open `http://<box-IP>` → **Query Log**. Browse a site from a configured device: its queries should appear, with the device's IP address in the "Client" column. Blocked lines are flagged (usually in red).

### On the command line

On macOS, Linux or Windows:

```bash
nslookup example.com 192.168.1.50
```

An answer with an address means AdGuard Home is responding. To test a blocked domain, pick a domain listed under "Top blocked domains" on the dashboard, then:

```bash
nslookup <blocked-domain> 192.168.1.50
```

The answer must be `0.0.0.0` (or no address).

With `dig` (macOS, Linux):

```bash
dig @192.168.1.50 example.com +short
```

To check that a device **really** uses AdGuard Home (without specifying the server): `nslookup example.com` must show `Server: 192.168.1.50` at the top. Otherwise, the DNS setting is not applied (reconnect the WiFi, flush the DNS cache or restart the device).

On the H96 box:

```bash
sudo apps/adguardhome.sh status
sudo tests/validate-apps.sh
```

---

## 6. Recommended first settings

- **Keep the default settings** at first: they suit the vast majority of cases.
- **Blocklists**: **Filters → DNS blocklists**. The "AdGuard DNS filter" list is enabled by default and is enough to start with. The **Add blocklist → Choose from the list** button offers well-known lists (for example regional or anti-malware lists). Add only a few at a time: the more lists there are, the higher the risk of blocking a legitimate site.
- **Upstream DNS servers** (Settings → DNS settings): these are the servers AdGuard Home queries for allowed domains. The default value works. You can choose a well-known public service, preferably with **encrypted DNS** (addresses starting with `https://` or `tls://`), among those suggested by the AdGuard Home documentation. Click **Test upstreams** before **Apply**.
- **Statistics and query log**: the retention period is set in Settings → General settings. The log contains the browsing history of the whole home: keeping it for a short time is more respectful of the people in the household.

---

## 7. Unblock a site or disable temporarily

**A site or app no longer works?**

1. Open **Query Log** and filter on the device concerned or on "Blocked".
2. Find the blocked domain related to the site.
3. Click **Unblock** on that line: AdGuard Home adds an allow rule.

You can also add rules by hand in **Filters → Custom filtering rules**:

```
@@||site-to-allow.example^
```

(`@@` = allow; `||domain^` = the domain and its subdomains.)

**Disable protection for a few minutes**: on the **Dashboard**, **Disable protection** button (an arrow lets you choose a duration: 30 seconds, 1 minute, 10 minutes, 1 hour…). DNS keeps answering, without filtering.

**Exclude a device**: Settings → **Client settings** → add the device (by its IP) and untick filtering for it.

---

## 8. Troubleshooting

| Symptom | Likely cause | Solution |
|---|---|---|
| No site opens any more on the configured devices | The H96 box is off, restarting, or has changed IP | Switch the H96 box back on; reserve its IP in the internet router; see the box below |
| The `:3000` wizard does not open | Container stopped or wizard already completed | `sudo apps/adguardhome.sh status`; if the wizard is finished, use `http://<box-IP>` (without `:3000`) |
| "Port 53 already in use" in the wizard | Another DNS service is running on the box | Run `sudo apps/adguardhome.sh install` again; check with `sudo ss -lunp 'sport = :53'` |
| The log shows no queries from a device | The device does not use AdGuard Home | Check the DNS setting, turn off Private DNS (Android), private relay / VPN, reconnect the WiFi |
| All queries come from the internet router's IP | The internet router relays DNS instead of handing it out | Normal with some routers: filtering works, but without per-device detail |
| A legitimate site is broken | False positive in a list | See [section 7](#7-unblock-a-site-or-disable-temporarily) |
| Administrator password lost | — | See the official AdGuard Home documentation (the password is stored hashed in `AdGuardHome.yaml`, under `/armbian/adguardhome`) |

To read the container's technical logs:

```bash
sudo docker logs --tail 50 adguardhome
```

> **What happens if the H96 box fails?** Devices that only have AdGuard Home as DNS can no longer open any site (the internet connection is there, but the directory no longer answers). Two honest choices:
> - **Without a secondary DNS**: complete, reliable blocking, but full dependency on the H96 box. If it fails, set DNS back to "automatic" on the internet router or on the devices.
> - **With a public DNS as secondary**: internet keeps working if it fails, but devices sometimes query the secondary even when everything is fine, and some ads get through.
>
> For a household where continuity matters (remote work, people less comfortable with technology), a secondary DNS is a reasonable compromise. For maximum blocking, do without it.

---

## 9. Update, check status, remove

From `/opt/yx-rk3318` on the box:

```bash
sudo apps/adguardhome.sh status   # running? wizard completed? DNS address
sudo apps/adguardhome.sh update   # latest version (settings and data kept)
sudo apps/adguardhome.sh remove   # removes the container (data kept in /armbian/adguardhome)
```

**Before removing** AdGuard Home, set DNS back to "automatic" on the internet router (option A) and on the devices set up by hand (option B). Otherwise, those devices will have no DNS and will no longer be able to browse.

The system itself is updated with the usual Armbian method:

```bash
sudo apt update && sudo apt full-upgrade
```

See also: [WireGuard](wireguard.md) to reach the home network from outside, and the repository [README](../README.md).
