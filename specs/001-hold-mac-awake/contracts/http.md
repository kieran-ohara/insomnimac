# Contract: hold and release

The listener speaks HTTP/1.1 on the Mac's Tailscale IPv4 address, port 8463.
Every response carries `Content-Type: text/plain; charset=utf-8` and
`Connection: close`. Request bodies are ignored.

Times in replies are the Mac's local time, `HH:mm` on a 24-hour clock whatever
the Mac's own clock setting, followed by ` tomorrow`
when the hold ends on the next day.

## `POST /hold`

Starts a hold, or restarts the time limit of the hold in force.

| Status | Body |
|--------|------|
| 200 | `Held until 21:30` |
| 500 | `Could not hold` when macOS refuses the hold; a hold already in force stays |

## `POST /release`

Ends the hold in force.

| Status | Body |
|--------|------|
| 200 | `Released` when a hold was in force |
| 200 | `No hold` when none was |

## Anything else

| Request | Status |
|---------|--------|
| Another path | 404 |
| `/hold` or `/release` with a method other than `POST` | 405 |
| From outside the Tailscale interface or its IPv4 range | Connection closed with no reply |
| A request line other than `METHOD SP PATH SP HTTP/1.1`, a header line without a `name:` field, headers over 8 KB, or not complete within 5 seconds | Connection closed with no reply |

None of these change a hold in force.
