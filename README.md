# dmenu-Resolution-Selector

A lightweight, portable Wayland display resolution and refresh rate switcher built for dmenu-compatible launchers.

Designed for minimal Wayland compositors (such as Umbriel, Niri, Hyprland, MangoWM, and Sway) that lack integrated GUI control centers, `dmenu-Resolution-Selector` provides a keyboard-driven interface to switch display modes.

![Resolution Selection Menu](assets/menu-resolutions.png)

## Highlights

- **Zero Hardcoded Monitors:** Hardware-agnostic. Runs identically across multi-monitor workstations, laptops, and external docks without machine-specific configuration.
- **Hardware Abstraction Layer:** Display drivers reject rounded refresh integers, while users prefer clean labels. The script translates human-readable selections (e.g. `2560x1440 @ 144 Hz`) into precise floating-point EDID hardware timings (e.g. `2560x1440@143.998001Hz`) dynamically in AWK.
- **XDG State Persistence:** User favorites persist per monitor model in `$XDG_STATE_HOME/vicinae-res-selector/favourites`.
- **Interactive In-UI State Toggling:** Pin and unpin multiple resolutions directly inside the launcher without exiting the menu or manually editing text files.
- **Defensive Shell Architecture:** Adheres to `set -euo pipefail`, eliminates subshell variable leakage using process substitution, and validates dependencies prior to execution.
- **Launcher Agnostic:** Defaults to `vicinae dmenu`, but works with any dmenu-compatible Wayland launcher (Rofi-Wayland, Fuzzel, Wofi, Bemenu) via environment override.

## Interactive Mode Management

![Manage Favourites Sub-Menu](assets/menu-manage.png)

Instead of requiring external configuration files, pinned presets can be toggled directly from the interface:

1. Select **⚙ Manage Favourites** from the resolution menu (or type `man` to jump to it).
2. Click any resolution to toggle between `[★ Pinned]` and `[  Unpinned]`. The menu stays open for rapid multi-selection.
3. Select **✔ Done (Return to Menu)** or press `Esc` to return immediately to the refreshed main selector.

## Prerequisites

Ensure the following utilities are installed and available in your `PATH`:

- `bash` (v4.0+)
- `wlr-randr` (Wayland output configuration tool)
- `gawk` or `nawk`
- A dmenu-compatible launcher: [Vicinae](https://github.com/vicinae/vicinae) (default), `rofi-wayland`, `fuzzel`, `wofi`, or `bemenu`
- `libnotify` (optional, for desktop notifications on toggle)

## Installation

Clone the repository, make the script executable, and symlink it into your `PATH`:

```bash
git clone [https://github.com/Mercurius-ter-Maximus/dmenu-Resolution-Selector.git](https://github.com/Mercurius-ter-Maximus/dmenu-Resolution-Selector.git) ~/Documents/dmenu-Resolution-Selector
chmod +x ~/Documents/dmenu-Resolution-Selector/res-selector.sh
ln -s ~/Documents/dmenu-Resolution-Selector/res-selector.sh ~/.local/bin/res-selector
```

Ensure `~/.local/bin` is included in your system's `PATH`.

## Using a Different dmenu Launcher

By default, the script uses `vicinae dmenu`. To use a different launcher, open `res-selector.sh` and change the `MENU_CMD` variable to your preferred launcher's dmenu command:

```bash
# Default (Vicinae)
MENU_CMD="${MENU_CMD:-vicinae dmenu}"

# Rofi (Wayland)
MENU_CMD="${MENU_CMD:-rofi -dmenu}"

# Fuzzel
MENU_CMD="${MENU_CMD:-fuzzel --dmenu}"

# Wofi
MENU_CMD="${MENU_CMD:-wofi --dmenu}"

# Bemenu
MENU_CMD="${MENU_CMD:-bemenu}"

# Walker
MENU_CMD="${MENU_CMD:-walker --dmenu}"
```
