# Implementation Plan: Hold a Mac awake on request

**Branch**: `main` | **Date**: 2026-12-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/001-hold-mac-awake/spec.md`

## Summary

A Swift command-line listener, run as a per-user launch agent, that accepts
`POST /hold` and `POST /release` from devices on the tailnet. A hold brings
the Mac from the dark wake a magic packet leaves it in to full wake, then
takes an idle-sleep power assertion that power management itself ends after
8 hours; a release drops it. Replies are plain text a Shortcut can show as it is.
Research: [research.md](research.md). Contract: [contracts/http.md](contracts/http.md).

## Constitution Check

`.specify/memory/constitution.md` is still the unfilled template, so there
are no gates to check.

## Design

```mermaid
flowchart LR
  iPad -- "POST /hold, /release (tailnet)" --> Listener[TailnetListener]
  Listener --> Hold[SleepHold]
  Hold -- "power assertion" --> PM[macOS power management]
  launchd -- "starts at login, restarts on crash" --> Listener
```

- **`SleepHold`** is the service the spec names: `hold(now:)` returns when
  the hold ends; `release()` says whether a hold was in force. Each hold
  declares remote user activity, so a Mac in dark wake comes to full wake,
  before taking the idle-sleep assertion. It owns the assertion and the end
  time, and keeps IOKit private. The time limit
  is passed in when it is made: 8 hours in the binary, seconds in tests.
- **`TailnetListener`** finds the Mac's Tailscale address, binds to it,
  refuses peers outside Tailscale's ranges, reads the request line and calls
  `SleepHold`. It turns `SleepHold`'s answers into the contract's replies,
  including the local-time wording. It binds again when it fails, without
  touching the hold.
- **The executable** makes a `SleepHold` with the 8-hour limit, hands it to a
  `TailnetListener` on port 8463, and runs.
- **Build**: a `Makefile` builds the release binary. The launch agent's
  property list lives in the repo; putting the binary and the property list
  in place and loading the agent is done by hand.

## Constraints on order

- `SleepHold` comes before `TailnetListener`, which calls it.
- The launch agent's property list comes last: it needs a binary that serves
  the contract.
- The README's "Open questions" are answered by the spec and this plan; the
  README is brought in line once the listener is installed, since its
  install and use sections then describe something real.

## Project Structure

### Documentation (this feature)

```text
specs/001-hold-mac-awake/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── http.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Package.swift
Sources/
├── InsomnimacCore/
│   ├── SleepHold.swift
│   └── TailnetListener.swift
└── insomnimac/
    └── main.swift
Tests/
└── InsomnimacCoreTests/
    ├── SleepHoldTests.swift
    └── TailnetListenerTests.swift
launchd/
└── me.kieranohara.insomnimac.plist  # launch agent property list
Makefile
```

**Structure Decision**: One Swift package. The library target holds
everything with behaviour so the tests can reach it; the executable only
wires it together.
