# Implementation Plan: Notify when a hold starts or ends

**Branch**: `main` | **Date**: 2026-12-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/003-hold-notifications/spec.md`

## Summary

insomnimac already runs as `Insomnimac.app`, which macOS requires before it
will post notifications or list insomnimac in its notification settings.
`SleepHold`
answers with a status (off, on until a time, or ran out), and one watcher
checks it once a second and tells both the menu bar icon and a new notifier
when it changes. The notifier posts one notification per start, renewal,
release or run-out. Research: [research.md](research.md). Contract:
[contracts/notifications.md](contracts/notifications.md).

## Constitution Check

`.specify/memory/constitution.md` is still the unfilled template, so there
are no gates to check.

## Design

```mermaid
flowchart TB
  subgraph Before
    IB[HoldStatusItem: own timer] -- "heldUntil()" --> SB[SleepHold]
  end
  subgraph After
    W[HoldWatch: once a second] -- "status()" --> SA[SleepHold]
    W --> IA[HoldStatusItem]
    W --> N[HoldNotifier] --> P[Notifications port]
    P --> UN[UserNotifications, in the app]
  end
```

- **`SleepHold.status()`** replaces `heldUntil()`: off, on until a time, or
  ran out (a hold taken and not released whose assertion power management
  has ended).
- **`HoldWatch`** asks for the status once a second on the main thread and
  passes each change, with the status before and after, to whoever watches.
  `HoldStatusItem` loses its own timer and is told by `HoldWatch` instead; its
  menu still works the line out afresh when it opens.
- **`HoldNotifier`** turns a change into a title and body per the contract and
  posts it through `Notifications`, a port with one method. The app's
  implementation asks macOS for permission at start and posts through
  `UNUserNotificationCenter`.
- **The app**: unchanged. `make` already builds and signs
  `.build/Insomnimac.app` from `packaging/Info.plist`, and the launch agent
  runs the executable inside it.

## Constraints on order

- `SleepHold.status()` and `HoldWatch` come before the notifier, which is told
  of changes by the watch.

## Project Structure

### Documentation (this feature)

```text
specs/003-hold-notifications/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── notifications.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Sources/
├── InsomnimacCore/
│   ├── SleepHold.swift           # status() replaces heldUntil()
│   ├── HoldWatch.swift           # new
│   ├── HoldStatusItem.swift      # told by HoldWatch
│   ├── HoldNotifier.swift        # new, with the Notifications port
│   └── HoldWording.swift         # + the notification wording
└── insomnimac/
    ├── main.swift                # wires HoldWatch, the icon and the notifier
    └── MacNotifications.swift    # new: Notifications through UserNotifications
Tests/
└── InsomnimacCoreTests/
    ├── SleepHoldTests.swift      # status()
    ├── HoldWatchTests.swift      # new
    ├── HoldStatusItemTests.swift # driven through HoldWatch
    └── HoldNotifierTests.swift   # new
```

**Structure Decision**: The existing package. The `UserNotifications`
implementation sits in the executable target, the only code that runs
inside the app bundle; everything with behaviour stays in the library, where
the tests reach it.
