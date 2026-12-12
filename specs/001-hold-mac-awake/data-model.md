# Data Model: Hold a Mac awake on request

Nothing is stored. The one piece of state lives in the listener's memory and
ends with it.

## Hold

| Field | Meaning |
|-------|---------|
| `endsAt` | The moment the hold ends unless renewed or released |
| `assertion` | The power assertion keeping the Mac awake |

There is at most one hold.

```mermaid
stateDiagram-v2
  [*] --> None
  None --> Held: hold (endsAt = now + time limit)
  Held --> Held: hold (endsAt = now + time limit)
  Held --> None: release
  Held --> None: endsAt passes
```

The hold is in force while `endsAt` is in the future. Power management ends
the assertion at the same moment (research, "Holding the Mac awake").
