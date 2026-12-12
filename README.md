# insomnimac

A small listener that keeps a Mac awake when asked, and lets it sleep again
when told.

## Why

A Mac that goes to sleep drops off Tailscale, so it cannot be worked on
remotely. Leaving it awake all the time fixes that, but the aim here is a Mac
that sleeps by default and stays awake only for as long as someone is using
it from elsewhere, for example from an iPad.

Remote Login would do the job, by running `caffeinate` over SSH. That opens a
full shell on the Mac for the sake of two commands. insomnimac exposes only
those two.

## What it does

- **Hold**: keep the Mac from going to sleep.
- **Release**: end the hold, so the Mac sleeps again when idle.

## How it is used

```mermaid
sequenceDiagram
  participant iPad
  participant Waker as Always-on device on the Mac's network
  participant Mac as Mac running insomnimac
  iPad->>Waker: wake the Mac
  Waker->>Mac: Wake-on-LAN packet
  iPad->>Mac: hold
  Note over iPad,Mac: work on the Mac
  iPad->>Mac: release
  Note over Mac: sleeps when idle
```

Everything the iPad sends travels over Tailscale.

## Design

- **HTTP.** The iPad's Shortcuts app can send a web request with a built-in
  action, so hold and release are one tap each and need no client app.
- **Tailscale only.** It listens on the Mac's Tailscale address and nowhere
  else, so nothing on the local network or the internet can reach it.
- **Every hold has a time limit.** A hold ends by itself after 8 hours
  unless it is renewed by asking again. A release that never arrives must not
  leave the Mac awake for good.
- **Swift.** One native binary with no runtime to install or keep in place,
  which suits a background service. It asks macOS for the sleep hold
  directly, the way `caffeinate` does.
- **A user-level background service**, started at login. Holding a Mac awake
  needs no administrator rights.

## Setting it up

The Mac needs Tailscale running and, to be woken remotely, "Wake for network
access" turned on.

Build the binary:

```sh
make
```

Put it where the launch agent expects it, then install the agent with your
user name in place of `USERNAME`:

```sh
mkdir -p ~/.local/bin
cp .build/release/insomnimac ~/.local/bin/
sed "s/USERNAME/$(id -un)/g" launchd/insomnimac.plist > ~/Library/LaunchAgents/insomnimac.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/insomnimac.plist
```

It now starts at every login. To update it, build again, copy the binary in
place and restart it:

```sh
make
cp .build/release/insomnimac ~/.local/bin/
launchctl kickstart -k gui/$(id -u)/insomnimac
```

`pmset -g assertions` shows the hold while one is in force.

## Using it from an iPad

Make two shortcuts, each a "Get Contents of URL" action followed by "Show
Result":

| Shortcut | Method | URL | Reply |
|----------|--------|-----|-------|
| Hold | POST | `http://<the Mac's Tailscale name>:8463/hold` | `Held until 21:30` |
| Release | POST | `http://<the Mac's Tailscale name>:8463/release` | `Released`, or `No hold` |

Holding again before the 8 hours are up starts them again. A Mac woken by a
Wake-on-LAN packet goes back to sleep after about a minute, so send the hold
soon after waking it.
