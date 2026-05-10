# mouse-remap

Tiny personal macOS mouse-button remapper.

This exists to replace one narrow LinearMouse use case:

- mouse button `2` triggers Mission Control
- configuration is read from `linearmouse.json`
- the tool runs in the background through a user LaunchAgent

## Why This Is Small

The process installs a Core Graphics event tap and only wakes for mouse-button events. For this config, runtime overhead should be negligible: there is no UI, polling loop, network access, analytics, or device daemon.

Bluetooth is not important here. Once macOS exposes the mouse as a normal HID mouse, the event tap sees the button event the same way it would for a USB receiver. The relevant detail is the button number emitted by the device.

## Install On A Mac

Prerequisite: Xcode Command Line Tools, because the installer builds the Swift binary locally.

```sh
xcode-select --install
```

Clone this repo, then run:

```sh
chmod +x scripts/install.sh scripts/uninstall.sh
./scripts/install.sh
```

The installer:

1. builds a release binary
2. installs it to `~/Applications/mouse-remap.app`
3. installs `linearmouse.json` to `~/.config/mouse-remap/linearmouse.json`
4. creates `~/Library/LaunchAgents/com.anas.mouse-remap.plist`
5. starts the LaunchAgent

## macOS Permission

macOS must allow the binary to intercept input.

Open:

```text
System Settings > Privacy & Security > Accessibility
```

Add and enable:

```text
~/Applications/mouse-remap.app
```

Then restart the agent:

```sh
launchctl kickstart -k gui/$(id -u)/com.anas.mouse-remap
```

## Run Manually

```sh
swift run mouse-remap --config ./linearmouse.json
```

To validate config without starting the event tap:

```sh
swift run mouse-remap --config ./linearmouse.json --check-config
```

## Logs

```sh
tail -f /tmp/mouse-remap.out.log
tail -f /tmp/mouse-remap.err.log
```

## Uninstall

```sh
./scripts/uninstall.sh
```

The uninstall script stops the LaunchAgent and prints the installed file paths.

## Current Limitations

This intentionally supports only the action currently in your config:

- `missionControl`

The device filters in `linearmouse.json` are parsed but not enforced. That is fine for the current config because both mouse schemes map the same `button: 2` to the same action. If you later need different mappings for different mice, the next step is to add IOHID device matching.
