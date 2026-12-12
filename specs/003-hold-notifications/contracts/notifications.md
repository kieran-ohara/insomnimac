# Contract: notifications

| Change | Title | Body |
|--------|-------|------|
| Started | `Hold started` | `Held until 21:30` |
| Renewed | `Hold renewed` | `Held until 22:10` |
| Released | `Hold released` | `The Mac sleeps when idle` |
| Ran out | `Hold ran out` | `The Mac sleeps when idle` |

Times use the wording the iPad's replies and the menu bar icon already use:
the Mac's local time, `HH:mm` on a 24-hour clock, with ` tomorrow` when the
hold ends on the next day.

Each change produces one notification within 2 seconds, unless
notifications for insomnimac are off in macOS's notification settings.
