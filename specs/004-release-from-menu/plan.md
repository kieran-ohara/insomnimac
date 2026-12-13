# Implementation Plan: Release the hold from the menu bar

**Branch**: `main` | **Date**: 2026-12-13 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/004-release-from-menu/spec.md`

## Summary

The icon's menu gains a `Release Hold` item, shown only while a hold is on.
Choosing it calls `SleepHold.release()`, the same call the iPad's release
makes, and the icon and notification follow through the existing
`HoldWatch`. Research: [research.md](research.md). Contract:
[contracts/menu.md](contracts/menu.md).

## Constitution Check

`.specify/memory/constitution.md` is still the unfilled template, so there
are no gates to check.

## Design

- **`HoldStatusItem`** adds a `Release Hold` menu item targeting itself.
  Whenever it shows a status (on a change from the watch, and on
  `menuWillOpen`), the item is hidden unless the status is on. Its action
  calls `sleepHold.release()`.
- **`HoldWording`** gains the `Release Hold` title.
- Nothing else changes: the release reaches the icon and the notifier through
  `HoldWatch`.

## Constraints on order

None: one change to one class and its tests.

## Project Structure

### Documentation (this feature)

```text
specs/004-release-from-menu/
├── plan.md
├── research.md
├── contracts/
│   └── menu.md
└── tasks.md             # /speckit-tasks
```

There is no new data (the hold's status is feature 003's) and nothing the
acceptance scenarios leave out, so there is no data model or quickstart.

### Source Code (repository root)

```text
Sources/InsomnimacCore/
├── HoldStatusItem.swift     # + the Release Hold item
└── HoldWording.swift        # + its title
Tests/InsomnimacCoreTests/
└── HoldStatusItemTests.swift  # + the item's tests
```

**Structure Decision**: The existing package; the change sits in the menu it
extends.
