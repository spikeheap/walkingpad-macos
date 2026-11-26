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
- **Maintenance reminders** — tracks run-time and days since the last belt service
  and reminds you to lubricate (defaults to KingSmith's ~30 h / ~90 days, adjustable
  in Settings, with a "Mark as serviced" reset).
- **Notifications** for session-saved, goal-reached and service-due.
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
team (set `DEVELOPMENT_TEAM` in `project.yml`, or Xcode → target → Signing &
Capabilities). Building for compile-checks needs no signing (`CODE_SIGNING_ALLOWED=NO`).

## Install as an app

To run it standalone (not from Xcode), build a signed Release build into
`~/Applications` (works from a standard, non-admin account):

```sh
scripts/install.sh
```

This generates the project, builds Release, replaces any running copy, installs to
`~/Applications/WalkingPad Tracker.app`, and launches it. Re-run it to update. To
install for all users instead, run it from an admin account with
`INSTALL_DIR=/Applications scripts/install.sh`.

- **No Gatekeeper warning** — a locally-built app isn't quarantined, so it just opens.
- It's **menu-bar only** (no Dock icon); grant **Bluetooth** access on first launch,
  then enable **Launch at login** in Settings → System.
- Signed with your free **Personal Team** dev certificate — fine for your own Mac, with
  no provisioning-profile expiry. If macOS ever refuses to launch it after a future
  certificate rotation, just re-run `scripts/install.sh` to re-sign. Sharing the app to
  *other* Macs without warnings would need the paid Apple Developer Program (notarised
  Developer ID) — not required for personal use.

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

The belt's status scaling constants in `StatusDecoder` (speed, distance, time, steps)
have been confirmed correct against the belt's own display on a WalkingPad Pro A1.

Backfill-on-connect decodes the belt's stored last-run record (`0xF8 0xA7` frame,
distinct from the live `0xF8 0xA2` status) so a walk done with the app closed is
recovered. The frame layout follows the documented WiLink protocol; worth a sanity
check on hardware against a known closed-app walk.

## Future development

- **iCloud sync** — SwiftData + CloudKit would give cross-device history and
  effortless backup for roughly a one-line `ModelConfiguration` change. It requires
  the **Apple Developer Program ($99/yr)** (CloudKit entitlements are unavailable to
  free personal teams); private data uses your own iCloud quota at no per-GB cost.
  Plan: add an iCloud on/off toggle in Settings once enrolled.
- **Derived `DayStat` aggregation** — only if data volume ever outgrows in-memory
  rollups (it won't at personal scale).

## Credits

Protocol reverse-engineering: [ph4r05/ph4-walkingpad](https://github.com/ph4r05/ph4-walkingpad).

## Licence

[MIT](LICENSE) © Ryan Brooks.
