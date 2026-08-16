#!/usr/bin/env bash

set -e

echo "========================================================="
echo "       Installing Hyprquickpaper V2 Wallpaper Selector   "
echo "========================================================="

CONFIG_DIR="$HOME/.config/quickshell/hyprquickpaper-v2"
BIN_DIR="$HOME/.local/bin"

mkdir -p "$CONFIG_DIR"
mkdir -p "$BIN_DIR"

echo "-> Copying QML configuration to $CONFIG_DIR..."
cp -f shell.qml "$CONFIG_DIR/shell.qml"

echo "-> Copying executable scripts to $BIN_DIR..."
cp -f scripts/toggle-wallpaper-selector-v2 "$BIN_DIR/toggle-wallpaper-selector-v2"
cp -f scripts/wallpaper-swap "$BIN_DIR/wallpaper-swap"

echo "-> Copying scanner scripts..."
mkdir -p "$HOME/.config/quickshell/hyprquickpaper"
cp -f scripts/scan-wallpapers.sh "$HOME/.config/quickshell/hyprquickpaper/scan-wallpapers.sh"
cp -f scripts/scan.py "$HOME/.config/quickshell/hyprquickpaper/scan.py"

chmod +x "$BIN_DIR/toggle-wallpaper-selector-v2"
chmod +x "$BIN_DIR/wallpaper-swap"
chmod +x "$HOME/.config/quickshell/hyprquickpaper/scan-wallpapers.sh"
chmod +x "$HOME/.config/quickshell/hyprquickpaper/scan.py"

echo "-> Restarting Quickshell instances..."
pkill -f "hyprquickpaper" 2>/dev/null || true
nohup quickshell -p "$CONFIG_DIR" >/dev/null 2>&1 & disown

echo "========================================================="
echo " SUCCESS! Hyprquickpaper V2 installation complete.       "
echo " Keybinding shortcut: SUPER + SHIFT + W                   "
echo "========================================================="
