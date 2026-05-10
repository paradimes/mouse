#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
app_dir="$HOME/Applications"
app_path="$app_dir/mouse-remap.app"
contents_dir="$app_path/Contents"
macos_dir="$contents_dir/MacOS"
resources_dir="$contents_dir/Resources"
binary_path="$macos_dir/mouse-remap"
config_dir="$HOME/.config/mouse-remap"
agent_dir="$HOME/Library/LaunchAgents"
label="com.anas.mouse-remap"
plist_path="$agent_dir/$label.plist"

cd "$repo_dir"
swift build -c release

mkdir -p "$macos_dir" "$resources_dir" "$config_dir" "$agent_dir" "$app_dir"
install -m 755 ".build/release/mouse-remap" "$binary_path"
install -m 644 "linearmouse.json" "$config_dir/linearmouse.json"

cat > "$contents_dir/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>mouse-remap</string>
  <key>CFBundleIdentifier</key>
  <string>$label</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>mouse-remap</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSBackgroundOnly</key>
  <true/>
  <key>NSHumanReadableCopyright</key>
  <string>Copyright (c) 2026 Anas</string>
</dict>
</plist>
EOF

codesign --force --sign - "$app_path"

"$binary_path" --config "$config_dir/linearmouse.json" --check-config

cat > "$plist_path" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$label</string>

  <key>ProgramArguments</key>
  <array>
    <string>$binary_path</string>
    <string>--config</string>
    <string>$config_dir/linearmouse.json</string>
  </array>

  <key>RunAtLoad</key>
  <true/>

  <key>KeepAlive</key>
  <true/>

  <key>StandardOutPath</key>
  <string>/tmp/mouse-remap.out.log</string>

  <key>StandardErrorPath</key>
  <string>/tmp/mouse-remap.err.log</string>
</dict>
</plist>
EOF

launchctl bootout "gui/$(id -u)" "$plist_path" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$(id -u)" "$plist_path"
launchctl kickstart -k "gui/$(id -u)/$label"

cat <<EOF
Installed mouse-remap.

If Mission Control does not trigger yet:
  1. Open System Settings > Privacy & Security > Accessibility.
  2. Add and enable: $app_path
  3. Run: launchctl kickstart -k gui/$(id -u)/$label

Logs:
  /tmp/mouse-remap.out.log
  /tmp/mouse-remap.err.log
EOF
