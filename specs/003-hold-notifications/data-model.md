# Data Model: Notify when a hold starts or ends

## Hold status

What `SleepHold.status()` answers, replacing `heldUntil()`.

```mermaid
stateDiagram-v2
  [*] --> Off
  Off --> On: hold
  On --> On: hold (new end time)
  On --> Off: release
  On --> RanOut: time limit passes
  RanOut --> On: hold
  RanOut --> Off: release
```

| Status | Meaning |
|--------|---------|
| Off | No hold has been taken since the last release |
| On, until a time | A hold's assertion exists; the time is when it ends |
| Ran out | A hold was taken and not released, and power management has ended its assertion |
