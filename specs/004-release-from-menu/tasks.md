---
description: "Task list for releasing the hold from the menu bar"
---

# Tasks: Release the hold from the menu bar

**Input**: Design documents from `specs/004-release-from-menu/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [contracts/menu.md](contracts/menu.md)

**Tests**: Written first, test-driven, with Swift Testing as before, in the
`@MainActor` `HoldStatusItemTests` suite nested in the serialized
`PowerAssertionTests`. Each test task is run and seen to fail before the
implementation task after it.

**Organization**: Each phase is one commit on `main`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1)

The package, the icon, the watch and the notifier already exist, so there is
no setup or foundational phase.

---

## Phase 1: User Story 1 - Release the hold from the Mac (Priority: P1) 🎯 MVP

**Goal**: While a hold is on, the icon's menu offers `Release Hold`, which ends the hold as the iPad's release does.

**Independent Test**: Hold from the iPad, open the icon's menu, choose `Release Hold`, and see the icon turn off and the `Hold released` notification.

### Tests for User Story 1

- [x] T001 [US1] In `Tests/InsomnimacCoreTests/HoldStatusItemTests.swift`, test the `Release Hold` item, finding it by title among the menu's items:
  - With no hold, after `menuWillOpen`, the only item not hidden is the `No hold` line.
  - Within 2 seconds of `hold(now: Date())`, without opening the menu, `Release Hold` is shown and enabled, below the `Held until …` line.
  - Choosing it with `menu.performActionForItem(at:)` leaves `sleepHold.status()` as `.off`, and within 2 seconds the icon reads `No hold` and the item is hidden.
  - With `SleepHold(limit: 2)`, once the hold has run out, the item is hidden after `menuWillOpen`.
  - In `clickingTheIconShowsWhenTheHoldEnds`, change `statusItem.menu?.items.count == 1` to count only items that are not hidden: the menu now always holds the hidden item.

### Implementation for User Story 1

- [x] T002 [US1] In `Sources/InsomnimacCore/HoldStatusItem.swift`, add a `Release Hold` `NSMenuItem` after the line, targeting the `HoldStatusItem`, whose action calls `sleepHold.release()`. Wherever a status is shown (on a change from the watch and in `menuWillOpen`), hide the item unless the status is `.on`. Add the `Release Hold` title to `Sources/InsomnimacCore/HoldWording.swift`. Make T001 pass.

**Checkpoint**: `make test` passes.

---

## Phase 2: On the Mac mini

- [x] T003 Build and update the installed app per `docs/setup.md`, hold from the iPad, and release from the icon's menu: the icon turns off and `Hold released` appears.

---

## Dependencies & Execution Order

- T002 needs T001; T003 needs T002 and the Mac mini.

### Parallel Opportunities

None: each task builds on the one before.

## Implementation Strategy

Phase 1 is the whole feature; Phase 2 sees it on the Mac mini.
