# Music Assistant: AirPlay 2 for DLNA speakers

Many speakers and amplifiers only speak **DLNA/UPnP** (an older HEOS, a network amplifier, a
TV…): an iPhone or a Mac does not list them as AirPlay speakers. [Music Assistant](https://www.music-assistant.io)
(free, open source) bridges the gap. Its **AirPlay Receiver** plugin announces each chosen speaker
as an AirPlay speaker, receives the music from the Apple device and plays it to the speaker over
DLNA.

```mermaid
flowchart LR
    iPhone["iPhone, iPad, Mac"] -- "AirPlay 2" --> AR
    subgraph Box["RK3318 box — container musicassistant (host network)"]
        AR["AirPlay Receiver<br/>one receiver per speaker"] --> MA["Music Assistant"]
    end
    MA -- "DLNA / UPnP" --> SP["DLNA speaker"]
```

## Contents

- [Is it for you?](#is-it-for-you)
- [Stable or beta](#stable-or-beta)
- [Installing](#installing)
- [First setup in the browser](#first-setup-in-the-browser)
- [Reconfiguring](#reconfiguring)
- [Updating, stopping, removing](#updating-stopping-removing)
- [Backups](#backups)
- [Troubleshooting](#troubleshooting)

## Is it for you?

| Good fit | Poor fit |
|---|---|
| music from Apple Music, Spotify, a podcast app… on a DLNA-only speaker | video: the sound arrives **about 5 seconds late** (buffering, documented by Music Assistant), so lips and sound drift apart |
| several DLNA speakers, each picked from the iPhone | perfect sync between a DLNA speaker and real AirPlay 2 speakers: DLNA has no shared clock, expect small offsets |
| a speaker that already speaks AirPlay 2 natively | nothing to do: it is already in the AirPlay list |

Check first which speakers already show up in the iPhone's AirPlay list: only the others need
the bridge. The box sends the audio twice through the home network (Apple device → box →
speaker): a box on WiFi works, a wired box is steadier.

## Stable or beta

| Channel | AirPlay received | Image |
|---|---|---|
| `stable` (default) | classic AirPlay (AirPlay 1): one speaker at a time from the iPhone, not in the Home app | `ghcr.io/music-assistant/server:latest` |
| `beta` | **AirPlay 2** from Music Assistant 2.12 (beta since December 2026): several speakers at once, together with other AirPlay 2 speakers | `ghcr.io/music-assistant/server:beta` |

The plugin itself is marked *alpha* by Music Assistant. Once a stable release brings AirPlay 2
(2.12 or later), switch back to `stable`: `sudo /opt/yx-rk3318/apps/musicassistant.sh install stable`.

## Installing

```sh
sudo /opt/yx-rk3318/apps/musicassistant.sh install          # stable channel
sudo /opt/yx-rk3318/apps/musicassistant.sh install beta     # beta channel (AirPlay 2)
```

| Item | Value |
|---|---|
| Container | `musicassistant` |
| Network | host network (`host`): speakers are found by multicast, AirPlay 2 needs UDP 319/320 |
| Address | `http://rk3318-box.local:8095` or `http://<box-IP>:8095` |
| Data and settings | `/armbian/musicassistant/data` |
| Docker Compose file | `/armbian/musicassistant/compose.yaml` |

`first-config.sh` also offers it (question "Install musicassistant?", default no).

## First setup in the browser

1. Open `http://rk3318-box.local:8095` and **create the administrator account** (user name and
   password of your choice, kept on the box only).
2. **Settings → Providers**: the **DLNA** provider is enabled by default. After a minute, your DLNA
   speakers appear in **Settings → Players**. If one is missing, check that it is on and on the
   same network as the box.
3. **Settings → Providers → Add → AirPlay Receiver**: tick the speakers to announce ("Choose
   your speakers"), then confirm.
4. **Beta channel only**: in the AirPlay Receiver settings, turn on **Receive AirPlay 2**.
5. On the iPhone: Control Center → AirPlay icon. Each speaker appears as
   `<speaker name> | Music Assistant`.

The speakers stay announced after a reboot of the box: everything is saved in
`/armbian/musicassistant/data`.

## Reconfiguring

Everything is done in the web interface, at `http://rk3318-box.local:8095`; no command is needed and
nothing is lost by an update.

| To… | Where |
|---|---|
| announce one more speaker, or stop announcing one | Settings → Providers → AirPlay Receiver → **Connected players** (or "Reconfigure") |
| change the name shown on the iPhone | Settings → Providers → AirPlay Receiver → **Advertised device name**; or rename the player in Settings → Players |
| switch AirPlay 2 on or off (beta) | Settings → Providers → AirPlay Receiver → **Receive AirPlay 2** |
| fix a sound delay on one speaker | Settings → Providers → AirPlay Receiver → **Lip sync correction for <speaker> (ms)** (beta) |
| a speaker changed its IP address and disappeared | nothing: DLNA rediscovers it; else restart: `sudo docker restart musicassistant` |
| change channel (stable ↔ beta) | `sudo /opt/yx-rk3318/apps/musicassistant.sh install stable` or `… install beta` (settings kept) |
| start again from scratch | `remove`, then `sudo rm -rf /armbian/musicassistant/data`, then `install` |

Music Assistant also has a Home Assistant integration (**Settings → Devices & services → Add →
Music Assistant**, address `http://localhost:8095`): its speakers then appear in Home Assistant
and can be used in automations.

## Updating, stopping, removing

| Action | Command |
|---|---|
| Update (stays on the current channel) | `sudo /opt/yx-rk3318/apps/musicassistant.sh update`, or everything at once: `sudo /opt/yx-rk3318/update.sh` |
| Check that it is running | `sudo /opt/yx-rk3318/apps/musicassistant.sh status` |
| Restart | `sudo docker restart musicassistant` |
| Remove (settings are **kept**) | `sudo /opt/yx-rk3318/apps/musicassistant.sh remove` |

Like Home Assistant, the container never updates itself: `update.sh` does it, when you choose.
Going back from beta to an *older* stable release is not supported by Music Assistant (its
settings may not load): the script asks before doing it.

## Backups

The settings are small. Copy them before an update or a channel change:

```sh
sudo tar -czf /var/backups/yx-rk3318/musicassistant-$(date +%F).tar.gz -C /armbian musicassistant
```

Restore: `remove`, extract the archive into `/armbian`, then `install`.

## Troubleshooting

| Symptom | Check |
|---|---|
| The speaker is not in the iPhone's AirPlay list | iPhone and box on the same network; `docker logs musicassistant 2>&1 \| grep -i airplay`; the speaker is ticked in the AirPlay Receiver |
| Only one speaker can be picked at a time | the receiver is in classic AirPlay: `stable` channel, or "Receive AirPlay 2" off |
| Log line "UDP port 319 or 320 is already used" at install | another AirPlay receiver (nqptp, shairport-sync) runs on the box: stop it |
| A few notes, long silences, then the iPhone takes the sound back | the WiFi link of the box is too weak for the audio going in and out (about 2.5 Mbit/s): `iw dev wlan0 link` should show a signal better than -65 dBm. Turn off **Bluetooth** on the sending iPhone or Mac (it shares the 2.4 GHz radio and was enough to fix it on the tested box), move the box closer to the router, or best, use a cable |
| Play/pause takes a few seconds | expected (about 5 s of buffering) |
