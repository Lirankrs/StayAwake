# StayAwake

A lightweight, native macOS menu bar app that keeps your Mac awake without simulating keyboard or mouse activity.

StayAwake uses Apple's IOKit power-management assertions, works entirely offline, and has no analytics or tracking.

## Download

Download the latest Apple Silicon build from [GitHub Releases](../../releases/latest).

### Installation

1. Download `StayAwake-1.1-macOS-arm64.zip`.
2. Unzip it and move `StayAwake.app` to your **Applications** folder.
3. Open StayAwake. Its icon will appear in the macOS menu bar.

The current public build is not notarized by Apple. On first launch, macOS may block it. If that happens, right-click `StayAwake.app`, choose **Open**, and confirm **Open** once. You can also approve it from **System Settings → Privacy & Security**.

## Features

- One-click control from the macOS menu bar
- Global **Option-Command-A** keyboard shortcut
- **Display & Mac** mode to keep both the screen and Mac awake
- **Mac Only** mode to let the display sleep while long-running work continues
- Timers for 30 minutes, 1 hour, 2 hours, until the end of the day, or no limit
- Remaining time displayed in the menu
- Optional Launch at Login
- English and Hebrew localization
- Native Light Mode, Dark Mode, and VoiceOver support
- No Dock icon, network access, analytics, tracking, or privacy-sensitive permissions

StayAwake always starts **off**, including when opened as a login item.

## Requirements

- Prebuilt release: Apple Silicon Mac
- macOS 13.0 or later
- Xcode 14 or later when building from source

## Build from source

Open `StayAwake.xcodeproj` in Xcode, select the **StayAwake** scheme, and run it.

You can also build from Terminal without an Apple Developer account:

```sh
./scripts/build.sh
open build/StayAwake.app
```

Run the test suite with:

```sh
./scripts/test.sh
```

Create a locally signed release package with:

```sh
./scripts/package-release.sh
```

For public distribution without Gatekeeper warnings, configure a Developer ID Application certificate and Apple notarization credentials as described in the release script.

## How it works

`SleepAssertionManager` creates one macOS power-management assertion using `IOPMAssertionCreateWithName`. It releases that assertion immediately when StayAwake is disabled or exits.

Durations use a single non-repeating timer with an energy-friendly tolerance. The global shortcut uses macOS's native `RegisterEventHotKey`, so StayAwake does not need Accessibility or Input Monitoring permission.

## Privacy

StayAwake works entirely offline. It contains no network code, telemetry, analytics, advertising, or tracking. It does not request access to Accessibility, Input Monitoring, Screen Recording, the camera, or the microphone.

## License

StayAwake is available under the [MIT License](LICENSE).

