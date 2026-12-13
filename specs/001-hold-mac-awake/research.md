# Research: Hold a Mac awake on request

## Holding the Mac awake

**Decision**: A hold does two things, in this order:

1. Declares remote user activity with `IOPMAssertionDeclareUserActivity` and
   `kIOPMUserActiveRemote`, which brings a Mac in dark wake to full wake.
2. Takes an IOKit power assertion of type `kIOPMAssertPreventUserIdleSystemSleep`
   with `IOPMAssertionCreateWithProperties`, giving it the hold's time limit
   as `kIOPMAssertionTimeoutKey` and `kIOPMAssertionTimeoutActionRelease` as
   its timeout action.

A repeated hold does both again: it takes a fresh assertion and then releases
the previous one, so there is no moment with neither. A release calls
`IOPMAssertionRelease`.

**Rationale**: The idle-sleep assertion is the one `caffeinate -i` takes. It
stops idle system sleep only, so a deliberate sleep still works and the
display may still sleep, as the spec's edge cases and assumptions require.
The header says it "has no effect if the system is in Dark Wake", which is
why the hold declares user activity first (see "Waking from a magic packet"
below). With the
timeout set on the assertion, power management itself ends a forgotten hold
(User Story 3), whatever happens to the listener's own timers. Power
management also drops every assertion a process holds when the process exits,
which gives the spec's "listener stops, hold ends" edge case for free.

The header's default timeout action is `TimeoutActionTurnOff`, which leaves a
dead assertion behind that has to be re-armed. Asking for `Release` instead,
and taking a new assertion per hold, keeps one shape for every hold. Releasing
an assertion power management has already timed out returns an error, which
is expected and ignored.

The time the hold ends is kept by the listener alongside the assertion ID,
since replies need it (contract). A hold is in force while that time is in
the future.

**Alternatives considered**: Running `caffeinate` as a child process
(another process to supervise, and its expiry is a second clock to keep in
step). A listener-side timer that releases the assertion (expiry would then
depend on the timer firing; the assertion timeout does not).
`kIOPMAssertNetworkClientActive`, which holds in dark wake on AC power (it
keeps the Mac in dark wake rather than bringing it to full wake, and the
header points remote clients that need the screen or GPU to
`IOPMAssertionDeclareUserActivity` with `kIOPMUserActiveRemote` instead).

## Waking from a magic packet

**Decision**: Treat a Mac woken by a magic packet as being in dark wake, with
about a minute before it sleeps again, and have every hold bring it to full
wake (see "Holding the Mac awake").

