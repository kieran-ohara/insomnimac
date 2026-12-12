# Contract: hold and release

The listener speaks HTTP/1.1 on the Mac's Tailscale IPv4 address, port 8463.
Every response carries `Content-Type: text/plain; charset=utf-8` and
`Connection: close`. Request bodies are ignored.

Times in replies are the Mac's local time, `HH:mm`, followed by ` tomorrow`
when the hold ends on the next day.

## `POST /hold`

Starts a hold, or restarts the time limit of the hold in force.

| Status | Body |
|--------|------|
| 200 | `Held until 21:30` |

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
| From an address outside Tailscale's ranges | Connection closed with no reply |
| Not a readable HTTP request, too large, or too slow | Connection closed with no reply |

None of these change a hold in force.
