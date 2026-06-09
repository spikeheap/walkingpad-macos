# WalkingPad Tracker

A native macOS menu-bar app to control a KingSmith **WalkingPad Pro A1** over
Bluetooth, automatically record walking sessions, and track steps by day, week and
month.

## What it does

- **Control** the belt — start, stop, set speed, set mode — without the official app.
- **Auto-records** every walk: a session opens when the belt starts moving and is
  saved 30 s after it stops. On connect it also backfills the belt's stored last-run
  totals, so walks done with the app closed aren't lost.
- **Trends** — daily / weekly / monthly step charts, a daily goal with a progress
  gauge, streaks and lifetime milestones.
- **Notifications** for session-saved and goal-reached.
- **Export** your history to CSV or JSON.

Lives in the menu bar (no dock icon) and launches at login so capture is hands-off.

## Architecture

- **`WalkingPadKit`** — a pure Swift package with all hardware- and UI-free logic:
  the BLE protocol codec, the session-recording state machine, the SwiftData model,
  and the day/week/month aggregation and goal/streak logic. Fully unit-tested
  (`swift test`) with no hardware.
- **`WalkingPadTracker`** — the macOS app target: CoreBluetooth controller, SwiftUI
  menu bar and window, Swift Charts trends. Generated from `project.yml` via
  [XcodeGen](https://github.com/yonaskolb/XcodeGen).

The belt speaks the legacy "WiLink" BLE GATT protocol (write `fe02`, notify `fe01`),
reverse-engineered by [ph4r05/ph4-walkingpad](https://github.com/ph4r05/ph4-walkingpad)
— reimplemented here in Swift.

> **One BLE client at a time:** close the official KingSmith app before using this
> one (and vice versa) — the belt only accepts a single connection.

## Requirements

- macOS 14+ (developed against macOS 26 / Swift 6.3)
- Xcode 16+ (for the bundled Swift 6 toolchain and `swift format`)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Build & run

```sh
# Generate the Xcode project (the .xcodeproj is gitignored)
xcodegen generate

# Open and run from Xcode (set your signing team first)
open WalkingPadTracker.xcodeproj

# …or build headlessly
xcodebuild -project WalkingPadTracker.xcodeproj -scheme WalkingPadTracker \
  -destination 'platform=macOS' build
```

To run the app and use **launch-at-login**, sign it with your own Apple development
team (Xcode → target → Signing & Capabilities). Building for compile-checks needs no
signing (`CODE_SIGNING_ALLOWED=NO`).

## Tests & linting

```sh
cd WalkingPadKit && swift test          # unit tests (no hardware needed)
swift format lint --strict --recursive WalkingPadKit/Sources WalkingPadKit/Tests WalkingPadTracker
swiftlint lint --strict --config .swiftlint.yml
```

CI (GitHub Actions, `macos-26`) runs the package tests, both linters, and a headless
app build on every push and pull request.

## Where your data lives

Sessions are stored locally in a SwiftData store on your Mac. Nothing leaves the
device. Use CSV/JSON export for backups or analysis elsewhere.

## Protocol note

The belt's status distance/step scaling constants in `StatusDecoder` are taken from
the documented WiLink protocol. Confirm them against the belt's own display on first
use; they are isolated to single constants so a correction is a one-line change.

**Backfill needs hardware bring-up.** `StatusDecoder` currently decodes only the live
status frame (`0xF8 0xA2 …`). The belt's *last-run record* response (sent for the
backfill-on-connect path) is a different frame type and is not decoded yet — until it
is, backfill is a no-op. Capture a real last-record frame from the belt and add its
decoder before relying on backfill.

## Future development

- **iCloud sync** — SwiftData + CloudKit would give cross-device history and
  effortless backup for roughly a one-line `ModelConfiguration` change. It requires
  the **Apple Developer Program ($99/yr)** (CloudKit entitlements are unavailable to
  free personal teams); private data uses your own iCloud quota at no per-GB cost.
  Plan: add an iCloud on/off toggle in Settings once enrolled.
- **Belt maintenance reminders** — notify when to oil/lubricate and service the belt,
  triggered by accumulated distance and/or run-time since last service, with a
  user-resettable last-serviced marker.
- **Calorie estimates** — the belt doesn't report calories; could be derived from
  body weight + distance.
- **Derived `DayStat` aggregation** — only if data volume ever outgrows in-memory
  rollups (it won't at personal scale).

## Credits

Protocol reverse-engineering: [ph4r05/ph4-walkingpad](https://github.com/ph4r05/ph4-walkingpad).
