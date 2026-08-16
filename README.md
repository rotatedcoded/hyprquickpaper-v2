# Hyprquickpaper V2 🎨🖼️

**Hyprquickpaper V2** is a state-of-the-art, high-performance **Slanted Parallel Cards Carousel Wallpaper Selector** built with [Quickshell](https://outfoxxed.me/quickshell/) and QtQuick QML for **Wayland / Hyprland**.

It features real-time dynamic preview, 1-sided soft spring bounce physics, fluid slider scaling-up transitions, equalized card heights, and window-level keyboard shortcuts.

---

## ✨ Features

- **🌀 1-Sided Soft Spring Bounce Physics**: Dynamic 3-stage spring oscillation (`135px` compression -> `-30px` rebound -> `0` settling) on the single active target center preview card.
- **🎚️ Fluid Slider Scaling-Up Transition**: Smooth sine-based interpolation (`Math.sin`) as side cards (`85px`) slide horizontally and elongate into the central preview card (`540px`).
- **📏 100% Invariant 12.5px Gap**: Mathematical constant gap between cards across all animation frames.
- **📐 Uniform Equal Card Height**: All cards (center preview and side cards) share a sleek `295px` height for clean horizontal alignment.
- **⌨️ Guaranteed Window-Level Navigation**: Custom `Shortcut` items for Wayland LayerShell layer overlays (`Arrow Keys`, `H`/`L`, `A`/`D`, `Enter`, `Space`, `Esc`, `Q`, `R`).
- **🖼️ Real-time Wallpaper Swapping**: Live wallpaper pre-viewing before confirmation, with instant revert on cancel.

---

## 🛠️ Installation

### 1. Clone the Repository
```bash
git clone https://github.com/YourUsername/hyprquickpaper-v2.git
cd hyprquickpaper-v2
```

### 2. Run the Installer
```bash
chmod +x install.sh
./install.sh
```

---

## ⌨️ Hyprland Keybinding Setup

Add the following keybinding to your `~/.config/hypr/hyprland.conf`:

```ini
# Toggle Hyprquickpaper V2 Wallpaper Selector
bindr = SUPER SHIFT, W, exec, ~/.local/bin/toggle-wallpaper-selector-v2
```

---

## 🎮 Keyboard Controls

| Key | Action |
| --- | --- |
| ➡️ `Right` / `L` / `D` | Scroll to next wallpaper (Triggers 1-sided left bounce) |
| ⬅️ `Left` / `H` / `A` | Scroll to previous wallpaper (Triggers 1-sided right bounce) |
| ↵ `Enter` / `Space` | Apply selected wallpaper and exit |
| ⎋ `Escape` / `Q` | Cancel and revert to original wallpaper |
| 🎲 `R` | Select random wallpaper |

---

## 🎛️ Tunable Config Parameters

Exposed in `shell.qml`:

```qml
// Scroll transition duration (ms)
property int scrollTransitionDuration: 200

// 1-Sided Soft Spring Bounce Parameters
property bool enableBounceEffect: true
property real baseBounceCompress: 135.0    // Horizontal compression distance (px)
property real minBounceCompress: 65.0      // Min compression on slow scroll
property real maxBounceCompress: 200.0     // Max compression on fast scroll
property real bounceOvershootFactor: 1.8   // Spring overshoot factor
```

---

## 📜 License

[MIT License](LICENSE)
