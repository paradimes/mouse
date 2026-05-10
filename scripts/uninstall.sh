#!/bin/sh
set -eu

label="com.anas.mouse-remap"
plist_path="$HOME/Library/LaunchAgents/$label.plist"

launchctl bootout "gui/$(id -u)" "$plist_path" >/dev/null 2>&1 || true

echo "Stopped $label."
echo "To remove files, delete:"
echo "  $HOME/Applications/mouse-remap.app"
echo "  $HOME/.config/mouse-remap"
echo "  $plist_path"
