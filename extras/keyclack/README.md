# 🎹 Keyclack

**Tiny keyboard sounds. Practically no overhead.**

Keyclack is a lightweight, single-threaded keyboard sound daemon for Linux. It reads keyboard events through evdev and generates procedural mechanical keyboard sounds through PipeWire.

Built in C, powered by a port of [Dusky Click](https://github.com/dusklinux/dusky)'s procedural synthesis engine.

No audio sample packs. No keylogging. No unnecessary background machinery.

## ✨ Features

- ⚡ **Lightweight:** Single-threaded daemon with approximately 1.7–2.4 MB cgroup memory usage in testing.
- 🎹 **Procedural Audio:** Generates mechanical keyboard sounds without external audio assets.
- 🎨 **Six Presets:** Different sound profiles, from deep thocks to sharp mechanical clicks.
- 🔄 **Live Switching:** Change presets without restarting the daemon.
- 🔌 **Automatic Reconnection:** Recovers from PipeWire-Pulse restarts.
- 🛡️ **Privacy Focused:** Reads key codes and press/release states transiently. Never logs, stores, or transmits typed keys.
- 🧩 **Noctara Integration:** Designed to work as an optional standalone utility.

## 🎛️ Sound Presets

| Preset           | Character                         |
| ---------------- | --------------------------------- |
| `thocky_linear`  | Deep mechanical thock             |
| `creamy_tactile` | Marbly, resonant tactile sound    |
| `crisp_clicky`   | Sharp mechanical snap             |
| `typewriter`     | Vintage typewriter-inspired sound |
| `minimal_tick`   | Short, precise feedback           |
| `silent_tactile` | Soft, dampened tactile sound      |

## 📦 Requirements

- Linux with evdev input devices
- PipeWire with `pipewire-pulse`
- `libpulse` development headers
- Make and a C11 compiler

## 🚀 Installation

Clone or navigate to the Keyclack directory:

```bash
cd extras/keyclack
```

Build and install:

```bash
make
sudo make install
```

Enable the user service:

```bash
systemctl --user daemon-reload
systemctl --user enable --now keyclack.service
```

## 🎚️ Usage

Switch presets instantly:

```bash
keyclack-menu thocky_linear
keyclack-menu creamy_tactile
keyclack-menu crisp_clicky
```

Stop sound playback without stopping the daemon:

```bash
keyclack-menu stop
```

Open the interactive preset selector:

```bash
keyclack-menu
```

The menu automatically looks for an available launcher such as fuzzel, rofi, wofi, bemenu, or dmenu.

## ⚙️ Technical Notes

- **Architecture:** Single-threaded C daemon with a 32-voice procedural synthesis engine, evdev input handling, hotplug detection, and automatic PipeWire reconnection.
- **Audio:** Stereo 48 kHz output with a 25% full-scale ceiling to prevent clipping.
- **Memory:** Approximately 1.7–2.4 MB cgroup usage in testing, with a 3.86 MB peak.
- **CPU:** Approximately 2% of one core while idle and 5.49% during a synthetic typing burst.
- **Verification:** Preset switching, audio limits, reconnects, hotplug, and sanitizer tests verified. The C synthesis port also matched the original Dusky Click engine across all six presets, with only two 1-LSB rounding differences.

### Noctalia Limitation

Keyclack currently appears in Noctalia's audio visualizer because Noctalia captures the default sink's mixed output. Setting `media.role = event` does not exclude it.
