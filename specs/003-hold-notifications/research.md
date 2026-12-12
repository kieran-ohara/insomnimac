# Research: Notify when a hold starts or ends

## Running as an app

**Decision**: Notifications are posted from `Insomnimac.app`, the bundle `make`
already builds (`packaging/Info.plist`, bundle identifier
`me.kieranohara.insomnimac`, `LSUIElement`, ad-hoc signature).

**Rationale**: macOS's notification centre refuses a process that is not in
an app bundle. A probe on the Mac mini: a plain binary calling
`UNUserNotificationCenter.current()` is terminated with
`bundleProxyForCurrentProcess is nil`; the same binary inside a minimal
signed `.app`, started directly from `Contents/MacOS` as launchd starts it,
gets the centre. The bundle is also what lists insomnimac in macOS's
notification settings, which is where the spec puts the on/off switch
(User Story 2).

**Alternatives considered**: Posting through `osascript` (`display
notification`), which needs no bundle (the notifications would belong to
Script Editor, so they could not be turned off for insomnimac alone, which
User Story 2 needs).

## Asking permission

**Decision**: At start, the app asks for permission to post alerts
(`requestAuthorization(options: [.alert])`). macOS asks the user once; after
that the answer lives in macOS's notification settings.

**Rationale**: FR-001. Asking at every start is harmless: macOS asks the
user only the first time.

Whether macOS keeps the answer across rebuilds, whose ad-hoc signatures
differ, has not been observed (quickstart).

## Telling the changes apart

**Decision**: `SleepHold` answers with a status, replacing `heldUntil()`:
off, on until a time, or ran out. It has run out when a hold was taken and
not released but its assertion is gone. One `HoldWatch` asks for the status
once a second on the main thread and tells the icon and the notifier when it
changes.

| From | To | Change |
|------|----|--------|
| off or ran out | on | started |
| on until one time | on until another | renewed |
| on | off | released |
| on | ran out | ran out |

**Rationale**: A release clears the hold in `SleepHold`, while running out
leaves it in place with its assertion gone, so the two endings are told
apart by what `SleepHold` already holds rather than by comparing clocks. One
watcher in place of the icon's own timer keeps a single once-a-second check
for everything that shows the hold.

**Alternatives considered**: `SleepHold` calling back on hold and release
(expiry still needs the check, so there would be two mechanisms). A second
timer in the notifier (two checks that could see a change at different
moments).

## Testing

**Decision**: The notifier reaches macOS through a small port,
`Notifications`, with one method to post a title and body. The app's
implementation uses `UNUserNotificationCenter`; the tests give the notifier
one that records what it was asked to post, and drive real `SleepHold`
changes.

**Rationale**: The test process is not an app bundle, so it cannot reach the
notification centre at all (see "Running as an app"). The behaviour worth
testing is which change produces which notification; delivery is macOS's,
and the quickstart covers it on the Mac mini.
