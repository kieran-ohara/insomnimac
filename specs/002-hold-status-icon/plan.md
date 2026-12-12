# Implementation Plan: Show whether a hold is on in the menu bar

**Branch**: `main` | **Date**: 2026-12-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/002-hold-status-icon/spec.md`

## Summary

The listener's process also puts an icon in the menu bar: a steaming cup
while a hold is on, a sleeping moon while it is off. Clicking it shows
`Held until 21:30` or `No hold`, the same words the iPad gets. The icon asks
`SleepHold` once a second for when the hold ends, which covers hold, release
and expiry alike. Research: [research.md](research.md). Contract:
[contracts/menu-bar.md](contracts/menu-bar.md).

## Constitution Check

`.specify/memory/constitution.md` is still the unfilled template, so there
are no gates to check.

## Design

```mermaid
flowchart LR
  iPad -- "POST /hold, /release" --> Listener[TailnetListener]
  Listener --> Hold[SleepHold]
  Icon[HoldStatusItem] -- "heldUntil(), once a second" --> Hold
  Icon --> MenuBar[macOS menu bar]
```

- **`SleepHold`** keeps the end time of the hold, for display only, and gains
  `heldUntil() -> Date?`: the end time while the hold's assertion exists,
  `nil` otherwise. `release()` uses the same assertion check it already has.
- **The `Held until …` wording** moves out of `TailnetListener` into one
  internal place both the listener and the icon use, so the two cannot drift.
- **`HoldStatusItem`** (in `InsomnimacCore`, using AppKit) draws into a menu
  bar item it is given; whoever makes the item owns it. It takes a
  `SleepHold`, asks it once a second on the main thread and sets the image,
  its accessibility description and the menu line per the contract when the
  answer changes.
- **The executable** becomes an accessory `NSApplication`: it starts the
  listener as before, makes a menu bar item and a `HoldStatusItem` drawing
  into it on the same `SleepHold`,
  declares a user-initiated activity that allows idle sleep, and runs the
  AppKit run loop.

```mermaid
flowchart TB
  subgraph Before
    mainB[main.swift: dispatchMain] --> LB[TailnetListener] --> SB[SleepHold]
  end
  subgraph After
    mainA[main.swift: NSApplication run loop] --> LA[TailnetListener] --> SA[SleepHold]
    mainA --> I[HoldStatusItem] --> SA
    LA --> W[HoldWording]
    I --> W
  end
```

## Constraints on order

- `SleepHold.heldUntil()` and the shared wording come before
  `HoldStatusItem`, which uses both.
- The executable changes last: it needs `HoldStatusItem`.

## Project Structure

### Documentation (this feature)

```text
specs/002-hold-status-icon/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── menu-bar.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Sources/
├── InsomnimacCore/
│   ├── SleepHold.swift          # + heldUntil()
│   ├── HoldWording.swift        # the reply and menu wording, moved from TailnetListener
│   ├── HoldStatusItem.swift     # new
│   ├── TailnetAddress.swift
│   └── TailnetListener.swift    # uses HoldWording.swift
└── insomnimac/
    └── main.swift               # NSApplication run loop
Tests/
└── InsomnimacCoreTests/
    ├── SleepHoldTests.swift     # + heldUntil()
    └── HoldStatusItemTests.swift  # new
```

**Structure Decision**: The existing package. The icon sits beside the
listener in the library, so both are tested the same way.
