---
description: "Task list for showing whether a hold is on in the menu bar"
---

# Tasks: Show whether a hold is on in the menu bar

**Input**: Design documents from `specs/002-hold-status-icon/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/menu-bar.md](contracts/menu-bar.md), [quickstart.md](quickstart.md)

**Tests**: Written first, test-driven, with Swift Testing as in the first
feature. Each test task is run and seen to fail before the implementation
task after it. Every suite that takes a power assertion is nested in the
serialized `PowerAssertionTests` suite
(`Tests/InsomnimacCoreTests/PowerAssertionTests.swift`), using its
`assertionsHeldByThisProcess()` and `releaseEveryAssertionHeldByThisProcess()`.

**Organization**: Each phase is one commit on `main`, bottom to top.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2)

The package, test setup and `SleepHold` already exist, so there is no setup
or foundational phase.

---

## Phase 1: User Story 1 - See at a glance whether the Mac is being held awake (Priority: P1) 🎯 MVP

**Goal**: A menu bar icon that shows whether a hold is on, following hold, release and expiry within 2 seconds.

**Independent Test**: With the updated agent running, look at the menu bar; hold from the iPad, look again; release, look again.

### Tests for User Story 1

- [x] T001 [US1] In `Tests/InsomnimacCoreTests/SleepHoldTests.swift`, test `SleepHold.heldUntil()`: `nil` with no hold; after `SleepHold(limit: 60).hold(now: Date(timeIntervalSince1970: 1_800_000_000))` it returns `Date(timeIntervalSince1970: 1_800_000_060)`; after a renewal 30 seconds later it returns the renewed end; after `release()` it returns `nil`; and with `SleepHold(limit: 2)`, once this process's `PreventUserIdleSystemSleep` assertion has disappeared (poll up to 5 seconds), it returns `nil`. Release every assertion at the end of each test.

### Implementation for User Story 1

- [x] T002 [US1] In `Sources/InsomnimacCore/SleepHold.swift`, store the hold's end time alongside its assertion, for display only, set by `hold(now:)` and cleared by `release()`, and add `public func heldUntil() -> Date?` returning it while `IOPMAssertionCopyProperties` still finds the assertion, `nil` otherwise. `release()` keeps deciding from the assertion alone. Make T001 pass.
- [x] T003 [US1] In `Tests/InsomnimacCoreTests/HoldStatusItemTests.swift`, as a `@MainActor` suite nested in `PowerAssertionTests`, make an `NSStatusBar.system` item in the test (removed at the end) and a `HoldStatusItem(statusItem:sleepHold:)` drawing into it on a `SleepHold(limit: 60)`: the item's button image's accessibility description is `No hold` straight away; after `hold(now: Date())` it becomes `Hold on` within 2 seconds; after a renewal it is still `Hold on` 1.5 seconds later; after `release()` it becomes `No hold` within 2 seconds. A second test with `SleepHold(limit: 2)` sees it turn `Hold on` and then `No hold` within 6 seconds of the hold, with no release. Poll every 50 ms rather than sleeping a fixed time.
- [x] T004 [US1] Create `Sources/InsomnimacCore/HoldStatusItem.swift` per contracts/menu-bar.md: an `@MainActor public final class HoldStatusItem` with `init(statusItem: NSStatusItem, sleepHold: SleepHold)` that draws into the item it is given, and a main-queue timer once a second, holding the item weakly and cancelled in `deinit`, that asks `sleepHold.heldUntil()` and, when on/off changes, sets the button image to the SF Symbol `cup.and.heat.waves.fill` (accessibility description `Hold on`) or `moon.zzz` (`No hold`), as template images. Make T003 pass.
- [x] T005 [US1] In `Sources/insomnimac/main.swift`, run as an accessory app: `NSApplication.shared` with `.accessory` activation policy, keep the `TailnetListener` and `SleepHold` as now, make a `HoldStatusItem` on a new `NSStatusBar.system` item and the same `SleepHold` and keep it referenced, call `ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Serving holds from the iPad")` and keep the token, then `NSApplication.shared.run()` instead of `dispatchMain()`. With no hold, `pmset -g assertions` lists nothing for the process.

**Checkpoint**: `make test` passes; the release binary shows the moon, and the cup while a hold is on.

---

## Phase 2: User Story 2 - See when the hold ends (Priority: P2)

**Goal**: Clicking the icon shows `Held until …` or `No hold`, worded as the iPad's replies.

**Independent Test**: Hold from the iPad, click the icon and compare with the iPad's reply; release and click again.

### Tests for User Story 2

- [x] T006 [US2] Move the `Held until HH:mm[ tomorrow]`, `No hold` and `Released` wording out of `Sources/InsomnimacCore/TailnetListener.swift` into an internal `enum HoldWording` in `Sources/InsomnimacCore/HoldWording.swift`, used by the listener and by `HoldStatusItem`. The existing listener tests cover it and must still pass; no new test.
- [x] T007 [US2] In `Tests/InsomnimacCoreTests/HoldStatusItemTests.swift`, test the item's menu: it has one disabled item reading `No hold` with no hold; within 2 seconds of `hold(now: Date())` it matches `/Held until \d\d:\d\d( tomorrow)?/`; within 2 seconds of a renewal two minutes later it shows a different time in the same form; within 2 seconds of `release()` it reads `No hold` again.

### Implementation for User Story 2

- [x] T008 [US2] In `Sources/InsomnimacCore/HoldStatusItem.swift`, give the item a menu with one disabled item (`autoenablesItems` off) whose title the timer sets from `heldUntil()` with `HoldWording`, updating whenever the end time changes, so a renewal shows its new time. As the menu's delegate it also works the title out afresh in `menuWillOpen`, so an open menu is never behind the timer and ` tomorrow` does not outlive midnight; a test opens the menu straight after a hold and a release. Make T007 pass.

**Checkpoint**: `make test` passes; clicking the icon shows the same time the iPad was told.

---

## Phase 3: On the Mac mini

- [ ] T009 Build, update the installed agent per `docs/setup.md` ("To update it"), and check per quickstart.md: the icon follows holds and releases from the iPad within 2 seconds after the Mac has been idle for several minutes (App Nap). Record anything that contradicts research.md in research.md.

---

## Dependencies & Execution Order

```mermaid
flowchart LR
  P1[Phase 1: US1 icon] --> P2[Phase 2: US2 menu line] --> P3[Phase 3: on the Mac mini]
```

- T002 needs T001; T004 needs T002 and T003; T005 needs T004.
- T007 needs T006; T008 needs T007.
- T009 needs the release binary from Phase 2.

### Parallel Opportunities

None worth taking: each task builds on the one before, mostly in the same
two files.

## Implementation Strategy

Phase 1 is the MVP: once it lands, the menu bar shows whether the Mac is held.
Phase 2 adds when the hold ends.
