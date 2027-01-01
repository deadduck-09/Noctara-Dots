<div align="center">

# 🌙 Noctara-dots

<i>Because your desktop deserves better life choices.</i>

<img src="assets/Logo.png" width="35%" alt="Noctara-dots">

![Arch Linux](https://img.shields.io/badge/Arch-Linux-1793D1?logo=arch-linux&logoColor=white)
![Wayland](https://img.shields.io/badge/Wayland-Niri%20%7C%20Hyprland-00BFFF)
![Noctalia](https://img.shields.io/badge/Noctalia-v5-purple)
![License](https://img.shields.io/badge/License-GPL--3.0--or--later-blue)
![Stars](https://img.shields.io/github/stars/deadduck-09/noctara-dots?style=social)

</div>

---

## ✨ Overview

**Noctara-dots** is a modular, ready-to-use desktop rice for **Arch Linux**, built around **Noctalia v5** for **Niri**, **Hyprland**, **MangoWM**, and **Umbriel** on Wayland.

Instead of spending days wiring up configs, matching themes, and setting keybindings from scratch, you get a clean setup out of the box that is still easy to tweak later.

---

## ❓ Why Noctara-dots?

**Noctalia v5** gives you a super capable shell, but pulling together a full desktop still means configuring your compositor, terminal, editor, media tools, and shortcuts so everything actually matches.

Noctara-dots ties it together in one modular setup:

- 🧩 **Modular Architecture:** Swap or tweak apps without blowing up the rest of your config.
- 🎨 **Unified Design:** Matching colors, fonts, and vibes across your shell, terminal, and editor.
- ⚡ **Zero-Hassle Setup:** One script installs packages, handles backups, and drops your configs in place.

I started this because when I first got into ricing, I spent way too long just trying to get a usable setup going. If you value your time, this one's for you ✌️

---

## 🖼 Showcase

<p align="center">
  <img src="assets/rice-showcase.gif" width="100%" alt="Noctara-dots Desktop Showcase">
</p>

<details>
<summary><strong>📸 View Full Showcase</strong></summary>

<br>

<table>
  <tr>
    <td align="center" width="50%">
      <strong>🌙 Desktop & Control Center</strong>
      <br><br>
      <img src="assets/desktop-cc.png" width="100%" alt="Desktop and Control Center">
    </td>
    <td align="center" width="50%">
      <strong>💻 Terminal Setup</strong>
      <br><br>
      <img src="assets/terminal-setup.png" width="100%" alt="Terminal Setup">
    </td>
  </tr>
  <tr>
    <td align="center">
      <strong>📝 Neovim Setup</strong>
      <br><br>
      <img src="assets/nvim-setup.png" width="100%" alt="Neovim Setup">
    </td>
    <td align="center">
      <strong>🪟 Niri Overview</strong>
      <br><br>
      <img src="assets/niri-overview.png" width="100%" alt="Niri Overview">
    </td>
  </tr>
  <tr>
    <td align="center">
      <strong>📊 Resource Monitor</strong>
      <br><br>
      <img src="assets/resources.png" width="100%" alt="Resource Monitor">
    </td>
    <td align="center">
      <strong>🎨 Gifi</strong>
      <br><br>
      <img src="assets/gifi.png" width="100%" alt="Gifi Picker">
    </td>
  </tr>
  <tr>
    <td align="center">
      <strong>📖 Manga & Novel Reader</strong>
      <br><br>
      <img src="assets/manga-novel-reader.png" width="100%" alt="Manga and Novel Reader">
    </td>
    <td align="center">
      <strong>🌄 Noctara Wallpapers</strong>
      <br><br>
      <img src="assets/noctara-walls.png" width="100%" alt="Noctara Wallpapers">
    </td>
  </tr>
  <tr>
    <td align="center" colspan="2">
      <strong>🖥 Desktop Overview</strong>
      <br><br>
      <img src="assets/desktop.png" width="100%" alt="Desktop Overview">
    </td>
  </tr>
</table>

</details>

---

## ✨ Features

- 🎨 **Dynamic Theming:** Colors adapt to your wallpaper so the whole desktop stays cohesive.
- 🐾 **Pokémon Terminal:** Terminal Pokémon GIFs matched to your current wallpaper for extra personality.
- 🪟 **Compositor Support:** Ready-to-go configs for **Niri**, **Hyprland**, **MangoWM**, and **Umbriel**.
- 💻 **Complete Workflow:** Terminal tools, media apps, and system monitors wired up together.
- 🚀 **Automated Installer:** Handles packages, dependencies, shell choices, and configs automatically.

---

## 🪟 Window Managers

Every compositor gets basic maintenance, compatibility fixes, and updates, though some get deeper customization depending on where I focus my energy:

- **Umbriel:** My playground for visual experiments—most of the eyecandy, shaders, animation presets, and experimental stuff lands here first.
- **Niri:** A complete, daily-driver productivity setup with features like Focus Mode built in.
- **Hyprland:** A clean starting point with color syncing, keybindings, and plenty of room to make it your own.
- **MangoWM:** A lighter starter setup focused on working basics and bug fixes without heavy extra layers.

I'm just a college student maintaining this in my free time, so I can't port every single feature to every WM right away—PRs and ideas are always welcome! Check out `CONTRIBUTING.md` if you want to jump in.

---

## 🛠 Software Used

| Component          | Software                |
| :----------------- | :---------------------- |
| **Desktop Shell**  | Noctalia v5             |
| **Window Manager** | Pick whichever you like |
| **Terminal**       | Kitty                   |
| **Shell**          | Fish / Zsh              |

---

## 🚀 Quick Start

### Requirements

- An **Arch Linux** installation (or Arch-based distro)
- Active internet connection
- Any listed Wm installed

---

### Installation

## Automatic Installation (Recommended)

Clone the repository:

```bash
git clone https://github.com/deadduck-09/Noctara-Dots.git
cd Noctara-Dots
```

Run the installer:

```bash
./install.sh
```

When the installation is complete:

1. Log out:

```text
Ctrl+Alt+Del
```

2. Log back in.
3. Enjoy your new desktop.
4. Take a look through the configs and make it yours.

---

# ⌨️ Keybindings

<details>

<summary><strong>View Default Keybindings</strong></summary>

### 🌙 Noctalia

| Shortcut    | Action               |
| ----------- | -------------------- |
| Super + L   | Lock Screen          |
| Super + ,   | Wallpaper Picker     |
| Super + .   | Emoji Picker         |
| Super + V   | Clipboard History    |
| Super + D   | Control Center       |
| Alt + Space | Application Launcher |

---

### 🚀 Applications

| Shortcut  | Action       |
| --------- | ------------ |
| Super + T | Kitty        |
| Super + B | Browser      |
| Super + E | File Manager |
| Super + M | Music        |
| Super + O | Notes        |
| Super + C | Code Editor  |

</details>

---

# 📌 Default Applications

<details>

<summary><strong>View Default Applications</strong></summary>

| Category        | Application |
| --------------- | ----------- |
| 🌐 Browser      | Helium      |
| 💻 Terminal     | Kitty       |
| 📝 Code Editor  | VSCodium    |
| 📖 Notes        | Obsidian    |
| 📂 File Manager | Luciole     |
| 🎵 Music        | Sonora      |

All shortcuts are configured around these applications by default, but changing them only requires editing a few lines thanks to the modular configuration.

</details>

---

# 🌄 Wallpapers

For my complete wallpaper collection, visit:

➡️ **[FireWalls](https://github.com/deadduck-09/FireWalls)**

---

# ❤️ Credits

A huge thank you to the developers behind these amazing open-source projects.

- **[Niri](https://github.com/YaLTeR/niri)**
- **[Noctalia](https://github.com/NoctaliaDev/noctalia-shell)**
- **[Kitty](https://sw.kovidgoyal.net/kitty/)**
- **[Neovim](https://github.com/neovim/neovim)**
- **[MPD](https://github.com/MusicPlayerDaemon/MPD)**
- **[rmpc](https://github.com/mierak/rmpc)**
- **[Fastfetch](https://github.com/fastfetch-cli/fastfetch)**
- **[Yazi](https://github.com/sxyazi/yazi)**
- **[MPV](https://github.com/mpv-player/mpv)**

Inspirations and shoutouts ✌️:

- **[dusky](https://github.com/dusklinux/dusky)** = For shaders & layout ideas
- **[shell](https://github.com/dhrruvsharma/shell)** = For the Inspiration of manga and novel plugin
- **[pockets-dots](https://github.com/diegoMalagrida/pocket-dots)** = For the Inspiration of terminal theme pokemons

> [!Note]
> I use AI to cut down on repetitive boilerplate, while writing core configs and new features myself—and I review every change carefully before it goes in.

Noctara-dots wouldn't exist without these amazing projects

---

# ⭐ Support

If you enjoy Noctara-dots:

- ⭐ Star the repository
- 🍴 Fork it
- 💜 Share it with others

Every contribution, issue report, suggestion, or star helps make the project even better.

---

> _"My desktop may look minimal, but the hours spent configuring it definitely weren't."_ 🌙
