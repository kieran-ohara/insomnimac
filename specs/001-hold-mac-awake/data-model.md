# Data Model: Hold a Mac awake on request

Nothing is stored. The one piece of state lives in the listener's memory and
ends with it.

## Hold

| Field | Meaning |
|-------|---------|
| `assertion` | The power assertion keeping the Mac awake, which power management ends at the time limit |
| `userActivity` | The user activity declared to bring the Mac to full wake |

There is at most one hold.

```mermaid
stateDiagram-v2
  [*] --> None
  None --> Held: hold
  Held --> Held: hold (time limit restarts)
  Held --> None: release
  Held --> None: time limit passes
```

The hold is in force while its assertion exists. Power management ends the
assertion when the time limit has elapsed (research, "Holding the Mac
awake"), so the Mac's wall clock plays no part. The end time in a hold's
reply is worked out when the hold is taken and is not kept.
