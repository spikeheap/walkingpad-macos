# WalkingPad Tracker — design

A native macOS app to control a KingSmith WalkingPad Pro A1 over Bluetooth, record
walking sessions automatically, and track steps and trends by day, week and month.

## Goals

- Control the belt (start, stop, speed, mode) from the Mac without the official app.
- Record every walk automatically, with minimal interaction.
- Build a local history and show daily / weekly / monthly trends.
- Stay simple, native, and maintainable — a personal tool, not a product.

## Non-goals (out of scope)

- **Apple Health sync** — macOS has no HealthKit. Would need an iOS companion.
- **iOS / cross-platform** — macOS only.
- **Calorie estimates** — the belt does not expose calories. Could be derived later
  from body weight + distance, but not now.
- **Cloud / multi-device sync** — local-only first pass. iCloud is a documented
  future step (see below), not in the first release.

## Platform & stack

- **Native Swift + SwiftUI**, single self-contained `.app`.
- **Minimum macOS 14 (Sonoma)** for `MenuBarExtra`, Swift Charts, SwiftData and
  `SMAppService`. (Development machine runs macOS 26, so no constraint in practice.)
- **Menu-bar app only** — no dock icon (`LSUIElement`). Runs in the background and
  launches at login (`SMAppService`) so auto-capture works without thinking about it.
- **Persistence: SwiftData**, local store only in the first pass.

## Communication approach (BLE)

The A1 speaks the legacy "WiLink" BLE GATT protocol, reverse-engineered by
[ph4r05/ph4-walkingpad](https://github.com/ph4r05/ph4-walkingpad) (the canonical
reference). We reimplement the small protocol in Swift rather than depend on any
existing code — the reusable value is the protocol knowledge, not the code.

- **Write / control characteristic:** `0000fe02-0000-1000-8000-00805f9b34fb`
- **Notify / status characteristic:** `0000fe01-0000-1000-8000-00805f9b34fb`
- **Command frame:** `[0xF7, 0xA2, type, value, checksum, 0xFD]`,
  where `checksum = sum(payload bytes) % 256`. A bad checksum is silently ignored
  by the belt.
- **Commands** (all tiny): start, stop, set speed (0.5–6.0 km/h), set mode
  (standby / manual / auto), request status, request last-run record.
- **Status notification** (~every 750 ms) yields: state, speed, mode, time,
  distance, steps, button. No calories.
- **One BLE client at a time** — the official KingSmith app must be disconnected
  for us to connect, and vice versa.

## Architecture

Layered, with all logic separated from the UI. Lower layers know nothing about the
layers above them.

### 1. Protocol (pure, no Bluetooth)

Pure functions: encode commands, compute checksum, decode status notifications into
a `BeltStatus` value. No CoreBluetooth, no state. Fully unit-testable against known
byte vectors. **This is the key testability win** — the byte-level fiddling never
touches the radio.

### 2. BLE transport — `WalkingPadController`

CoreBluetooth glue: scan, connect, subscribe to `fe01`, write `fe02`. Exposes a
clean async interface (`start`, `stop`, `setSpeed`, `setMode`, `requestStatus`,
`requestLastRecord`) and publishes a `BeltStatus` stream
(state, speed, mode, time, distance, steps). Knows nothing about storage or UI.

### 3. Session engine — `SessionRecorder`

Consumes the `BeltStatus` stream as a small state machine: `idle → active → save`.

- Belt starts moving → open a session.
- Belt idle / standstill for **30 seconds** → close and persist a `WalkingSession`.
- **Backfill on connect:** call `requestLastRecord()`; if the belt's stored
  last-run totals are not already in our history (deduped by timestamp + steps),
  insert a backfilled session. This recovers walks done with the app closed.

### 4. Persistence — SwiftData

```
WalkingSession {
    start: Date
    end: Date
    durationSec: Int
    steps: Int
    distance: Double      // km
    avgSpeed: Double      // km/h
    maxSpeed: Double      // km/h
    source: SessionSource // .live | .backfill
}
```

