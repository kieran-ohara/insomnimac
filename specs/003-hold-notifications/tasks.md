---
description: "Task list for notifying when a hold starts or ends"
---

# Tasks: Notify when a hold starts or ends

**Input**: Design documents from `specs/003-hold-notifications/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/notifications.md](contracts/notifications.md), [quickstart.md](quickstart.md)

**Tests**: Written first, test-driven, with Swift Testing as before. Each test
task is run and seen to fail before the implementation task after it. Every
suite that takes a power assertion is nested in the serialized
`PowerAssertionTests` suite, using `assertionsHeldByThisProcess()` and
`releaseEveryAssertionHeldByThisProcess()`; suites that touch AppKit or the
main thread are `@MainActor`.

**Organization**: Each phase is one commit on `main`, bottom to top.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2)

---

## Phase 1: Foundational - one watch on the hold's status

**Purpose**: `SleepHold` reports off, on or ran out, and one `HoldWatch` tells the icon of every change, ready for the notifier. The icon behaves as before.

- [x] T001 In `Tests/InsomnimacCoreTests/SleepHoldTests.swift`, replace the two `heldUntil()` tests with tests of `SleepHold.status()`, an enum `SleepHold.Status` with cases `off`, `on(until: Date)` and `ranOut`: `off` with no hold; `on(until: Date(timeIntervalSince1970: 1_800_000_060))` after `SleepHold(limit: 60).hold(now: Date(timeIntervalSince1970: 1_800_000_000))`; `on` with the renewed end after a renewal 30 seconds later; `off` after `release()`. With `SleepHold(limit: 2)`, once this process's `PreventUserIdleSystemSleep` assertion has gone (poll up to 5 seconds) it is `ranOut`, and after `release()` it is `off`.
- [x] T002 In `Sources/InsomnimacCore/SleepHold.swift`, replace `heldUntil()` with `public func status() -> Status`: `off` when no hold is stored, `on(until:)` with the stored end time while its assertion exists, `ranOut` when a hold is stored but its assertion is gone. `Status` is `public`, `Equatable` and `Sendable`. Update `Sources/InsomnimacCore/HoldStatusItem.swift` to read `status()`. Make T001 pass.
- [x] T003 In `Tests/InsomnimacCoreTests/HoldWatchTests.swift`, as a `@MainActor` suite nested in `PowerAssertionTests`, test a `HoldWatch(sleepHold:)` on `SleepHold(limit: 2)` with one watcher that records each `(before, after)` it is given: after a hold, then a renewal with a later `now`, it has recorded `(.off, .on)` then `(.on, .on)` with the two end times, each within 2 seconds; after the hold runs out it records `(.on, .ranOut)` within 4 seconds. A second test: hold, then `release()`, records `(.on, .off)` within 2 seconds. Poll every 50 ms.
- [x] T004 Create `Sources/InsomnimacCore/HoldWatch.swift`: an `@MainActor public final class HoldWatch` with `init(sleepHold: SleepHold)` and `public func onChange(_ watcher: @escaping @MainActor (SleepHold.Status, SleepHold.Status) -> Void)`, which asks `sleepHold.status()` once a second on a main-queue timer (holding itself weakly, cancelled in `deinit`) and calls every watcher when the status differs from the last one seen. Make T003 pass.
- [x] T005 Change `HoldStatusItem` in `Sources/InsomnimacCore/HoldStatusItem.swift` to `init(statusItem: NSStatusItem, sleepHold: SleepHold, watch: HoldWatch)`: drop its own timer and its own record of what it last showed, show the status at once, and update the image and menu line from `watch.onChange`. `ranOut` shows as off: `moon.zzz` and `No hold`. `menuWillOpen` still reads `sleepHold.status()` afresh. Update `Tests/InsomnimacCoreTests/HoldStatusItemTests.swift` to make a `HoldWatch` and pass it in; the existing icon tests must pass unchanged otherwise.
- [x] T006 In `Sources/insomnimac/main.swift`, make one `HoldWatch` on the `SleepHold`, keep it referenced, and pass it to the `HoldStatusItem`.

**Checkpoint**: `make test` passes; the icon follows holds as before.

---

## Phase 2: User Story 1 - Be told when a hold starts or ends (Priority: P1) 🎯 MVP

**Goal**: The app posts one notification per start, renewal, release and run-out, worded per the contract.

**Independent Test**: With the app installed, hold, renew and release from the iPad, and let a short hold run out; each gives its notification.

### Tests for User Story 1

- [x] T007 [US1] In `Tests/InsomnimacCoreTests/HoldNotifierTests.swift`, as a `@MainActor` suite nested in `PowerAssertionTests`, give a `HoldNotifier(watch:notifications:)` a `Notifications` that records each `(title, body)`, over a real `SleepHold` and `HoldWatch`. One test holds, renews with a later `now`, and releases, waits 1.5 seconds more, and checks the whole record is exactly `Hold started` and `Hold renewed` (bodies matching `/Held until \d\d:\d\d( tomorrow)?/`, the second different) and `Hold released` (`The Mac sleeps when idle`). Another, with `SleepHold(limit: 2)`, lets a hold run out, holds again straight away, lets that run out, releases, waits 1.5 seconds, and checks the whole record is exactly `Hold started`, `Hold ran out`, `Hold started`, `Hold ran out`.

### Implementation for User Story 1

- [x] T008 [US1] Create `Sources/InsomnimacCore/HoldNotifier.swift`: `public protocol Notifications { func post(title: String, body: String) }` and an `@MainActor public final class HoldNotifier` with `init(watch: HoldWatch, notifications: Notifications)` that maps each change per contracts/notifications.md and research.md ("Telling the changes apart") and posts it; `ranOut` or `off` to `off` posts nothing. Add the four titles and the idle body to `Sources/InsomnimacCore/HoldWording.swift`. Make T007 pass.
- [x] T009 [US1] Create `Sources/insomnimac/MacNotifications.swift`: a `Notifications` that calls `UNUserNotificationCenter.current().requestAuthorization(options: [.alert])` when made, and posts each notification as a `UNNotificationRequest` with a new identifier and no trigger, and as the centre's delegate shows notifications even while the app is frontmost. In `Sources/insomnimac/main.swift`, make it and a `HoldNotifier` on the same `HoldWatch`, and keep both referenced.

**Checkpoint**: `make test` passes; `make` builds the app with the notifier wired in.

---

## Phase 3: User Story 2 - Turn the notifications on or off, on the Mac mini (Priority: P2)

There is nothing to build for User Story 2: the app bundle `make` already builds is what lists insomnimac in macOS's notification settings.

- [x] T010 [US2] On the Mac mini, per quickstart.md and `docs/setup.md`: update the app, allow notifications when macOS asks, and check insomnimac is listed in System Settings > Notifications; hold, renew and release from the iPad and see each notification; turn insomnimac's notifications off there and see a hold pass silently, then on again; rebuild and update, and note whether macOS asks again. Record anything that contradicts research.md in research.md.

---

## Dependencies & Execution Order

```mermaid
flowchart LR
  P1[Phase 1: status and watch] --> P2[Phase 2: US1 notifications and the app] --> P3[Phase 3: US2 on the Mac mini]
```

- T002 needs T001; T004 needs T002 and T003; T005 needs T004; T006 needs T005.
- T008 needs T007; T009 needs T008.
- T010 needs the app from Phase 2 and the user at the Mac mini.

### Parallel Opportunities

None worth taking: each task builds on the one before.

## Implementation Strategy

Phase 1 is a refactor the icon's tests guard. Phase 2 is the MVP: the app
notifies on every change. Phase 3 confirms the switch macOS provides.
