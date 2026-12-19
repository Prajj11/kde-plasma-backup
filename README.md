# Miku · KDE Plasma Rice

A wallpaper-responsive Fedora KDE Plasma desktop, built around a compact left rail, a floating glass dashboard and a centered bottom dock. The theme takes inspiration from Caelestia-style desktop layouts and adapts their visual ideas to Plasma and KWin on Wayland.

## Desktop features

| Component | Details |
| --- | --- |
| Desktop | Rounded screen frame, animated left rail popouts and a centered blurred dock |
| Launcher | Custom Miku icon, application search and integrated wallpaper carousel |
| Dashboard | Clock, calendar, Goa weather, system information, media controls and performance statistics |
| Performance | CPU, GPU, memory, storage and network usage |
| Glass controls | Adjustable blur and tint, a global blur toggle and an optional performance overlay |
| Dynamic colors | Wallpaper-derived Plasma and Konsole palettes |
| Wallpapers | Animated Wallpaper Engine scenes, optimized local videos and still-image collections |
| Terminal | Custom Konsole profile with dotted Rayquaza artwork and Fastfetch system information |
| Lock screen | Pixel-style clock, password entry and power controls, with Qylock-inspired backdrops |
| Music | Strawberry Music Player integration through the dashboard |

## Keyboard shortcuts

The backed-up Plasma shortcut configuration contains these bindings.

| Shortcut | Action |
| --- | --- |
| Super + S | Dashboard |
| Super + Shift + S | Quick settings |
| Super + Space | Clock and media widget |
| Super + R | Random wallpaper |
| Super + Shift + ↑ | Previous wallpaper |
| Super + Shift + ↓ | Next wallpaper |
| Super + Shift + B | Wallpaper library |
| Super + Alt + W | Wallpaper carousel |

Type `>wallpaper` in the custom launcher to browse wallpaper previews. Scroll to preview a wallpaper, press Enter to keep your selection, or press Esc to return to the previous selection.

## Repository layout

```text
home/
├── .config/                    Plasma, KWin, Fastfetch and user services
├── .local/share/               Installed widgets, themes and wallpaper videos
└── .var/app/                  Steam Workshop assets used by the playlist
rice/
├── clock-media/                Dashboard and launcher components
├── rail-*/                     Left rail, power controls and frame integration
├── desktop-spectrum/           Desktop overlay
├── performance-overlay/        Performance HUD
├── wallpaper-picker/           Wallpaper carousel and preview components
├── wallpaper-palette/          Automatic color adaptation
├── lockscreen-layout/          Lock screen customization
├── boot-greeter-layout/        Login manager patch
├── qylock-backdrops/            Lock screen background collection
├── Wallpapers-main/            Local wallpaper collections
└── antkik walls/               Additional still wallpapers
```

## Wallpaper library

The backup includes the current Wallpaper Engine playlist, its referenced Steam Workshop project folders, optimized local video files and the local still-image collections.

| Media | Location |
| --- | --- |
| Playlist | `home/.config/wekde/playlists.json` |
| Optimized animated videos | `home/.local/share/wekde/smooth-videos/` |
| Steam Workshop assets | `home/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/workshop/content/431960/` |
| Still wallpaper collections | `rice/Wallpapers-main/` and `rice/antkik walls/` |
| Lock screen backgrounds | `rice/qylock-backdrops/contents/ui/assets/` |

The wallpaper picker is configured around an animated playlist. The still collections are also stored here for manual use.

## Restoring the setup

This repository is a configuration snapshot for Fedora KDE Plasma 6 on Wayland. It contains source and installed configuration files, and requires the corresponding applications and Plasma components to be installed separately.

### 1. Clone the backup

```bash
git clone https://github.com/Prajj11/kde-plasma-backup.git
cd kde-plasma-backup
```

The wallpaper media makes this a large repository. Allow sufficient disk space for the checkout.

### 2. Prepare the desktop

Install KDE Plasma, Konsole, Fastfetch, Python 3, the compatible Wallpaper Engine KDE plugin and Steam if you want Workshop wallpapers. Strawberry is optional for the dashboard music integration.

### 3. Review and restore files

The paths under `home/` mirror the original home directory. The files under `rice/` contain source assets and customization projects. Some settings refer to absolute paths on the original machine, so adjust those paths for your username and wallpaper locations.

Back up your existing configuration and review the changes before applying them. For example, preview the restore with:

```bash
rsync -avn home/ "$HOME/"
```

After reviewing the differences, restore the desired files using `rsync -av` or copy the relevant directories individually. Sign out and back in to load the restored desktop configuration.

### 4. Wallpaper integration and user services

Restore the Wallpaper Engine assets and playlist at their original paths, or update the plugin's library location to match your installation. The custom user services in `home/.config/systemd/user/` handle frame synchronization, wallpaper palette updates and dashboard integration.

After reviewing and restoring those service definitions, run:

```bash
systemctl --user daemon-reload
```

### 5. Lock screen and boot greeter

The lock screen and login screen are customized separately. Their source and patches are in `rice/lockscreen-layout/` and `rice/boot-greeter-layout/`. Check the installed Plasma version before applying either customization.

The `rice/restore-plasma.sh` script was created to roll back the original machine's previous desktop layout using its local backup directory.

## Credits

- [KDE Plasma](https://kde.org/plasma-desktop/) and KWin
- [Wallpaper Engine KDE Plugin](https://github.com/CaptSilver/wallpaper-engine-kde-plugin)
- [Qylock](https://github.com/Darkkal44/qylock)
- Wallpaper and character artwork belong to their respective creators. Third-party assets and components retain their original licenses and usage terms.

---

Personal Fedora KDE configuration maintained by [Prajj11](https://github.com/Prajj11).