One row per walk. Local store only in the first pass.

### 5. Stats (pure)

Pure functions over sessions producing daily / weekly / monthly rollups, goal-met
flags, streaks and milestones.

**Aggregation pattern (chosen): fetch a date range, roll up in Swift.** SwiftData
has no `GROUP BY`, so we fetch sessions in the window with a `#Predicate` and group
in memory by calendar day / ISO week / month-start, summing steps, distance and
time. At personal scale (low thousands of rows over years) this runs in
microseconds. A derived `DayStat` model for incremental pre-aggregation is noted as
a future option only if data volume ever made pattern A slow — not needed now.

### 6. UI (SwiftUI)

- **Menu bar** (`MenuBarExtra`): live steps / time / current speed, start–stop,
  speed ±, today's goal progress ring.
- **Main window**, opened from the menu bar:
  - **Today** — live session and today's totals vs goal.
  - **History** — list of recorded sessions.
  - **Trends** — Swift Charts: daily bars with week / month toggle, this-period
    vs last-period comparison.
  - **Settings** — daily goal, notification toggles, device pairing, launch at
    login, export.

`@Observable` view models bridge the engine and store to the views.

## Data flow

```
belt → fe01 notify → Protocol.decode → BeltStatus → SessionRecorder → SwiftData
UI reads SwiftData for history/trends, and subscribes to live BeltStatus for the menu bar
commands: UI → WalkingPadController → Protocol.encode → fe02 write
```

## Features

### Core (required)

- BLE pairing / connect / auto-reconnect.
- Control: start, stop, set speed, set mode.
- Live stats in the menu bar.
- Automatic session capture (auto start/stop) + backfill from the belt's last record.
- Local history of sessions.
- Daily / weekly / monthly trend charts.

### Optional (all included this pass)

- **Daily goal + progress** — set a step / distance / time target; show progress in
  the menu bar and dashboard; feed days-hit-vs-missed into trends.
- **Streaks & milestones** — consecutive-days-met-goal streaks and lifetime
  milestones (e.g. 1,000 km).
- **Notifications** (`UNUserNotificationCenter`, kept minimal) — goal reached,
  optional long-sit reminder, session-saved confirmation.
- **CSV / JSON export** — export history via a save panel for spreadsheets / backup.

## Error handling

- **Connection drop** → auto-reconnect with backoff; menu bar shows a disconnected
  state; **any in-flight session is saved with what we have** — never lose a walk.
- **Official app already connected** → surface "another app is connected to the
  belt" rather than failing silently.
- **Bad checksum / parse failure** → drop that one packet; another arrives in
  ~750 ms.
- **Backfill dedup** → match the belt's last-record totals against the most recent
  session (timestamp + steps) to avoid double-counting.

## Testing

- **Protocol** — encode/decode unit tests against known byte vectors.
- **Stats** — unit tests over synthetic session sets (rollups, streaks, goals).
- **SessionRecorder** — feed a scripted `BeltStatus` sequence, assert the sessions
  produced (start/stop detection, idle timeout, backfill dedup).
- **BLE transport** — thin; verified manually against the real belt.

## Suggested module layout

- **WalkingPadKit** (logic, no UI): `Protocol.swift`, `BeltStatus.swift`,
  `WalkingPadController.swift`, `SessionRecorder.swift`, SwiftData models,
  `Stats.swift`.
- **App** (SwiftUI): `App.swift`, menu-bar views, window views, view models,
  settings.

## Future development (not in the first pass)

- **iCloud sync** — SwiftData + CloudKit gives cross-device history and painless
  backup/restore for roughly a one-line `ModelConfiguration` change. **Requires the
  Apple Developer Program ($99/yr)**, which a local-only personal app does not
  otherwise need; private data uses the user's own iCloud quota at no per-GB cost.
  Plan: add an iCloud on/off toggle in Settings once enrolled.
- **Derived `DayStat` aggregation** — only if data volume ever outgrows in-memory
  rollups (it will not at personal scale).
- **Calorie estimate** — derive from body weight + distance if wanted.
