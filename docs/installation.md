# Full installation, from scratch

This guide starts from an H96 Max RK3318 box (or a clone whose motherboard is labelled
**YX_RK3318**) still running Android, and ends with a box running Armbian with Home Assistant,
AdGuard Home, WireGuard and the front-panel display showing the time.

No prior Linux knowledge is needed: every command is given as is, ready to copy and paste.

## Contents

- [Overview](#overview)
- [1. What you need](#1-what-you-need)
- [2. Download Armbian](#2-download-armbian)
- [3. Copy Armbian to the microSD card](#3-copy-armbian-to-the-microsd-card)
- [4. Boot the box from the microSD card](#4-boot-the-box-from-the-microsd-card)
- [5. First login](#5-first-login)
- [6. Select the board with rk3318-config](#6-select-the-board-with-rk3318-config)
- [7. Install Armbian on the internal memory (eMMC)](#7-install-armbian-on-the-internal-memory-emmc)
- [8. Install this repository's tools](#8-install-this-repositorys-tools)
- [9. Guided first configuration](#9-guided-first-configuration)
- [10. Updates](#10-updates)
- [Recommended: a fixed IP address](#recommended-a-fixed-ip-address)
- [Recommended: log in with an SSH key](#recommended-log-in-with-an-ssh-key)
- [Troubleshooting](#troubleshooting)

## Overview

```mermaid
flowchart TD
    A["Box running Android"] --> B["Download the Armbian rk3318-box image"]
    B --> C["Write the image to a microSD card<br/>(balenaEtcher or Raspberry Pi Imager)"]
    C --> D["Boot the box from the microSD card"]
    D --> E["First login<br/>(screen + keyboard, or SSH)"]
    E --> F["Armbian wizard:<br/>root password + user account"]
    F --> G["sudo rk3318-config<br/>select “YX_RK3318 boards”"]
    G --> H{"Keep Android?"}
    H -- "No (recommended)" --> I["sudo armbian-install<br/>copy to the eMMC"]
    H -- "Yes" --> J["Stay on the microSD card"]
    I --> K["Reboot without the microSD card"]
    K --> L["Clone this repository into /opt/yx-rk3318"]
    J --> L
    L --> M["sudo install.sh"]
    M --> N["sudo first-config.sh"]
    N --> O["Box ready:<br/>Home Assistant, AdGuard Home,<br/>WireGuard, front-panel clock"]
```

Approximate duration: one to two hours, a good part of it waiting (downloads, updates).

## 1. What you need

| Item | Details |
|---|---|
| The box | H96 Max RK3318 or a clone with a YX_RK3318 motherboard, with its power supply |
| A microSD card | 8 GB minimum; a branded card (class A1 or better) avoids a lot of trouble |
| A card reader | built into the computer, or a USB adapter |
| A computer | Mac, Windows or Linux, to prepare the card and then control the box remotely |
| The network | an Ethernet cable between the box and the internet router (simplest), or WiFi |
| Optional | an HDMI screen and a USB keyboard for the very first login |

> **Note** — An Ethernet cable is recommended, at least for the installation: the box is then
> visible on the network from the first boot, with nothing to configure.

## 2. Download Armbian

1. Open the official **armbian.com** website and look for the page of the **"rk3318-box"** board
   (the site search with "rk3318" finds it; the exact page name and its location may change
   from one version of the site to the next, for example under a section of
   community-maintained boards).
2. Choose a **Debian** image in **minimal / CLI** flavour (no desktop): the box is used as a
   server, a desktop would only waste memory.
3. Download the file. It usually ends in `.img.xz` (compressed image): there is **no need** to
   decompress it, the programs used in the next step read it directly.

## 3. Copy Armbian to the microSD card

Copying an image is not a simple file copy: it takes a program that writes the whole image to
the card (this is called "flashing"). Two free programs work, either one will do.

> **Warning** — Everything on the microSD card is erased. Double-check that the right device is
> selected, and not an external drive.

### With balenaEtcher (Mac, Windows, Linux)

1. Download balenaEtcher from its official website (etcher.balena.io) and install it:
   - **Mac**: open the `.dmg`, drag the application into *Applications*;
   - **Windows**: run the `.exe` installer;
   - **Linux**: download the `.AppImage` file, make it executable
     (right-click → Properties → Allow executing as program) and run it.
2. Insert the microSD card into the computer.
3. Follow the three buttons on screen:

```
+---------------------------------------------------------------+
|                        balenaEtcher                           |
|                                                               |
|   [ Flash from file ]  ->  [ Select target ]  ->  [ Flash! ]  |
|     Armbian image           the microSD card       write      |
|     (.img.xz)               (check the size)                  |
+---------------------------------------------------------------+
```

4. Wait for the writing **and** the verification to finish, then eject the card.

On a Mac, macOS may ask for the session password, then display "The disk you inserted was not
readable by this computer" at the end: this is normal (macOS cannot read the Linux format),
click **Eject**.

### With Raspberry Pi Imager (Mac, Windows, Linux)

1. Download Raspberry Pi Imager from raspberrypi.com/software and install it
   (on Linux, it is often available in the distribution's software manager).
2. Insert the microSD card.
3. In the operating system choice, scroll to the very bottom and pick the **custom image**
   option ("Use custom", the label varies with the version), then select the Armbian file.
4. Choose the microSD card as storage, then start writing.
5. If the program offers to "customise OS settings" (name, WiFi, SSH), **decline**: these
   settings are meant for Raspberry Pi OS and do not apply to Armbian.

## 4. Boot the box from the microSD card

1. With the box unplugged, insert the microSD card into its slot.
2. Plug in the Ethernet cable (recommended), and optionally the HDMI screen and USB keyboard.
3. Plug in the power supply.

On most RK3318 boxes, the microSD card is enough: the box boots from it on its own, without
pressing any button. If Android still starts, check that the image was written correctly (redo
step 3); some boxes also require pressing the *reset* button hidden at the bottom of the AV
socket while powering on.

The first boot takes longer than the following ones (the system automatically expands to fill
the whole card): allow a few minutes.

> **Note** — Until the display is configured (step 6), the front panel stays off or shows
> garbage: this is normal.

## 5. First login

Two ways to do it, either one will do.

### With a screen and a keyboard

The login prompt appears directly on the screen.

### Remotely, over SSH, from the computer

SSH lets you type commands on the box from the computer. First, find the box's address on the
network:

- **Through the internet router**: its administration page (often reachable at an address such
  as `192.168.1.1`) lists the connected devices; look for **rk3318-box**.
- **By its name**: the default network name is `rk3318-box`. In a terminal:

  ```sh
  ping rk3318-box.local
  ```

  The reply shows the IP address (for example `192.168.1.50`). This `.local` name is sometimes
  only available after step 9 (avahi installation): use the internet router in that case.

Then open a terminal:

- **Mac**: the *Terminal* application (Applications → Utilities);
- **Windows 10/11**: *PowerShell* or *Windows Terminal* (SSH is built in);
- **Linux**: the usual terminal.

and type (replacing with the address found):

```sh
ssh root@192.168.1.50
```

When asked about the machine's fingerprint ("Are you sure you want to continue
connecting?"), answer `yes`.

### The Armbian first-boot wizard

At the very first login, Armbian starts its own wizard. The initial `root` password is the one
given in the official Armbian documentation (it is asked only once, then changed immediately).
The wizard then asks, in this order and with labels that may vary with the version:

| Question | What to answer |
|---|---|
| New `root` password (twice) | a long password, written down somewhere safe |
| Command shell (bash or zsh) | `bash` if in doubt |
| Name of the user account to create | a short name, lowercase, no accents |
| Password for this account (twice) | another long password |
| Full name | optional |
| Language, time zone, WiFi | depending on the wizard; accept what is offered if unsure |

From then on, **always log in with this user account** (not as `root`), and prefix
administration commands with `sudo`:

```sh
ssh user@192.168.1.50
```

(replace `user` with the chosen name).

## 6. Select the board with rk3318-config

RK3318 boxes come in many variants. The Armbian tool `rk3318-config` tells the system which one
it is driving (WiFi, internal memory, front-panel display).

```sh
sudo rk3318-config
```

The tool detects the chip and the WiFi by itself, then shows selection screens (navigate with
the arrow keys, tick with Space, confirm with Enter):

```
+------------------------- Board choice (LED / display) ----------------------+
|   ( ) Generic (like RK3318_V1.x)                                            |
|   ( ) Generic + wifi on sdmmc-ext                                           |
|   ( ) X88_PRO_B boards                                                      |
|   ( ) MXQ-RK3328-D4 boards (w/ RK805)                                       |
|   (*) YX_RK3318 boards          <-- choose this one for the H96 Max         |
|   ( ) T98_RK3318 boards                                                     |
|   ( ) T9_RK3318 boards                                                      |
|                                                                             |
|                         <  OK  >      < Cancel >                            |
+-----------------------------------------------------------------------------+
```

| Screen | Choice |
|---|---|
| Board (LED / display) | **YX_RK3318 boards** |
| WiFi | detected automatically, accept |
| eMMC modes (DDR, HS200) | if in doubt, keep the default values |
| Processor | accept the suggestion |

Reboot when the tool asks for it:

```sh
sudo reboot
```

This choice enables the `rk3318-box-led-conf5` *overlay*, described in
[display.md](display.md).

## 7. Install Armbian on the internal memory (eMMC)

Running from the microSD card works, but a microSD card wears out and slows down. The box has a
32 GB internal memory (eMMC), faster and more reliable.

> **Warning: this cannot be undone.** Copying Armbian to the eMMC **erases Android**.
> Going back to Android is only possible with the box manufacturer's original firmware and a
> Rockchip flashing tool. If Android must remain recoverable, make sure of it **beforehand**
> (or stay on the microSD card and skip this step).

```sh
sudo armbian-install
```

In the menu, choose the option that **boots and installs the system on the eMMC** (a label such
as "Boot from eMMC — system on eMMC", which may vary). Confirm, wait for the copy to finish,
then:

1. shut down the box: `sudo poweroff`;
2. **remove the microSD card**;
3. plug the power supply back in.

The box now boots from the eMMC. Log in again over SSH (same address, same account).

## 8. Install this repository's tools

Install `git` if it is missing, then fetch this repository into `/opt/yx-rk3318`:

```sh
sudo apt update && sudo apt install -y git
sudo git clone https://github.com/1e1/YX_RK3318 /opt/yx-rk3318
```

Run the base installation:

```sh
sudo /opt/yx-rk3318/install.sh
```

This script, without touching accounts, passwords or the network:

1. checks that the machine really is an RK3318 box running Armbian;
2. updates the system (`apt full-upgrade`, the Armbian way);
3. installs Docker through the Armbian tool `armbian-config`, and enables Docker's
   **live-restore** option: the containers (Home Assistant…) keep running while Docker Engine
   itself is upgraded. The option is merged into `/etc/docker/daemon.json`; any other setting
   already there is kept;
4. installs the display tool `yx-display`, its services (`yx-display-clock`, which draws the
   time, and `yx-display-updates`), the `yx-display-updates-refresh.timer` timer and the apt hook
   `/etc/apt/apt.conf.d/99-yx-display-updates` (the last three count the waiting OS updates for
   the [display alert](display.md#os-updates-alert)).

Green `✔` lines mean a step succeeded, yellow `⚠` lines are warnings. If the script reports a
new kernel, reboot (`sudo reboot`) before continuing.

## 9. Guided first configuration

```sh
sudo /opt/yx-rk3318/first-config.sh
```

The script asks questions in seven steps; the default answer is in upper case
(`[Y/n]`: Enter = yes; `[y/N]`: Enter = no) or in brackets (`Choice [1]`: Enter = 1).

```mermaid
flowchart LR
    S1["1/7 Time zone"] --> S2["2/7 Network name"]
    S2 --> S3["3/7 Front-panel display"]
    S3 --> S4["4/7 Box DNS servers"]
    S4 --> S5["5/7 Automatic updates"]
    S5 --> S6["6/7 Applications"]
    S6 --> S7["7/7 Summary + test"]
```

| Step | What happens |
|---|---|
| 1/7 Time zone | if the time zone is still UTC, opens the Armbian time zone screen (the front-panel clock shows local time) |
| 2/7 Network name | offers to install avahi (access through `rk3318-box.local`) and, if wanted, to change the box's name |
| 3/7 Front-panel display | if step 6 was done, the overlay is already active; otherwise opens `rk3318-config` or enables the overlay automatically |
| 4/7 Box DNS servers | `0` keeps the DNS servers given by the internet router (default), `1` to `5` choose a DNS4EU variant (see [dns.md](dns.md)) |
| 5/7 Automatic updates | what the box may install on its own every night (details below) |
| 6/7 Applications | offers to install, one by one, Home Assistant, WireGuard and AdGuard Home |
| 7/7 Summary | checks that the applications respond and explains how to test the display |

### Step 5/7: automatic updates

```
What may the box install on its own, every night?
  1) Docker Engine only (recommended): Docker updates itself without stopping the apps
     (live-restore); OS updates stay in your hands (sudo /opt/yx-rk3318/update.sh) and the front
     display plays a short animation while some are waiting
  2) the whole system (Armbian defaults), with an automatic reboot when a kernel requires it
  3) nothing
The applications (containers) are never updated automatically: sudo /opt/yx-rk3318/update.sh
```

| Choice | What updates itself | What you do |
|---|---|---|
| **1) Docker Engine only** (recommended, default) | Docker Engine only; thanks to live-restore, the containers keep running during its upgrade | OS updates (Debian, Armbian, kernel) by hand with `update.sh`; the front display reminds you with an [animation](display.md#os-updates-alert) while some are waiting |
| 2) the whole system | Debian, Armbian, kernel (Armbian's defaults, `armbian-config` UNAT01); the box may reboot on its own after a new kernel | containers with `update.sh` |
| 3) nothing | nothing | everything with `update.sh` |

With choice 1, the script then asks which animation the display plays when OS updates are
waiting: `curtain` (suggested, the default), `k2000`, `equalizer`, `wave`, `rain`, `snake`,
`pacman`, `random` or `off`. Try one any time with `yx-display animate pacman 5`.

To see or change this choice later:

```sh
sudo /opt/yx-rk3318/auto-updates.sh status   # what is configured now
sudo /opt/yx-rk3318/auto-updates.sh docker   # 1) Docker Engine only
sudo /opt/yx-rk3318/auto-updates.sh all      # 2) the whole system (Armbian defaults)
sudo /opt/yx-rk3318/auto-updates.sh off      # 3) nothing
```

`status` prints, for example:

```
Automatic updates: Docker Engine only (OS updates are manual: sudo ./update.sh)
Docker live-restore: true
```

To accept all the recommended answers without any question:

```sh
sudo /opt/yx-rk3318/first-config.sh --yes
```

(time zone unchanged, avahi installed, overlay enabled, DHCP DNS, automatic updates of Docker
Engine only with the `curtain` alert, Home Assistant and WireGuard installed).

Once finished, test the display (see [display.md](display.md)):

```sh
sudo /opt/yx-rk3318/tests/validate-display.sh
```

Then discover the applications:

- [Home Assistant](home-assistant.md) — home automation;
- [AdGuard Home](adguard-home.md) — ad blocking for the whole network;
- [WireGuard](wireguard.md) — access to home from outside.

## 10. Updates

```mermaid
flowchart LR
    subgraph Auto["Automatic, every night (choice made at step 5/7)"]
        A["1) Docker Engine only (recommended)<br/>2) the whole system<br/>3) nothing"]
    end
    subgraph Main["Manual: sudo /opt/yx-rk3318/update.sh"]
        B["system (apt full-upgrade)<br/>Debian, Armbian, Docker Engine"]
        D["this repository (git pull)"] --> E["yx-display, its services,<br/>timer and apt hook"]
        F["Home Assistant · WireGuard<br/>· AdGuard Home · Music Assistant<br/>(containers)"]
    end
```

| What | Automatic? | How |
|---|---|---|
| Debian and Armbian (security, kernel) | only with choice 2 (whole system); with the recommended choice 1, the front display shows an [alert animation](display.md#os-updates-alert) while some are waiting | `update.sh`; choice 2 may reboot the box on its own if a new kernel requires it (adjustable: `sudo armbian-config --cmd UNAT02`) |
| Docker Engine | with choices 1 and 2; live-restore keeps the containers running | `update.sh` |
| Containers (Home Assistant, WireGuard, AdGuard Home, Music Assistant) | **never** | `update.sh`, or `sudo /opt/yx-rk3318/apps/<app>.sh update` |
| This repository and `yx-display` | no | `update.sh` |

The choice is changed with `sudo /opt/yx-rk3318/auto-updates.sh status|docker|all|off` (see
[step 5/7](#step-57-automatic-updates)).

A single command updates everything:

```bash
sudo /opt/yx-rk3318/update.sh
```

It also refreshes the display tool `yx-display`, its services, its timer and its apt hook. As soon
as the system is up to date, the apt hook recounts the waiting updates and the display alert
stops.

Why the containers do not update themselves: Armbian removed Watchtower (an automatic container
update tool, no longer maintained), and Home Assistant publishes changes every month that can
break an integration. It is better to read its release notes before updating. Once a month is a
good pace. Reboot if the script says so (new kernel).

## Recommended: a fixed IP address

By default, the internet router gives the box an address that can change. Yet phones and
computers will rely on it (AdGuard Home DNS, WireGuard port forwarding): it must stay the same.

The simplest method is a **DHCP reservation** on the internet router:

1. open the internet router's administration page;
2. look for a section such as *Network → DHCP → Static leases* or *Reserved addresses*
   (the name depends on the provider);
3. pick the **rk3318-box** device in the list and reserve its current address for it
   (for example `192.168.1.50`);
4. save.

Nothing needs to change on the RK3318 box itself.

## Recommended: log in with an SSH key

An SSH key replaces typing the password at each login, and it is more secure.
The procedure is done **on the computer**, not on the box.

1. Create a key (once per computer; accept the suggested location and choose a passphrase):

   ```sh
   ssh-keygen -t ed25519
   ```

2. Copy the **public** part of the key to the box:

   - **Mac / Linux**:

     ```sh
     ssh-copy-id user@rk3318-box.local
     ```

   - **Windows (PowerShell)**:

     ```powershell
     type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh user@rk3318-box.local "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys"
     ```

3. Check: `ssh user@rk3318-box.local` should now log in without asking for the account
   password.

> **Warning** — The file without an extension (`id_ed25519`) is the **private** key: it never
> leaves the computer and is never shared with anyone. Only the `.pub` file is copied.

## Troubleshooting

| Symptom | Lead |
|---|---|
| The box boots into Android again | the image was not written correctly: redo step 3, try another card |
| Cannot find the box's address | plug in the Ethernet cable; check the internet router's device list; use screen + keyboard |
| `ping rk3318-box.local` gets no reply | avahi is not installed yet (step 9): use the IP address |
| `install.sh` refuses: "This machine is not an RK3318 box" | the script only works on the Armbian `rk3318-box` image |
| The front panel is still off after all this | see the [troubleshooting section of display.md](display.md#troubleshooting) |
| An application does not respond | `sudo /opt/yx-rk3318/tests/validate-apps.sh` |
