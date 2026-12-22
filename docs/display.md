# The front LED display

The front panel of the H96 Max RK3318 has a small display: **4 digits**, a central **colon**
and **six icons**. Under Android, it shows the time. Under Armbian, it stays dark until the
right board variant is declared. This repository puts it to use: it shows the local time,
and the icons light up according to the box's activity (USB, network, storage).

## Contents

- [What the front panel shows](#what-the-front-panel-shows)
- [How it works](#how-it-works)
- [Controlling the display: yx-display](#controlling-the-display-yx-display)
- [Animations](#animations)
- [OS updates alert](#os-updates-alert)
- [Driving the display from Home Assistant](#driving-the-display-from-home-assistant)
- [Validation tests](#validation-tests)
- [The other board variants](#the-other-board-variants)
- [How this box's variant was identified](#how-this-boxs-variant-was-identified)
- [Troubleshooting](#troubleshooting)

## What the front panel shows

Schematic diagram (the exact position of the icons may differ from one case to another):

```
   +-----------------------------------------------------------+
   |                                                           |
   |  (alarm)    _     _       _     _      (usb)   (pause)    |
   |  timer     |_|   |_|  o  |_|   |_|                        |
   |            |_|   |_|  o  |_|   |_|     (play)  (lan)      |
   |                                                (wlan)     |
   |           digit   digit    digit  digit                    |
   |             1      2   :    3      4                      |
   +-----------------------------------------------------------+
```

| Element | Name in the system | What drives it |
|---|---|---|
| 4 digits | `/sys/class/leds/display` (message) | the `yx-display-clock` service: local time `HH:MM` |
| colon | `display::colon` | the clock service: it **blinks** every second |
| timer icon | `display::alarm` | nothing (off, available) |
| USB icon | `display::usb` | kernel trigger `usb-host`: USB activity |
| pause icon | `display::pause` | kernel trigger `mmc2`: activity of the mmc2 storage controller |
| play icon | `display::play` | kernel trigger `mmc0`: activity of the mmc0 storage controller |
| wired network icon | `display::lan` | kernel trigger `stmmac-0:00:link`: Ethernet cable plugged in and link up |
| WiFi icon | `display::wlan` | kernel trigger `mmc1`: activity of the WiFi chip (connected over SDIO) |

A **trigger** is a Linux kernel rule that lights an LED in response to an event. These
triggers are chosen by the Armbian overlay, not by this repository. The "pause", "play" and
"WiFi" icons therefore blink briefly as reads and writes happen: a quick flicker is normal.

## How it works

```mermaid
flowchart TD
    A["/boot/armbianEnv.txt<br/>overlays=... rk3318-box-led-conf5"] --> B["Armbian overlay<br/>rk3318-box-led-conf5<br/>(“YX_RK3318 boards”)"]
    B --> C["i2c-gpio bus<br/>(two GPIO pins of the processor)"]
    C --> D["FD6551 chip<br/>address 0x24"]
    D --> E["tm16xx kernel driver"]
    E --> F["/sys/class/leds/display<br/>(4 characters)"]
    E --> G["/sys/class/leds/display::*<br/>(colon + 6 icons)"]
    F --> H["yx-display<br/>(command)"]
    G --> H
    H --> I["yx-display-clock.service<br/>(clock at boot)"]
    G --> J["Kernel triggers<br/>usb-host, mmc0, mmc1, mmc2, Ethernet link"]
```

In plain terms:

1. **The overlay** is a small add-on to the hardware description (*device tree overlay*).
   Armbian loads it at boot if it is listed on the `overlays=` line of the
   `/boot/armbianEnv.txt` file. `rk3318-config` writes this line when you choose
   "YX_RK3318 boards" (see [installation.md](installation.md#6-select-the-board-with-rk3318-config)).
2. The overlay declares a **software i2c bus** on two pins of the processor, and on it the
   **FD6551 chip** at address `0x24`, with the mapping between its outputs and the
   segments of the digits and icons.
3. The Linux kernel's **`tm16xx` driver** (included in the Armbian kernel) drives the chip and
   exposes the display as a set of LEDs in `/sys/class/leds`.
4. This repository's **`yx-display`** tool writes to these files, and the
   **`yx-display-clock`** service continuously shows the time on them (or a text, an
   animation, the [OS updates alert](#os-updates-alert)).

This repository neither compiles nor modifies any driver: it uses those of the Armbian kernel.

## Controlling the display: yx-display

`yx-display` is installed by `install.sh` in `/usr/local/sbin`. `yx-display help` shows the full
help.

### The principle: one service that displays, commands that choose

```mermaid
flowchart LR
    U["You (SSH)"] -- "yx-display show / rotate / icon…" --> S[("/var/lib/yx-display/state.conf<br/>saved state")]
    H["Home Assistant<br/>(shell_command)"] -- "yx-display …" --> S
    S -- "re-read every second" --> C["yx-display-clock service"]
    C --> A["display"]
```

The `yx-display-clock` service is the only one that draws the digits. It re-reads the state every
second and displays what is requested. The commands, run by you or by Home Assistant, only
change this state. So there is never a conflict: the last command wins, and
`yx-display mode clock` restores the default display.

### The default configuration

With no settings at all, or after `yx-display mode clock`, `icon all auto` and `brightness 8`:

| Element | Default |
|---|---|
| Digits | the local time `HH:MM` (`clock` mode) |
| Colon | blinks every second |
| Icons | `auto` mode: each follows real activity (USB plugged in, network cable, WiFi and storage activity); the timer stays off |
| Brightness | 8 out of 8 (maximum) |
| Update alert | `curtain`: plays for about 3 s out of 13 while OS updates are waiting (see [OS updates alert](#os-updates-alert)) |

### The commands

| Command | Effect |
|---|---|
| `yx-display mode` | prints the current mode: `clock`, `text` or `rotate` |
| `yx-display mode clock` | **default display**: the time `HH:MM`, blinking colon |
| `yx-display show TEXT` | shows up to 4 characters instead of the time (`text` mode) |
| `yx-display show TEXT --blink [SEC]` | same, blinking (forever, or for SEC seconds then steady: `--blink 60`) |
| `yx-display blink on` / `off` / `SEC` | makes the shown text blink, or not (`SEC`: for SEC seconds) |
| `yx-display rotate SEC ITEM…` | cycles through the items every SEC seconds; the item `clock` is the time |
| `yx-display clear` | blanks the digits (empty `text` mode) |
| `yx-display effects` | lists the animations |
| `yx-display animate EFFECT [SEC]` | plays an animation for SEC seconds (default 10), then goes back; `EFFECT` may also be `random`; `animate stop` stops it (see [Animations](#animations)) |
| `yx-display demo [SEC]` | plays every animation in turn (default 4 s each) |
| `yx-display update-alert [EFFECT\|random\|off]` | prints or sets the animation shown when OS updates are available (default: `curtain`); it alternates with the current display (see [OS updates alert](#os-updates-alert)) |
| `yx-display check-updates [--refresh]` | counts the installable OS updates (root, on the box; `--refresh` runs `apt-get update` first); run by the `yx-display-updates` timer |
| `yx-display icon NAME on` / `off` / `auto` | switches an icon on, off, or hands it back to the kernel (`auto` = real activity) |
| `yx-display icon all on` / `off` / `auto` | the same for all icons |
| `yx-display brightness` / `brightness N` | reads / sets the brightness (0 = off, N = maximum, usually 8) |
| `yx-display off` / `on` | switches the whole display off (digits and icons) / back on at the saved brightness |
| `yx-display status` | driver, mode, alert and icon status |
| `yx-display apply` | re-applies the saved icons and brightness |
| `yx-display clock` | the rendering loop (started by the `yx-display-clock` service, not for you) |
| `yx-display help` | the help below |

`yx-display help` prints:

```
Usage: yx-display <command> [arguments]

What the digits show (rendered by the yx-display-clock service)
  mode                          print the current mode
  mode clock                    default mode: the time HH:MM, blinking colon
  show TEXT [--blink [SEC]]     show up to 4 characters instead of the time;
                                --blink: blink (forever, or for SEC seconds then steady)
  blink on|off|SEC              make the shown text blink (SEC: for SEC seconds)
  rotate SEC ITEM...            cycle through items every SEC seconds;
                                the item "clock" is the time (e.g.: rotate 5 clock "t 21" "H 45")
  clear                         blank the digits (empty text mode)

Animations
  effects                       list the animations: k2000 equalizer wave rain curtain snake pacman
  animate EFFECT [SEC]          play an animation for SEC seconds (default 10), then go back;
                                EFFECT may also be "random"; "animate stop" stops it
  demo [SEC]                    play every animation in turn (default 4 s each)
  update-alert [EFFECT|random|off]
                                print or set the animation shown when OS updates are available
                                (default: curtain); it alternates with the current display
  check-updates [--refresh]     count the installable OS updates (root, on the box; --refresh runs
                                apt-get update first); run by the yx-display-updates timer

Icons and brightness
  icon NAME on|off|auto         switch an icon on, off, or hand it back to the kernel (auto = real
                                activity). NAME: usb, wire (wired network), wifi, play, pause, timer,
                                colon, all
  brightness [0-N]              read or set the brightness (N = maximum, usually 8)
  on | off                      switch the whole display on or off (the brightness is kept)

Misc
  status                        driver, mode, alert and icon status
  apply                         re-apply the saved icons and brightness
  clock                         rendering loop (started by the yx-display-clock service)
  help                          this help

State saved in: /var/lib/yx-display/state.conf
In auto mode, icons follow: usb → USB device, wire → network cable plugged in, wifi, play, pause →
activity of the mmc1, mmc0, mmc2 controllers, timer → nothing, colon → the clock.
```

Icon names, as printed on the front panel:

| Name (`NAME`) | Icon | In `auto` mode, it lights up when… |
|---|---|---|
| `usb` | USB | a USB device is plugged in |
| `wire` | wired network | an Ethernet cable is connected |
| `wifi` | WiFi | there is activity on the `mmc1` controller (the WiFi chip) |
| `play` | play | there is activity on `mmc0` |
| `pause` | pause | there is activity on `mmc2` |
| `timer` | timer | never (no trigger): drive it with `on` / `off` |
| `colon` | colon | it blinks with the clock; `on` = steady, `off` = off |

All settings are **saved** in `/var/lib/yx-display/state.conf` and re-applied at
boot.

```sh
sudo yx-display status
sudo yx-display brightness 2                     # more discreet at night
sudo yx-display icon wifi off                    # stop the WiFi icon from blinking
sudo yx-display show "HA 9"                      # a text instead of the time
sudo yx-display show RAIN --blink 60             # blinks for a minute, then stays steady
sudo yx-display rotate 5 clock "t 21" "H 45"     # time, temperature, humidity
sudo yx-display mode clock                       # back to the time
sudo yx-display animate pacman 5                 # a 5-second animation, then back
sudo yx-display off                              # blank display; "sudo yx-display on" to turn it back on
```

Actual output of `yx-display status` on the box, in the default configuration:

```
Armbian overlay : overlays=rk3318-box-led-conf5
tm16xx module   : loaded
Display         : 4 characters, message '2110'
Mode            : clock (time)
Update alert    : curtain (OS updates available: 0)
Brightness      : 8/8 (saved: 8, power: on)
Clock service   : active
  usb    auto (0, trigger usb-host)
  wire   auto (0, trigger stmmac-0:00:link)
  wifi   auto (0, trigger mmc1)
  play   auto (0, trigger mmc0)
  pause  auto (0, trigger mmc2)
  timer  auto (0, trigger none)
  colon  auto (1, trigger none)
```

A 7-segment display cannot draw everything: digits, space and some letters come out well
(`HA 9`, `t 21`, `H 45`), others are approximate (`RAIN` shows up roughly as "rAIn"). The
degree symbol does not exist.

The service:

```sh
systemctl status yx-display-clock               # status
sudo systemctl disable --now yx-display-clock   # stop it for good (nothing is displayed on its own any more)
sudo systemctl enable --now yx-display-clock    # re-enable it
```

The displayed time is the local time: if it is off, set the time zone with
`sudo armbian-config --cmd GTZ001`.

## Animations

The display can also play short animations, drawn with the segments of the 4 digits. An
animation plays **on top of** the current display (clock, text or rotation), then hands it
back: nothing else is changed, the brightness included.

```sh
yx-display effects                       # list the animations
sudo yx-display animate k2000            # play k2000 for 10 s, then go back
sudo yx-display animate rain 30          # rain for 30 s
sudo yx-display animate random 20        # one effect, picked at random, for 20 s
sudo yx-display animate stop             # stop now
sudo yx-display demo                     # every animation in turn, 4 s each (28 s)
sudo yx-display demo 2                   # the same, 2 s each
```

| Effect | What you see |
|---|---|
| `k2000` | a full column sweeps back and forth, with a half-column tail (like the car in the TV series) |
| `equalizer` | 8 columns go up and down at random, like a VU meter |
| `wave` | a zigzag wave travels to the right |
| `rain` | drops fall in random columns, upper half then lower half |
| `curtain` | columns open from the centre, then close |
| `snake` | a 4-segment snake runs around the display |
| `pacman` | a chomping "C" crosses the display, eating the pellets (middle bars) |
| `random` | one of the above, picked at random (with `animate`, drawn once for the whole run; for the update alert, a new one at each alert) |

During an animation the colon is switched off. `animate stop` also stops a `demo`, and
`yx-display mode clock` stops both.

### How the animations are drawn

A 7-segment display normally only shows characters. The `tm16xx` driver turns each character into
segments through a table, `map_seg7` (in `/sys/class/leds/display`): one byte per ASCII code,
where bit 0 is segment a (top), bit 1 b, … bit 6 g (middle). The **control codes 0x01 to 0x1F**
of this table are never used by text. `yx-display` re-maps them on the fly to the segment
patterns an animation needs (up to 31 at once), then writes those codes as the "message": each
digit then shows exactly the pattern wanted. Ordinary characters are left untouched, so texts and
the clock keep displaying normally, and the **brightness is not changed**.

Most effects treat the 4 digits as **8 vertical columns** (the left and right sides of each
digit), each split into an upper and a lower half: enough for sweeps, bars and drops.

## OS updates alert

When **OS updates** (Debian, Armbian, kernel) are waiting to be installed, the display
**alternates** the current content (clock, text or rotation) for about **10 seconds** with the
**alert animation** for about **3 seconds**, and so on, at the **same brightness**. It stops by
itself once the box is up to date. Docker Engine updates are not counted: with the recommended
automatic-update choice, Docker Engine updates itself (see
[installation.md](installation.md#10-updates)).

The default animation is `curtain`. To change it:

```sh
yx-display update-alert                  # print the current choice
sudo yx-display update-alert pacman      # any effect from "yx-display effects"
sudo yx-display update-alert random      # a different effect each time
sudo yx-display update-alert off         # no alert at all
```

`first-config.sh` asks for this choice at its "5/7 Automatic updates" step (curtain suggested).
While the display is off (`yx-display off`), no alert is shown; an animation requested with
`animate` or `demo` has priority over the alert.

### How the updates are counted

```mermaid
flowchart LR
    T["yx-display-updates-refresh.timer<br/>5 min after boot, then every 6 h"] --> R["yx-display check-updates --refresh<br/>(apt-get update + count)"]
    A["any apt / dpkg run<br/>(update.sh, apt upgrade…)"] --> H["apt hook<br/>99-yx-display-updates"]
    H --> C["yx-display check-updates<br/>(count only)"]
    R --> S[("state.conf<br/>UPDATES=N")]
    C --> S
    S --> D["yx-display-clock<br/>alert while N > 0"]
```

- `sudo yx-display check-updates` counts the packages a `full-upgrade` would install (Docker
  excluded), saves the number and prints it. `--refresh` runs `apt-get update` first, to learn
  about new versions.
- The **`yx-display-updates-refresh.timer`** timer runs `check-updates --refresh` 5 minutes after
  boot, then every 6 hours.
- The **apt hook** `/etc/apt/apt.conf.d/99-yx-display-updates` recounts after **every** apt run
  (through the `yx-display-updates` service). So the alert stops right after
  `sudo /opt/yx-rk3318/update.sh`.

`install.sh` and `update.sh` install all of this. To see the current state, look at the
"Update alert" line of `yx-display status`:

```
Update alert    : curtain (OS updates available: 3)
```

To check the timer: `systemctl list-timers yx-display-updates-refresh.timer`.

## Driving the display from Home Assistant

`apps/homeassistant.sh install` gives the Home Assistant container the `yx-display` command and the
state file. Home Assistant only needs a **shell command**. Add the following to
`/armbian/homeassistant/config/configuration.yaml`, then restart Home Assistant
(Settings → System → Restart):

```yaml
shell_command:
  front_display: "yx-display {{ command }}"
```

Each automation then calls the `shell_command.front_display` action with the desired command.
The examples below can be pasted into `automations.yaml`, or into the automation editor in
YAML mode. **The entity names (`sensor.…`, `device_tracker.…`) are examples**: replace them
with your own (Settings → Devices & services → Entities).

### Priority order between the automations

```mermaid
flowchart TD
    P{"Anyone at home?"} -- no --> OFF["yx-display off"]
    P -- yes --> R{"Rain imminent?"}
    R -- yes --> RAIN["show RAIN --blink 60"]
    R -- no --> ROT["rotate: time · temperature · humidity"]
```

The last command sent wins. The examples therefore protect each other: the rotation does not
apply while it is raining, and the end of the rain restarts the rotation.

### 1. Brightness according to the sun

Note: `brightness N` with N greater than 0 also switches the display back on after
`yx-display off`. If you combine this example with example 3, add a presence condition (as in the
[full example of the Home Assistant guide](home-assistant.md#appendix--a-users-front-display-setup)).

```yaml
- alias: "Front display — brightness according to the sun"
  triggers:
    - trigger: sun
      event: sunset
      id: night
    - trigger: sun
      event: sunrise
      id: day
  actions:
    - action: shell_command.front_display
      data:
        command: "brightness {{ 2 if trigger.id == 'night' else 8 }}"
```

### 2. "RAIN" blinks when rain is approaching, then stays displayed

You need a sensor that switches to `on` when rain is coming. Example:
`binary_sensor.rain_imminent`, created from your weather integration (Météo-France provides a
"next rain" sensor for the coming hour). You have to create this sensor yourself: the name is an
example.

```yaml
- alias: "Front display — rain"
  triggers:
    - trigger: state
      entity_id: binary_sensor.rain_imminent
  actions:
    - if: "{{ trigger.to_state.state == 'on' }}"
      then:
        - action: shell_command.front_display
          data:
            command: "show RAIN --blink 60"
      else:
        - action: automation.trigger
          target:
            entity_id: automation.front_display_clock_temperature_humidity
```

### 3. Off when none of the three phones is at home

The phones must be tracked by a presence integration: the one for your internet router,
the Home Assistant mobile app, or the "Ping" integration.

```yaml
- alias: "Front display — presence"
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
          {{ 'on' if expand('device_tracker.phone_1', 'device_tracker.phone_2',
             'device_tracker.phone_3') | selectattr('state', 'eq', 'home') | list | count > 0
             else 'off' }}
```

### 4. Alternate the time, the temperature and the humidity

Updated every 5 minutes: `t 21` for 21 °C, `H 45` for 45 % humidity.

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

### Back to the default display

```yaml
- action: shell_command.front_display
  data:
    command: "mode clock"
```

To check from the box what Home Assistant has requested: `yx-display status` (the "Mode"
and "Brightness" lines).

Animations work the same way, for example `command: "animate pacman 5"` (see
[Animations](#animations)). A complete, commented setup combining all of the above is in the
[Home Assistant guide](home-assistant.md#appendix--a-users-front-display-setup).

## Validation tests

The `tests/validate-display.sh` script checks the display **on the box**. It pauses the
clock service during the tests, then restarts it and hands the icons back to their
triggers.

```sh
sudo /opt/yx-rk3318/tests/validate-display.sh                 # automatic checks
sudo /opt/yx-rk3318/tests/validate-display.sh --interactive   # + visual checks
```

### Automatic checks (D1 to D14)

| Check | Verifies that… |
|---|---|
| D1 | the machine is an RK3318 box (device tree `rockchip,rk3318-box`) |
| D2 | the `rk3318-box-led-conf5` overlay is declared in `/boot/armbianEnv.txt` |
| D3 | the `tm16xx` kernel module is loaded |
| D4 | the FD6551 chip (address `0x24`) is bound to the driver |
| D5 | the display is exposed in `/sys/class/leds/display` |
| D6 | it has 4 characters |
| D7 | its brightness is adjustable (maximum greater than 0) |
| D8 | each of the icons is present: `alarm`, `usb`, `pause`, `play`, `colon`, `lan`, `wlan` (one line per icon) |
| D9 | the message "8888" can be written and read back |
| D10 | a short message "12" is accepted |
| D11 | brightness 1 can be written and read back (then the previous value is restored) |
| D12 | the `yx-display` tool is installed |
| D13 | the clock service is enabled at boot |
| D14 | after restarting the service, the display shows the current time (checked only if the service was running before the test) |

### Visual checks (V1 to V8, with `--interactive`)

The script writes to the front panel then asks a question; look at the box and answer `y` (yes)
or `n` (no).

| Check | The front panel must show… |
|---|---|
| V1 | "88:88" with all segments and all icons lit |
| V2 | "1234", icons off (order of the digits from left to right) |
| V3 | "0567" (shapes of the digits) |
| V4 | "HA 9" (letters and space) |
| V5 | "HA 9" noticeably dimmer (minimum brightness) |
| V6 | each icon on its own, lit by `yx-display icon NAME on`: `usb`, `wire`, `wifi`, `play`, `pause`, `timer` (one question per icon) |
| V7 | a completely dark display (`yx-display off`) |
| V8 | "HA 9" lit again (`yx-display on`) |

During V1 to V8, an icon driven by a trigger (WiFi, pause…) may flash for a
moment: only the requested shape matters.

### Reading the result

Each check prints a green `✔` line (passed) or a red `✘` line (failed), then a summary:

```
==> Automatic checks
 ✔  D1  RK3318 board (device tree rockchip,rk3318-box)
 ✔  D2  overlay rk3318-box-led-conf5 declared in /boot/armbianEnv.txt
 ...
 ✔  D14 clock shows the current time (1234)

 ✔  Display: 20 checks passed.
```

The script's **exit code** is the **number of failures**: `0` means everything is green.
To show it right after the test:

```sh
echo $?
```

The first failure in order usually points to the cause: for example D2 failing
(overlay missing) logically causes D3 to D11 to fail too.

## The other board variants

RK3318 boxes are made by many manufacturers, with different display chips and
wiring. `rk3318-config` offers one entry per known variant; each one enables
a different overlay.

| Choice in `rk3318-config` | Overlay | Display chip |
|---|---|---|
| Generic (like RK3318_V1.x) | `rk3318-box-led-conf1` | none declared |
| Generic + wifi on sdmmc-ext | `rk3318-box-led-conf4` | none declared |
| X88_PRO_B boards | `rk3318-box-led-conf2` | FD628 |
| MXQ-RK3328-D4 boards (w/ RK805) | `rk3318-box-led-conf3` | none declared |
| **YX_RK3318 boards** (the H96 Max of this repository) | **`rk3318-box-led-conf5`** | **FD6551** |
| T98_RK3318 boards | `rk3318-box-led-conf6` | FD650 |
| T9_RK3318 boards | `rk3318-box-led-conf7` | FD6551 |

The scripts and tests in this repository target the **YX_RK3318** variant (`conf5`). On another
variant, `yx-display` may work if the chip is handled by the same driver, but the
icon names differ and tests D2 and D8 will fail.

## How this box's variant was identified

The silkscreen on the motherboard ("YX_RK3318") points to `conf5`, but `conf7` (T9) uses
the same FD6551 chip. To decide without rebooting for each attempt:

```mermaid
flowchart LR
    A["Candidate Armbian overlays<br/>conf5 first, then conf7, conf6, conf2"] --> B["Extraction of the<br/>“display” part only"]
    B --> C["Hot loading<br/>through configfs"]
    C --> D["Writing “8888”<br/>+ all the icons"]
    D --> E{"What does the<br/>front panel show?"}
    E -- "clear “88:88”" --> F["conf5 selected"]
    F --> G["Cross-check:<br/>“12:34” read back identically"]
```

1. The "display" part of the candidate overlays (conf5, conf7, conf6, conf2) was extracted,
   so that they could be loaded one by one **on the fly** through the kernel's *configfs* interface
   (`/sys/kernel/config/device-tree/overlays`), without touching `/boot` or rebooting.
   The first one tried, `conf5`, worked: the others did not need to be loaded.
2. With the YX_RK3318 variant (`conf5`, FD6551 chip), sending "8888" with all the
   icons produced a readable "88:88" on the front panel, along with the timer, USB, play
   and wired network icons (the WiFi and pause icons only appeared fleetingly, at the pace of
   their triggers).
3. Cross-check: "12:34" was requested, with the colon and without icons, and was read
   exactly as "12:34" on the front panel — digit order and segments correct.

These two checks are the ones replayed by checks V1 and V2.

## Troubleshooting

| Symptom | What to do |
|---|---|
| The front panel stays dark | `yx-display status`: it tells you whether the overlay is declared, whether the `tm16xx` module is loaded and whether the display exists |
| `yx-display status` shows `Display : MISSING` | check the `overlays=` line (below), then reboot |
| The overlay is on the line but nothing changes | an overlay is only taken into account at boot: `sudo reboot` |
| The digits show garbled segments | wrong variant chosen: run `sudo rk3318-config` again and choose "YX_RK3318 boards", then reboot |
| The display works but does not show the time | `systemctl status yx-display-clock`; restart it: `sudo systemctl restart yx-display-clock` |
| The time is off | time zone: `sudo armbian-config --cmd GTZ001` |
| An icon stays on or off | normal: it follows its trigger (for example "lan" stays on as long as the Ethernet cable is plugged in) |
| An animation keeps coming back every 13 s | OS updates are waiting: `sudo /opt/yx-rk3318/update.sh`, or `sudo yx-display update-alert off` (see [OS updates alert](#os-updates-alert)) |
| The alert stays after updating | recount by hand: `sudo yx-display check-updates --refresh` (it prints the number of OS updates still waiting); `sudo apt list --upgradable` lists them |

Check the overlays line:

```sh
grep '^overlays=' /boot/armbianEnv.txt
```

It must contain `rk3318-box-led-conf5`, for example:

```
overlays=rk3318-box-led-conf5
```

(the other overlays present depend on what `rk3318-config` detected; do not
remove them). If `rk3318-box-led-conf5` is missing, the simplest is to run
`sudo /opt/yx-rk3318/first-config.sh` again (step 3/7) or `sudo rk3318-config`, then
reboot.

Finally, the full test:

```sh
sudo /opt/yx-rk3318/tests/validate-display.sh --interactive
```
