# Research: Release the hold from the menu bar

## Where the release is offered

**Decision**: A second item in the icon's menu, `Release Hold`, below the
`Held until …` line. It is shown while the hold is on and hidden otherwise,
and its visibility is set both when the watch reports a change and when the
menu opens.

**Rationale**: The menu already works its line out afresh on opening
(feature 002), so the item follows the same moment and is never offered for a
hold that has already ended. Hiding rather than disabling it leaves the
no-hold menu as it is today, a single `No hold` line (User Story 1,
scenario 3). `Release Hold` follows macOS's title case for menu commands.

**Alternatives considered**: A permanently shown item disabled while there
is no hold (a greyed-out command with nothing to act on).

## What releasing does

**Decision**: The item calls `SleepHold.release()`, the same call the
listener makes for `POST /release`. The icon and the notification then
follow from the `HoldWatch` as for any release.

**Rationale**: FR-001: a release from the menu ends the hold exactly as one
from the iPad does, so it goes through the one place that releases. The watch
sees the change within a second, which meets the 2-second icon requirement
and gives the `Hold released` notification without the menu knowing about
notifications.

**Alternatives considered**: Updating the icon directly on click (a second
path to the icon's state that the watch would then repeat).

## Testing

**Decision**: The icon's tests open the menu (`menuWillOpen`), check the item
is shown with a hold and hidden without one, and choose it with
`NSMenu.performActionForItem(at:)`, then check `SleepHold.status()` is off.

**Rationale**: That drives the real menu item and its action rather than
calling a method only the test would use.
