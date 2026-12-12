# Research: Show whether a hold is on in the menu bar

## Where the icon lives

**Decision**: In the listener's own process. The executable becomes an
`NSApplication` with the `.accessory` activation policy (no Dock icon, no
menu of its own) and runs the AppKit run loop instead of `dispatchMain()`.
The listener keeps serving requests on its own queue.

**Rationale**: The hold is state inside the listener. Showing it from the
same process needs no way of asking another process, and the icon is there
exactly while the listener runs, which is what the spec assumes. A launch
agent bootstrapped into the `gui/<uid>` domain runs in the user's session,
where it may show UI. A probe on the Mac mini showed an unbundled binary
with the `.accessory` policy getting a visible menu bar item with an image
and a menu; no app bundle is needed.

**Alternatives considered**: A separate menu bar app asking the listener for
the hold over HTTP (a second process to install and start, and a status
endpoint the iPad does not need). Bundling the binary as an `.app` (only
needed for things this feature does not use, such as a Dock icon or
notifications).

## Telling on from off

**Decision**: SF Symbols as template images: `cup.and.heat.waves.fill` while a
hold is on, `moon.zzz` while it is off. Each image carries an accessibility
description of the state.

**Rationale**: The two differ in shape, so colour is not needed (FR-001).
Template images are drawn by the menu bar in its own colour, so both read in
light and dark menu bars (SC-001). Both symbols exist on this macOS (probe).

**Alternatives considered**: One symbol in two colours (fails FR-001);
custom artwork (no designs, and SF Symbols already adapt to the menu bar).

## Keeping the icon in step

**Decision**: The icon asks `SleepHold` for the hold's end time once a second
on the main thread and redraws when the answer changes. `SleepHold` answers
with its stored end time while the hold's power assertion still exists, and
with nothing otherwise.

**Rationale**: Asking covers hold, release and expiry the same way. Expiry
happens inside power management with no call into the listener, so a push
from `hold` and `release` alone would miss it; asking whether the assertion
still exists is how the first feature already decides whether a hold is in
force. Once a second meets the 2-second requirement (SC-002) at the cost of
one IOKit lookup a second.

The end time is kept for display only. Whether a hold is in force
still comes from the assertion, never from the clock.

**Alternatives considered**: `SleepHold` notifying observers on hold and
release, plus a timer at the end time for expiry (two mechanisms where one
does, and the timer's clock is not the one power management uses).

## App Nap

**Decision**: The process declares an activity with
`ProcessInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep)`
for its lifetime.

**Rationale**: As an `NSApplication`, the process becomes eligible for App
Nap, which can delay its timers and its listener when it has no visible
window. The activity keeps it responsive while still allowing idle sleep, so
it does not hold the Mac awake by itself. Whether App Nap would delay a
menu-bar-only process has not been observed; the activity is cheap
insurance (quickstart). With no hold, `pmset -g assertions` lists nothing
for the process, so the activity takes no sleep assertion of its own.

## Clicking the icon

**Decision**: Clicking opens a menu with one disabled line: `Held until
21:30` (with ` tomorrow` as for the iPad) while a hold is on, `No hold` while
it is off.

**Rationale**: The same wording the iPad gets (first feature's contract), so
the Mac and the iPad say the same thing (User Story 2, scenario 1).

## Testing

**Decision**: `SleepHold`'s end-time answer is tested against real power
assertions, as before. The status item is tested by making it in the test
process and reading its image's accessibility description and its menu line
after a hold, a release and an expiry.

**Rationale**: The test process runs in the user's session and makes status
items as the plain binary does, so the item is tested directly. Each test
makes its own `NSStatusBar` item and hands it to `HoldStatusItem`, which
draws into the item it is given; the executable hands it one too.
