# Resilient Digital Signage on Ubuntu :penguin:

A light(enough)weight, self-healing digital signage system for Ubuntu. A single Linux PC drives multiple displays. Each display loops a video or displays an image and recovers on its own from crashes, reboots, power cuts and displays being switched off overnight.

It's built from standard Linux pieces (mpv, systemd user services, GNOME auto-login and udev). There's no commercial licence, no cloud dependency.

## Disclaimer:

Built with AI assistance; designed, debugged and tested on real hardware by me. It wrote scripts, I picked at them to make sure they were okay.



## Features

- **One video per screen, any number of screens** Each display loops its own video or shows an image on its own monitor.
- **Self-healing** systemd restarts a player within 5 seconds if it ever exits.
- **Survives power cuts** The PC powers back on, auto-logs in and starts every screen with no one present.
- **Handles displays turning off** A udev watcher detects displays reconnecting and puts each video back on the correct display.
- **Two-command setup on a new machine.** One installer for system setup, one for the signage user. (one needs sudo, signage has ownership)
- **Per-machine config.** Screen count and video folder live in one file that stays out of Git. 
- **Safe to rerun.** Every script can be run again to repair or update a machine.

## Overview

```
Power on (BIOS: AC Recovery → Power On)
  └─ Ubuntu boots
       └─ GDM auto-logs in the signage user
            └─ systemd user session starts
                 ├─ screen1.service ── mpv → monitor 0
                 ├─ screen2.service ── mpv → monitor 1
                 ├─ screenN.service ── mpv → monitor N-1
                 └─ displaywatch.service
                      └─ udev display change → restart screen services
```

- **mpv** plays each video full-screen on a chosen monitor (`--screen`, `--fs-screen`), looping forever with all on-screen controls hidden. `--no-config --load-scripts=no` stops any local mpv configuration or autoload scripts from turning a single file into a playlist.
- **systemd user services** (one per screen) start each player after the desktop loads and restart it if it stops (`Restart=always`).
- **GDM auto-login** starts the desktop session at boot, which in turn starts the user services.
- **The display watcher** listens to udev DRM events. When a display is switched off, GNOME treats it as unplugged and moves that player onto another monitor. When the display returns, the watcher waits for things to settle, then restarts the screens so each video lands back on its own monitor.

## Repository layout

| File | Purpose | Run as |
| --- | --- | --- |
| `signage.conf.example` | Template for per-machine settings (user, screen count, video folder) | Copy to `signage.conf` and edit |
| `install-system.sh` | Stage 1: installs packages, creates the signage user, turns on auto-login, creates the video folder, copies the scripts to the signage user | `sudo` |
| `install-user.sh` | Stage 2: desktop settings and the display watcher | signage user |
| `setscreen.sh` | Points one screen at a video. Creates or updates that screen's service and restarts it | signage user |
| `screensettings.sh` | Turns off screen blanking, locking, sleep and notifications | signage user |
| `displaywatch.sh` | Restarts the screens after a display reconnects | the displaywatch service |
| `systemd/displaywatch.service` | Template for the watcher service, installed by stage 2 | — |
| `lib.sh` | Shared config loading and helpers | — (sourced, not run) |

## Requirements

