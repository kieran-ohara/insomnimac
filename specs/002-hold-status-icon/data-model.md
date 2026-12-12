# Data Model: Show whether a hold is on in the menu bar

The hold from the first feature gains one field, kept for display.

## Hold

| Field | Meaning |
|-------|---------|
| `assertion` | The power assertion keeping the Mac awake; while it exists the hold is on |
| `userActivity` | The user activity declared to bring the Mac to full wake |
| `endsAt` | When the hold ends, for the icon's menu line; never used to decide whether the hold is on |

`SleepHold.heldUntil()` returns `endsAt` while `assertion` exists, and
nothing otherwise.