**Rationale**: Dark wake is the partial wake macOS uses for background work
while asleep: CPU and network up, display off, back to sleep after seconds to
about a minute ("Maintenance Sleep" in the power log). Community reports and
tools agree that a magic packet lands the Mac in dark wake:
[mac-wakelight](https://github.com/natsumesou/mac-wakelight), written for a
Mac mini on Ethernet, looks for a `DarkWake` caused by `Enet.MagicPacket` in
the power log; a [developer forum report](https://developer.apple.com/forums/thread/771999)
gives 30 seconds to a minute of wake that further packets do not extend; and
[wake-on-lan](https://github.com/jasonmcaffee/wake-on-lan) reports that
`caffeinate -i` is ignored in dark wake, and promotes to full wake with
`caffeinate -u` first. None of these is Apple documentation, and no power log
from a magic-packet wake on the Mac mini has been seen yet (quickstart).

Whether apps in the logged-in session, such as Orca, run normally in dark
wake is not documented anywhere found; full wake is the state they are known
to run in.

The hold has to arrive inside that minute, after Tailscale has reconnected.
A hold that arrives too late finds the Mac asleep, and the Shortcut sees a
timeout; sending the hold again after another wake recovers.

The header does not say whether remote user activity turns the display on,
as local user activity does, or only brings up what a remote user needs.
Either way the display sleeps again after the Mac's display-sleep time while
the idle-sleep assertion keeps the Mac in full wake.

Magic packets are reported to be unreliable on Apple Silicon over Wi-Fi; the
Mac mini is on Ethernet.

**Alternatives considered**: Keeping the Mac in dark wake with
`kIOPMAssertNetworkClientActive` (apps the user drives remotely are not known
to run there).

**Observed on the Mac mini (2026-12-12)**: after a Wake-on-LAN packet and a
hold from the iPad, the power log showed two Ethernet dark wakes of about 10
seconds each, logged as `Enet.TCPData` rather than `Enet.MagicPacket`, and
then `DarkWake to FullWake … due to HID Activity` in the same second the hold
was taken. So the Mac came up in dark wake as expected, and the hold's
declared remote activity brought it to full wake and lit the display, which
the header had left open. Which wake the packet caused, if either, the log
does not say.

## Listening for requests

**Decision**: A BSD socket served with Dispatch read sources, with a minimal
reader for the request line of an HTTP/1.1 request. No package dependencies.

**Rationale**: The contract has two requests with no body. Reading up to the
end of the headers, taking the method and path from the first line and
replying with `Connection: close` covers it. A dependency such as
Hummingbird or SwiftNIO brings a large tree to serve two routes. Reads are
capped in size and time so a stalled or oversized request is dropped rather
than held open.

Network.framework's `NWListener` was tried first. It cannot serve a
connection the Mac makes to its own Tailscale address: the connection reaches
the listener, then fails with "Address already in use" (listener bound to the
address) or never leaves `preparing` (listener on every address). Loopback and
the LAN address work, and a BSD socket bound to the Tailscale address accepts
the same connection. A listener that cannot be reached from its own Mac
cannot be tested against the real Tailscale address, so the socket is used.

**Alternatives considered**: Hummingbird (a well-tested HTTP stack, at the
cost of the NIO dependency tree for two routes); `NWListener` (see above).

## Reaching only the tailnet

**Decision**: Bind the listener to the Mac's Tailscale IPv4 address and to
the Tailscale interface itself (`IP_BOUND_IF`). The address is found by
looking through the Mac's network interfaces for the one carrying an address
in Tailscale's IPv6 range, `fd7a:115c:a1e0::/48`, and taking its address in
`100.64.0.0/10`. Also refuse, by closing without a reply, any
connection whose remote address is outside Tailscale's IPv4 range,
`100.64.0.0/10`. Only an IPv4 socket is bound, so no IPv6 peer can connect.

**Rationale**: Binding to the Tailscale address keeps the listener off the
local network's address and off the internet. It is not enough on its own:
macOS uses the weak host model, so a packet arriving on the Ethernet port
addressed to the Tailscale address is accepted. Binding to the interface
refuses such a packet, and checking the peer's address is a second line.
`100.64.0.0/10` alone does not identify Tailscale: it is the carrier-grade
NAT range, which other interfaces can use, so the interface is picked out by
its Tailscale IPv6 address instead. A device on the local network that gives itself a
`100.64.0.0/10` address still cannot complete a connection, because the Mac
routes its reply into Tailscale, not back out of the Ethernet port.

The address is found from the interfaces rather than from `tailscale ip`,
because the Tailscale CLI on macOS refuses to run for users outside the
`admin` group, and FR-006 says the listener runs without administrator
rights.

Tailscale may not be up yet when the listener starts at login, and its
interface or address can change while it runs. Every 5 seconds the listener
looks up the Tailscale address again and, when it differs from the one it is
bound to (or the listener has stopped after an accept error), binds afresh.
A hold in force is untouched, so a Tailscale blip during remote work does not
let the Mac sleep.

A client that hangs up before its reply is written would raise `SIGPIPE` on
the write, which stops the process and with it the hold; accepted sockets set
`SO_NOSIGPIPE`, and all socket I/O is non-blocking so one slow client cannot
hold up the queue every connection shares.

Only the IPv4 address is bound. A Shortcut addressing the Mac by its MagicDNS
name may try IPv6 first and then fall back to IPv4.

**Alternatives considered**: Listening on every interface and relying on the
peer check alone (exposes the port on the local network, where it shows up
in scans). Asking Tailscale's local API who the peer is (Tailscale's own
ranges already say that, without another dependency).

## Running as a service

**Decision**: A per-user launchd agent in `~/Library/LaunchAgents`, with
`RunAtLoad` and `KeepAlive`. A `Makefile` builds a release binary. The
agent's property list is kept in the repo, and copying the binary and the
property list into place and loading the agent with `launchctl bootstrap
gui/<uid>` is done by hand.

**Rationale**: A launch agent starts at login (FR-005) and runs as the user
without administrator rights (FR-006). `KeepAlive` restarts the listener if
it crashes. The crash ends the hold, as the spec's edge case allows.

A launch agent runs only while the user is logged in. After a power cut, a
Mac mini with FileVault turned on waits at the login screen, and neither
Tailscale nor the listener is running until someone logs in.

**Alternatives considered**: A launch daemon (needs administrator rights to
install and runs outside the user's session). A login item app (needs an app
bundle, more than a background binary needs).

## Constraints still to observe on the Mac mini

- **Application firewall**: if the Mac's firewall is on, macOS asks whether
  an unsigned binary may accept incoming connections. A launch agent has no
  window to show the question in. Whether the firewall is on, and how the
  binary is allowed through, is checked on the Mac mini before relying on
  the listener (quickstart).
- **Local Network privacy**: macOS asks the user before an app talks to the
  local network. Whether Tailscale addresses count as the local network for a
  launch agent has not been confirmed (quickstart).

## Testing

**Decision**: Swift Testing, run by `swift test`, in a test target of the
package, from the `swift-testing` package pinned to the toolchain's release.

**Rationale**: The project has no code yet, so there is no existing setup to
match. The copy of Swift Testing in Apple's Command Line Tools cannot be
imported alongside Foundation (`no such module '_Testing_Foundation'`), and
the Command Line Tools have no XCTest, so a machine without Xcode needs the
package. Tests exercise the real technology: the hold tests take real
power assertions and read them back with `IOPMCopyAssertionsByProcess`; the
listener tests open real connections to a listener bound on the development
Mac's own Tailscale address, so they need Tailscale running there. A short
time limit is passed in so expiry can be seen within the test.