- Ubuntu with the GNOME desktop (tested on the Wayland session; mpv runs through Xwayland)
- A PC with one video output per display
- An admin account with `sudo` (shown below as `<sudoaccount>`)
- Videos in a format mpv can play (H.264 MP4 at each display's native resolution is ideal)

## Setup

### 1. Hardware (by hand)

- In the BIOS, set **AC Recovery** (or "Power on after AC loss") to **Power On**
- Turn on auto power-on in each display's own menu, if it has one
- Connect the displays and set them to **Join Displays** (extended) in **Settings → Displays**

### 2. Get the scripts and configure the machine

```bash
git clone <repo-url> ~/signage
cd ~/signage
cp signage.conf.example signage.conf
nano signage.conf    # set SCREEN_COUNT and VIDEO_DIR
```

### 3. Stage 1: system setup

As `<sudoaccount>`:

```bash
sudo ./install-system.sh
sudo reboot
```

### 4. Stage 2: signage user setup

After the signage user auto-logs in:

```bash
sudo -iu signage /home/signage/signage/install-user.sh
```

### 5. Add videos and assign them to screens

```bash
# copy videos into the folder set as VIDEO_DIR (in your signage.conf), then:
sudo chown -R signage:signage /path/to/media

sudo -iu signage
cd ~/signage
./setscreen.sh 1 /path/to/media/first.mp4
./setscreen.sh 2 /path/to/media/second.mp4
```

## Usage

**Change a screen's video.** Only that screen restarts:

```bash
./setscreen.sh <screen number> /path/to/media/<video>.mp4
```

**Change the number of screens.** Edit `SCREEN_COUNT` in `signage.conf`, then run `setscreen.sh` for each new screen. To remove a screen, stop its service, for example `systemctl --user disable --now screen4`.

**Update the scripts on a machine.** Pull the latest version, then rerun stage 1 to copy it to the signage user:

```bash
git pull
sudo ./install-system.sh
```

## Testing

| Test | How | Expected result |
| --- | --- | --- |
| Reboot | `sudo reboot`, hands off | Every screen comes back with its video |
| Crash | `pkill mpv` | Screens return within about 5 seconds |
| Display off and on | Power-cycle one display | About 10 seconds later, every video is on its correct monitor |
| Power cut | Switch off at the wall, wait 30 seconds, restore | PC boots, auto-logs in, every screen plays |

## Useful commands

Run as the signage user (`sudo -iu signage` from `<sudoaccount>`):

| Task | Command |
| --- | --- |
| Status of a screen | `systemctl --user status screen1` |
| Service file in use | `systemctl --user cat screen1` |
| Restart a screen | `systemctl --user restart screen1` |
| Watcher status | `systemctl --user status displaywatch` |
| Logs since boot | `journalctl --user -b -u 'screen*' -u displaywatch` |

From `<sudoaccount>` without switching users:

```bash
sudo systemctl --user --machine=signage@.host status screen1
```

## Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| `Unit screen1.service could not be found` | The command checked system services. These are user services: add `--user` and run as the signage user. |
| A screen cycles through several videos | The file is a compilation, or mpv built a playlist. Check the playing file with `ps aux \| grep [m]pv` and use a single video. |
| mpv comes back after `pkill` | Expected (`Restart=always`). Stop it with `systemctl --user stop screenN`. |
| Videos on the wrong monitors | Reassign them with `setscreen.sh`, swapping the screen numbers. |
| A screen shows the wallpaper after displays were off | Check the watcher is running (`systemctl --user status displaywatch`). |
| PC stays off after a power cut | BIOS AC Recovery isn't set to Power On. |
| `systemctl --user` fails over SSH | The signage user isn't logged in to the desktop yet. Wait for auto-login. |
| Scripts fail with permission errors | Files were created as root. Run `sudo chown -R signage:signage /home/signage/signage`. |

---
This was tested over the course of a month. I encountered and mitigated the following issues:
---
### Once ads ran, came back the next day, they were not running.

1. First they were blank -> Screens needed to be set to default to DisplayPort, having previously be used with HDMI

2. Then I came in to the wallpaper -> When the displays automatically powered off at night the first one to go down moved the video to the next screen, which also shut down. When they came back up the images were overlapping on one screen.


### sudo systemctl --user failed

     DBUS_SESSION_BUS_ADDRESS -> Was using the sudo users account for the session. Killing that session or using 

``` bash
     sudo systemctl --user --machine=signage@host <command> <service>
```

## Design notes

- **Why systemd user services, not system services?** The players must run inside the signage user's graphical session to reach the display. User services start with that session and stop with it.
- **Why a separate signage user?** It has no sudo rights, so a problem with the signage account can't affect the rest of the system.
- **Why two install stages?** Package installs and auto-login need root, while desktop settings and user services only work inside the signage user's logged-in session.
- **Why restart on display events instead of preventing them?** Unless you are the diety of all electricity you cannot prevent every power cut known to man.

---
## License

MIT. See [LICENSE](LICENSE).
