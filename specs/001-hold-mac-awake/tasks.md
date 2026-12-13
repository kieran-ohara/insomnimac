---
description: "Task list for holding a Mac awake on request"
---

# Tasks: Hold a Mac awake on request

**Input**: Design documents from `specs/001-hold-mac-awake/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/http.md](contracts/http.md), [quickstart.md](quickstart.md)

**Tests**: Written first, test-driven. Each test task is run and seen to fail
before the implementation task after it. Tests use Swift Testing
(`import Testing`, from the `swift-testing` package; research.md "Testing")
and run with `swift test`. They take real power assertions
and open real connections; nothing is mocked. Listener tests that expect a
request to be accepted bind to the development Mac's own Tailscale address,
so they need Tailscale running.

Tests count the power assertions this process holds, so no two of them may
run at once. Every suite that takes an assertion is nested in one parent
suite, `@Suite(.serialized) struct PowerAssertionTests {}` in
`Tests/InsomnimacCoreTests/PowerAssertionTests.swift`, declared as
`extension PowerAssertionTests { @Suite struct ... }`. Swift Testing
otherwise runs tests in parallel, across suites as well as within them.

**Organization**: Each phase is one pull request in a stack, bottom to top.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)

## Phase 1: Setup

**Purpose**: A Swift package that builds.

- [x] T001 Create `Package.swift` for Swift tools 6.2, platform macOS 15 or later, with an executable target `insomnimac` (`Sources/insomnimac/main.swift`, empty) and no package dependencies. The library and test targets are added with their first files (T004), since SwiftPM warns about a target with no sources and `swift test` fails with no tests.
- [x] T002 [P] Create `Makefile` with a default `build` target running `swift build -c release` and a `test` target running `swift test`
- [x] T003 [P] Create `.gitignore` ignoring `.build/` and `.swiftpm/`

**Checkpoint**: `make` succeeds.

---

## Phase 2: User Story 1 - Keep the Mac awake while working on it remotely (Priority: P1) 🎯 MVP

**Goal**: `POST /hold` from a device on the tailnet brings the Mac to full wake and holds it awake for 8 hours, replying with when the hold ends.

**Independent Test**: Run the built binary, send `POST /hold` to the Mac's Tailscale address on port 8463 from another tailnet device, and see `PreventUserIdleSystemSleep` held by `insomnimac` in `pmset -g assertions` with its timeout.

### Tests for User Story 1

- [x] T004 [US1] Add to `Package.swift` a library target `InsomnimacCore` (`Sources/InsomnimacCore/`) and a test target `InsomnimacCoreTests` (`Tests/InsomnimacCoreTests/`) depending on it; the library gets its first file in T006, so the test fails to compile until then. Create `Tests/InsomnimacCoreTests/PowerAssertionTests.swift` holding the serialized parent suite (see Tests above). In `Tests/InsomnimacCoreTests/SleepHoldTests.swift`, as a suite nested in it, test that `SleepHold(limit: 60).hold(now:)` returns `now` plus 60 seconds and leaves this process holding exactly one `PreventUserIdleSystemSleep` assertion with `TimeoutSeconds` 60 and `TimeoutAction` `TimeoutActionRelease`, read back with `IOPMCopyAssertionsByProcess` for this process's pid and `IOPMAssertionCopyProperties`. Also assert this process declared remote user activity, by finding its user-activity assertion in the same `IOPMCopyAssertionsByProcess` result. Release the hold at the end of the test.
- [x] T005 [US1] In the same file, test that a second `hold(now:)` 10 seconds after the first returns the later end time and still leaves exactly one `PreventUserIdleSystemSleep` assertion for this process, with a different assertion ID from the first.

### Implementation for User Story 1

- [x] T006 [US1] Implement `SleepHold` in `Sources/InsomnimacCore/SleepHold.swift` per research.md "Holding the Mac awake": `init(limit: TimeInterval)`; `hold(now: Date) throws -> Date` calls `IOPMAssertionDeclareUserActivity` with `kIOPMUserActiveRemote`, then `IOPMAssertionCreateWithProperties` with type `kIOPMAssertPreventUserIdleSystemSleep`, name `insomnimac hold`, `kIOPMAssertionTimeoutKey` set to the limit and `kIOPMAssertionTimeoutActionKey` set to `kIOPMAssertionTimeoutActionRelease`, then releases the previous assertion if any, ignoring the error from one power management already timed out. If either call fails it throws and leaves any previous assertion in place. Keeps the assertion ID and end time privately. IOKit stays private to this file. Make T004 and T005 pass.
- [x] T007 [US1] In `Tests/InsomnimacCoreTests/TailnetListenerTests.swift`, as a suite nested in `PowerAssertionTests`, test against a `TailnetListener` bound to the development Mac's Tailscale address (from `TailnetAddress.current()`) on an ephemeral port, with a `SleepHold(limit: 60)`:
  - `POST /hold` replies 200, `Content-Type: text/plain; charset=utf-8`, `Connection: close`, with a body starting `Held until ` followed by `HH:mm`, and the process then holds a `PreventUserIdleSystemSleep` assertion.
  - With `SleepHold(limit: 86400)`, the body ends ` tomorrow`.
  - `GET /hold` replies 405, `POST /elsewhere` replies 404, and neither takes an assertion.
- [x] T008 [US1] In the same file, test that a `TailnetListener` bound to `127.0.0.1` closes a connection from `127.0.0.1` without a reply and takes no assertion, because the peer is outside Tailscale's ranges.
- [x] T009 [US1] Implement `TailnetListener` in `Sources/InsomnimacCore/TailnetListener.swift` per research.md "Listening for requests" and "Reaching only the tailnet" and contracts/http.md:
  - `init(sleepHold:port:bindAddress:)`, where `bindAddress` is a `() -> TailnetAddress?`. `TailnetAddress` (`Sources/InsomnimacCore/TailnetAddress.swift`) is an IPv4 address and an interface name; `TailnetAddress.current()` finds, with `getifaddrs`, the interface carrying a `fd7a:115c:a1e0::/48` address and its address in `100.64.0.0/10`.
  - `start()` binds a non-blocking BSD socket to that address and the port and serves it with Dispatch read sources (research.md "Listening for requests"). The socket is also bound to the interface with `IP_BOUND_IF`. Every 5 seconds it looks the address up again and binds afresh when it differs from the bound one or the listener has stopped, leaving the hold untouched.
  - Each connection: close without reply when the peer is outside `100.64.0.0/10`. Otherwise set `SO_NOSIGPIPE`, keep all I/O non-blocking, and read until the end of the headers, which must fall within the first 8 KB and 5 seconds, else close without reply. A request line that is not exactly `METHOD SP PATH SP HTTP/1.1`, or a header line that is not `name: value`, is closed without reply. Each connection's socket is closed once, after its Dispatch sources have finished cancelling. The address check and accept handler hold the listener weakly, so a listener no longer referenced stops listening; `start()` acts only on its first call. Route `POST /hold` to `SleepHold.hold(now:)` and reply `Held until HH:mm` (24-hour, whatever the Mac's clock setting) in the Mac's local time, or 500 `Could not hold` when `hold` throws, with ` tomorrow` when the end is on the next local day. Other paths get 404; `/hold` with another method gets 405. Every reply carries the contract's headers and then closes.
  - Expose the bound port for tests that ask for an ephemeral one.
  - Make T007 and T008 pass.
- [x] T010 [US1] Make the `insomnimac` target depend on `InsomnimacCore` in `Package.swift`, and wire `Sources/insomnimac/main.swift`: a `SleepHold(limit: 8 * 60 * 60)` handed to `TailnetListener(port: 8463, bindAddress: TailnetAddress.current)`, started, then `dispatchMain()`

**Checkpoint**: The Independent Test above passes from the iPad.

---

## Phase 3: User Story 2 - Let the Mac sleep again when finished (Priority: P2)

**Goal**: `POST /release` ends the hold and says whether there was one.

**Independent Test**: With a hold in force, send `POST /release` and see the `insomnimac` assertion gone from `pmset -g assertions`.

### Tests for User Story 2

- [x] T011 [US2] In `Tests/InsomnimacCoreTests/SleepHoldTests.swift`, test that `release()` after a hold returns `true` and leaves this process with no `PreventUserIdleSystemSleep` assertion, and that `release()` with no hold returns `false`
- [x] T012 [US2] In `Tests/InsomnimacCoreTests/TailnetListenerTests.swift`, test that `POST /release` replies 200 `Released` after a `POST /hold` and 200 `No hold` with none, and that `GET /release` replies 405

### Implementation for User Story 2

- [x] T013 [US2] Add `release() -> Bool` to `SleepHold` in `Sources/InsomnimacCore/SleepHold.swift`: release the assertion and the declared user activity with `IOPMAssertionRelease` (left in place, the activity keeps the Mac awake until the display-sleep time runs out), clear the end time, and return whether a hold was in force. Make T011 pass.
- [x] T014 [US2] Route `POST /release` in `Sources/InsomnimacCore/TailnetListener.swift` to `SleepHold.release()`, replying `Released` or `No hold`. Make T012 pass.

**Checkpoint**: Hold then release from the iPad; the Mac sleeps after its idle time.

---

## Phase 4: User Story 3 - A forgotten hold ends by itself (Priority: P3)

**Goal**: A hold nobody releases ends at its time limit.

**Independent Test**: With a short limit, hold, wait past the limit, and see the assertion gone and a release answer `No hold`.

### Tests for User Story 3

- [x] T015 [US3] In `Tests/InsomnimacCoreTests/SleepHoldTests.swift`, test that after `SleepHold(limit: 2).hold(now: Date())` this process's `PreventUserIdleSystemSleep` assertion disappears within 5 seconds (power management released it), then that `release()` returns `false` and leaves this process holding no assertions, the declared user activity included.

### Implementation for User Story 3

- [x] T016 [US3] In `Sources/InsomnimacCore/SleepHold.swift`, treat a hold as in force only while its assertion still exists (`IOPMAssertionCopyProperties`), checked before anything is released, so `release()` returns `false` once power management has ended it, while still releasing the declared user activity and clearing the stored hold. The end time is not stored. Make T015 pass.

**Checkpoint**: All three stories pass `make test`.

---

## Phase 5: Starting at login

**Purpose**: The listener starts by itself when the user logs in (FR-005, User Story 1 scenario 3), and the README describes what was built.

- [x] T017 [P] Create `launchd/me.kieranohara.insomnimac.plist`: a launch agent with label `me.kieranohara.insomnimac`, `ProgramArguments` giving the binary's absolute path as `/Users/USERNAME/.local/bin/insomnimac` and `StandardErrorPath` as `/Users/USERNAME/Library/Logs/insomnimac.log` (launchd does not expand `~`), `RunAtLoad` and `KeepAlive` true
- [x] T018 [P] Give the hold's 8-hour limit in the Design section of `README.md`, which ends at Design. In `docs/setup.md`, say how to build, create `~/.local/bin`, `~/Library/LaunchAgents` and `~/Library/Logs`, put the binary and `launchd/me.kieranohara.insomnimac.plist` in place with its two paths set under `$HOME` by `plutil -replace`, load it with `launchctl bootstrap gui/$(id -u)`, update it, and set up the two Shortcuts per quickstart.md
- [x] T019 Check the Mac mini per quickstart.md: the application firewall and Local Network prompts, and the power log showing `DarkWake` due to `Enet.MagicPacket` then `DarkWake to FullWake` after a hold. Record anything that contradicts research.md in research.md.

---

## Dependencies & Execution Order

```mermaid
flowchart LR
  P1[Phase 1: Setup] --> P2[Phase 2: US1 hold]
  P2 --> P3[Phase 3: US2 release]
  P2 --> P4[Phase 4: US3 expiry]
  P3 --> P4
  P4 --> P5[Phase 5: Starting at login]
```

- US2 and US3 both build on US1's `SleepHold` and `TailnetListener`. US3's test uses `release()`, so it follows US2.
- Within each story: the test task runs and fails, then the implementation task makes it pass.
- T010 needs T006 and T009. T019 needs T017 and the Mac mini.

### Parallel Opportunities

- T002 and T003 alongside each other once T001 exists.
- T017 and T018 alongside each other.
- Story phases touch the same two source files, so they run one after another.

## Implementation Strategy

Phase 2 is the MVP: once it lands, a hold from the iPad keeps the Mac awake, run by hand. Each phase after it adds one behaviour and passes `make test` on its own.
