# Home Assistant on the RK3318 box

Home Assistant is free, open-source **home automation** software: it brings together in a single
application the connected devices of the home (bulbs, plugs, thermostats, sensors, shutters,
speakers, TVs…), whatever their brand, and lets you control and automate them. Everything runs
**at home**, on the box, without depending on an online service.

## Contents

- [Why Home Assistant "Container"](#why-home-assistant-container)
- [Installing (or migrating)](#installing-or-migrating)
- [First launch](#first-launch)
- [Finding your way around the interface](#finding-your-way-around-the-interface)
- [First steps](#first-steps)
- [Mobile app](#mobile-app)
- [Backups](#backups)
- [Add-ons and HACS](#add-ons-and-hacs)
- [Updating, stopping, removing](#updating-stopping-removing)
- [Troubleshooting](#troubleshooting)
- [Appendix — A user's front display setup](#appendix--a-users-front-display-setup)

## Why Home Assistant "Container"

Home Assistant can be installed in several ways. The `armbian-config` menu offers the
**Supervised** method. Home Assistant deprecated it in May 2025, and it has no longer been
supported since version 2025.12, like the *Core* method
([official announcement](https://www.home-assistant.io/blog/2025/05/22/deprecating-core-and-supervised-installation-methods-and-32-bit-systems/)).
Only **Home Assistant OS** (which would replace Armbian) and **Container** remain supported.
This repository therefore installs the **Container** method, officially supported on this type
of processor (aarch64): Home Assistant runs in a Docker container, and Armbian stays in charge
of the system.

| | Container (this repository) | Supervised (armbian-config) |
|---|---|---|
| Status at Home Assistant | supported | no longer supported since 2025.12 |
| The Armbian system | unchanged, updated by Armbian | partly controlled by the Home Assistant Supervisor |
| Integrations (Hue, Zigbee, Shelly, Matter…) | yes | yes |
| Automations, dashboards, mobile app | yes | yes |
| Add-on store | **no**: replace with separate Docker containers | yes |
| One-click backup / restore | backup yes, restore **manual** | yes |
| Update | one command (`update`) | from the interface |
| Memory used | lower | higher (Supervisor + add-ons) |

In short: all everyday use is identical; only the add-on store and one-click restore are
missing, and this guide explains how to do without them.

Installation fact sheet:

| Item | Value |
|---|---|
| Image | `ghcr.io/home-assistant/home-assistant:stable` |
| Network | host network (`host`), required for automatic device discovery |
| Address | `http://rk3318-box.local:8123` or `http://<box-IP>:8123` |
| Data | `/armbian/homeassistant/config` |
| Docker Compose file | `/armbian/homeassistant/compose.yaml` |

## Installing (or migrating)

If Home Assistant was chosen during `first-config.sh`, it is already installed: skip to the
[first launch](#first-launch). Otherwise:

```sh
sudo /opt/yx-rk3318/apps/homeassistant.sh install
```

The first download weighs about 1 GB: allow several minutes. The script waits for Home
Assistant to respond (up to 10 minutes) then displays its address:

```
 ✔  Home Assistant is responding: http://rk3318-box.local:8123  (or http://192.168.1.50:8123)
```

### Migrating from Home Assistant Supervised

If a **Supervised** installation (made by `armbian-config`) is found, the script offers to
migrate it:

```mermaid
flowchart TD
    A["Supervised detected"] --> B{"Migrate?"}
    B -- "no" --> Z["Abort: Supervised left in place"]
    B -- "yes" --> C["Backup .tar.gz in /var/backups/yx-rk3318"]
    C --> D["Supervised removed by armbian-config<br/>(data is kept)"]
    D --> E["Configuration copied to<br/>/armbian/homeassistant/config"]
    E --> F["Home Assistant Container started"]
```

Automations, integrations and history are kept. Supervised add-ons, however, are not carried
over (see [below](#add-ons-and-hacs)).

## First launch

Open in a browser, from a computer or a phone on the same network:

```
http://rk3318-box.local:8123
```

(or `http://<box-IP>:8123` if the `.local` name does not respond).

The Home Assistant onboarding wizard appears. Its screens and labels change between versions;
broadly:

| Screen | What to do |
|---|---|
| Welcome | choose to **create** a new smart home (or to restore a backup, see [Backups](#backups)) |
| Owner account | name, username and **a long password**, written down somewhere safe: this account has full rights |
| Home location | place the marker on the map: used for the weather and for sunrise and sunset times |
| Country, language, units, currency | as appropriate (for example: France, English, metric, euro) |
| Anonymous data sharing (analytics) | optional, your choice; everything works without it |
| Discovered devices | Home Assistant shows what it has already found on the network; you can skip this and come back later |

## Finding your way around the interface

```
+-------------------+----------------------------------------------------------+
| = Home Assistant  |  Overview                                    [?]  [/]    |
+-------------------+----------------------------------------------------------+
| > Overview        |  +----------------+  +----------------+  +-------------+ |
|   Energy          |  | Weather        |  | Living room    |  | Entrance    | |
|   Map             |  |  12 °C cloudy  |  |  (o) Lamp   ON |  | Door closed | |
|   Logbook         |  +----------------+  |  21.5 °C       |  +-------------+ |
|   History         |                      +----------------+                  |
|   Media           |  +----------------+  +----------------+                  |
|                   |  | Bedroom        |  | People         |                  |
|                   |  |  Shutter  50 % |  |  Home          |                  |
|                   |  +----------------+  +----------------+                  |
|-------------------|                                                          |
|   Developer tools |                                                          |
|   Settings        |  <-- integrations, automations, backups, accounts        |
|   Notifications   |                                                          |
|   (profile)       |  <-- language, theme, account password                   |
+-------------------+----------------------------------------------------------+
  [?] search    [/] pencil: edit the dashboard
```

- **Sidebar (left)**: the main sections. The most used after the overview is **Settings**.
- **Overview**: the dashboard, built automatically at first.
- **Profile** (at the bottom): personal preferences (language, light/dark theme).

## First steps

### Adding devices (integrations)

An **integration** is the connector between Home Assistant and a brand or a protocol
(Philips Hue, IKEA, Shelly, Sonos, Google Cast, Matter, weather…).

1. **Settings → Devices & services**.
2. First look at the **"Discovered"** area at the top: Home Assistant lists there the devices it
   found on the network by itself. Click **Configure** for each one.
3. For the rest: the **"Add integration"** button (bottom right), type the brand name, then
   follow the wizard (it may ask you to press a button on the device, or for the brand
   account's credentials).

```mermaid
flowchart LR
    A["Settings"] --> B["Devices & services"]
    B --> C{"Device in<br/>“Discovered”?"}
    C -- "yes" --> D["Configure"]
    C -- "no" --> E["Add integration<br/>+ brand name"]
    D --> F["Devices and entities<br/>available"]
    E --> F
```

Each device provides **entities**: for example, a smart plug gives a switch (on/off) and a
sensor (power consumption). Automations and dashboards work with these entities.

> **Note** — USB radio dongles (Zigbee, Z-Wave) plugged into the box are visible to Home
> Assistant: the container runs in privileged mode for that purpose.

### A first automation: turn on a lamp at sunset

1. **Settings → Automations & scenes → Create automation → Create new automation**.
2. **Trigger** ("When"): *Add trigger* → **Sun** → event **Sunset** (an offset is possible, for
   example `-00:15:00` for 15 minutes before).
3. **Action** ("Then do"): *Add action* → **Light** → **Turn on** → choose the lamp.
4. **Save**, give it a name ("Living room lamp at sunset").

```
WHEN     Sun: sunset (offset -00:15:00)
THEN     Light: turn on  -> Living room lamp
```

Sunset times are calculated from the location given at first launch. To test without waiting
for the evening: the automation's `⋮` menu → **Run actions** (runs the actions immediately).

### Customising the dashboard

The **Overview** dashboard fills itself. To create one of your own:

1. **Settings → Dashboards → Add dashboard**.
2. Open it, then the pencil (edit) at the top right to switch to edit mode.
3. **Add card**: choose a type (button, weather, graph, thermostat…) and the entities to show.

The exact menu names may vary from one Home Assistant version to another; the official
documentation (home-assistant.io) is the reference.

## Mobile app

The official **Home Assistant** app (called *Companion*) exists for **Android** (Google Play,
F-Droid) and **iOS / iPadOS** (App Store). It gives access to the dashboards, sends
notifications, and can provide Home Assistant with information from the phone (location,
battery) if allowed.

1. Install the app and open it.
2. If it does not find the server by itself, enter the address manually:
   `http://<box-IP>:8123` (on a phone, the IP address is more reliable than the `.local` name).
3. Log in with a Home Assistant account.

**From outside the home**: Home Assistant is not exposed on the Internet (this is intentional,
for security). To reach it while away, turn on the **WireGuard** VPN on the phone (see
[wireguard.md](wireguard.md)): the phone then behaves "as if at home" and the same address
`http://<box-IP>:8123` works.

```mermaid
flowchart LR
    T["Phone<br/>(4G / outside WiFi)"] -- "WireGuard tunnel<br/>UDP 51820" --> B["RK3318 box"]
    B --> HA["Home Assistant<br/>:8123"]
```

## Backups

### From the interface

**Settings → System → Backups** lets you, in recent versions, create backups (optionally
scheduled). In Container mode, they are stored in `/armbian/homeassistant/config/backups`.
**Restoring them is not automated** as it is on Home Assistant OS: expect to do it by hand.

### Full copy of the configuration folder (recommended)

The whole installation lives in `/armbian/homeassistant/config`. Copying it is the safest
backup. On the box:

```sh
sudo docker stop homeassistant
sudo tar -czf ~/homeassistant-config-$(date +%Y%m%d).tar.gz -C /armbian/homeassistant config
sudo docker start homeassistant
```

The file `homeassistant-config-YYYYMMDD.tar.gz` appears in the home folder. Then fetch it to
the computer, for example from a terminal on the computer:

```sh
scp user@rk3318-box.local:homeassistant-config-*.tar.gz .
```

> **Warning** — This archive contains secrets (access tokens, integration passwords): keep it
> somewhere safe, never publish it.

To **restore** this archive on the box:

```sh
sudo docker stop homeassistant
sudo mv /armbian/homeassistant/config /armbian/homeassistant/config.old
sudo tar -xzf ~/homeassistant-config-YYYYMMDD.tar.gz -C /armbian/homeassistant
sudo docker start homeassistant
```

(replace `YYYYMMDD` with the archive's date; delete `config.old` once the restore has been
checked).

## Add-ons and HACS

In Container mode, the **Settings → Add-ons** menu (add-on store) **does not exist**. This is
not a problem for the essentials:

| Need | Solution in Container mode |
|---|---|
| Add a brand or a protocol | an **integration**: Settings → Devices & services (unchanged) |
| An add-on (Mosquitto, Zigbee2MQTT, Node-RED, ESPHome…) | the same software as a **separate Docker container**; each project publishes a Docker image and its documentation |
| Ad blocker | AdGuard Home is already provided by this repository ([adguard-home.md](adguard-home.md)) |
| Remote access | WireGuard is already provided by this repository ([wireguard.md](wireguard.md)) |
| Community integrations | **HACS** (Home Assistant Community Store), installed by hand in Container mode following its official documentation (hacs.xyz) |

> **Note** — HACS gives access to extensions not reviewed by Home Assistant: only install it if
> really needed, and follow its official "Container" procedure.

## Updating, stopping, removing

| Action | Command |
|---|---|
| Update to the latest stable version | `sudo /opt/yx-rk3318/apps/homeassistant.sh update` |
| Check that it is running | `sudo /opt/yx-rk3318/apps/homeassistant.sh status` |
| Restart | `sudo docker restart homeassistant` |
| Remove (data is **kept**) | `sudo /opt/yx-rk3318/apps/homeassistant.sh remove` |
| Reinstall later (picks up the kept data) | `sudo /opt/yx-rk3318/apps/homeassistant.sh install` |

A backup before each update is a good habit (see [Backups](#backups)). The interface reports
when a new version exists, but in Container mode the update is done with the `update` command
above, not from the interface.

To **also** erase all data (cannot be undone), after `remove`:

```sh
sudo rm -rf /armbian/homeassistant
```

## Troubleshooting

| Symptom | What to do |
|---|---|
| The `:8123` page does not open | `sudo /opt/yx-rk3318/apps/homeassistant.sh status`; try the IP address instead of `rk3318-box.local` |
| The status says "stopped or unreachable" | read the messages: `sudo docker logs --tail 50 homeassistant` |
| Home Assistant is very slow right after installation or an update | normal for a few minutes (components being prepared) |
| Automations run at the wrong time | check the time zone (`timedatectl`), change it with `sudo armbian-config --cmd GTZ001`, then `sudo /opt/yx-rk3318/apps/homeassistant.sh install` to apply it to the container |
| After a migration from Supervised, the log shows `Setup failed for 'hassio'` or `Missing SUPERVISOR environment variable` | harmless: this is the Supervisor integration, which no longer exists in Container mode. It can be ignored |
| A device is not discovered | add it by hand ("Add integration"); check that it is on the same network as the box |
| Owner account password lost | see the official Home Assistant documentation (reset procedure) |

To follow the messages live (Ctrl+C to quit):

```sh
sudo docker logs -f homeassistant
```

## Appendix — A user's front display setup

A complete, realistic example: the setup of one household that drives the box's front display
from Home Assistant. It combines the examples of
[display.md](display.md#driving-the-display-from-home-assistant) and adds a few fun touches.
**The entity names are examples**: replace them with your own (Settings → Devices & services →
Entities).

What this household wants:

| When | The front display shows |
|---|---|
| normally | the time, the living room temperature (`t 21`) and humidity (`H 45`), in turn every 5 s |
| at night | the same, dimmed (brightness 1 out of 8 from sunset to sunrise) |
| rain is coming | `RAIN` blinking for 30 s, then steady while the rain is imminent, then back to the rotation |
| nobody at home (the 3 phones are away) | nothing: the display is off; it comes back on as soon as one phone returns |
| every evening at 20:00 | a 5-second `pacman` animation |
| on request | every animation in turn, from a button on the dashboard |

A 7-segment digit cannot draw the degree sign, so the temperature reads `t 21` (21 °C), and the
display holds 4 characters at most: `t`, a space, then the value right-aligned. The
[OS updates alert](display.md#os-updates-alert) needs nothing in Home Assistant: it keeps
playing on top of all this when OS updates are waiting.

The household's entities:

| Entity | What it is |
|---|---|
| `binary_sensor.rain_imminent` | `on` when rain is expected within the hour (made from the weather integration) |
| `sensor.living_room_temperature` | living room temperature, in °C |
| `sensor.living_room_humidity` | living room humidity, in % |
| `device_tracker.phone_1`, `device_tracker.phone_2`, `device_tracker.phone_3` | the three phones (Home Assistant mobile app) |
| `sun.sun` | built into Home Assistant: `above_horizon` or `below_horizon` |

### configuration.yaml

The shell command, exactly as in [display.md](display.md#driving-the-display-from-home-assistant).
A default configuration already loads `automations.yaml` and `scripts.yaml` (the
`automation: !include automations.yaml` and `script: !include scripts.yaml` lines): keep them.
Restart Home Assistant after changing this file.

```yaml
shell_command:
  front_display: "yx-display {{ command }}"
```

### automations.yaml

**Brightness by the sun.** At sunset the display dims to 1, at sunrise it goes back to 8, and
the right level is set again when Home Assistant starts. The condition matters:
`brightness 1` or `brightness 8` also switches the display back on, so nothing is sent while
nobody is home.

```yaml
- alias: "Front display — brightness by the sun"
  id: front_display_brightness_sun
  triggers:
    - trigger: sun
      event: sunset
    - trigger: sun
      event: sunrise
    - trigger: homeassistant
      event: start
  conditions:
    - condition: template
      value_template: >-
        {{ expand('device_tracker.phone_1', 'device_tracker.phone_2',
           'device_tracker.phone_3') | selectattr('state', 'eq', 'home') | list | count > 0 }}
  actions:
    - action: shell_command.front_display
      data:
        command: "brightness {{ 1 if is_state('sun.sun', 'below_horizon') else 8 }}"
```

**Rain.** When rain becomes imminent, `RAIN` blinks for 30 seconds then stays steady. When the
risk is over, the rotation automation below is run again, which puts the time back.

```yaml
- alias: "Front display — rain"
  id: front_display_rain
  triggers:
    - trigger: state
      entity_id: binary_sensor.rain_imminent
      to: "on"
      id: rain
    - trigger: state
      entity_id: binary_sensor.rain_imminent
      to: "off"
      id: dry
  actions:
    - if: "{{ trigger.id == 'rain' }}"
      then:
        - action: shell_command.front_display
          data:
            command: "show RAIN --blink 30"
      else:
        - action: automation.trigger
          target:
            entity_id: automation.front_display_clock_temperature_humidity
```

**Presence.** When the last phone leaves, the display goes off. When one comes back, it goes
on again at the brightness that suits the time of day.

```yaml
- alias: "Front display — presence"
  id: front_display_presence
  triggers:
    - trigger: state
      entity_id:
        - device_tracker.phone_1
        - device_tracker.phone_2
        - device_tracker.phone_3
  actions:
    - action: shell_command.front_display
      data:
        command: >-
          {%- set someone_home = expand('device_tracker.phone_1', 'device_tracker.phone_2',
              'device_tracker.phone_3') | selectattr('state', 'eq', 'home') | list | count > 0 -%}
          {{ ('brightness %d' % (1 if is_state('sun.sun', 'below_horizon') else 8))
             if someone_home else 'off' }}
```

**Clock, temperature, humidity.** Every 5 minutes (and when Home Assistant starts), the rotation
is sent again with fresh values; the box then shows the time, `t 21` and `H 45` in turn, 5
seconds each. The condition keeps `RAIN` on the display while the rain is imminent.

```yaml
- alias: "Front display — clock, temperature, humidity"
  id: front_display_clock_temperature_humidity
  triggers:
    - trigger: time_pattern
      minutes: "/5"
    - trigger: homeassistant
      event: start
  conditions:
    - condition: state
      entity_id: binary_sensor.rain_imminent
      state: "off"
  actions:
    - action: shell_command.front_display
      data:
        command: >-
          rotate 5 clock
          "t{{ '%3d' % (states('sensor.living_room_temperature') | float(0) | round(0) | int) }}"
          "H{{ '%3d' % (states('sensor.living_room_humidity') | int(0)) }}"
```

**The evening touch.** At 20:00, Pac-Man crosses the display for 5 seconds, then whatever was
shown before comes back by itself (`animate` changes nothing else). If the display is off,
nothing is visible.

```yaml
- alias: "Front display — pacman at 20:00"
  id: front_display_pacman_evening
  triggers:
    - trigger: time
      at: "20:00:00"
  actions:
    - action: shell_command.front_display
      data:
        command: "animate pacman 5"
```

### scripts.yaml

A script that plays every animation in turn (3 seconds each, 21 seconds in all). A script,
unlike an automation, can be started from a dashboard button.

```yaml
front_display_demo:
  alias: "Front display — demo"
  icon: mdi:animation-play
  sequence:
    - action: shell_command.front_display
      data:
        command: "demo 3"
```

### The dashboard button

On a dashboard: pencil (edit) → **Add card** → **Button**, then switch the card editor to
YAML mode (*Show code editor*) and paste:

```yaml
type: button
name: Display demo
icon: mdi:animation-play
show_state: false
tap_action:
  action: perform-action
  perform_action: script.front_display_demo
```

### Checking it from the box

```sh
yx-display status
```

The "Mode" line shows the rotation sent by Home Assistant (or `RAIN`), the "Brightness" line
the level and `power: on` or `off`, and the "Update alert" line the alert animation and the
number of waiting OS updates.
