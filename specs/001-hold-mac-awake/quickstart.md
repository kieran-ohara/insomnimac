# Quickstart: seeing a hold work

What the acceptance scenarios leave out.

- **The Shortcut**: one "Get Contents of URL" action, method `POST`, URL
  `http://<the Mac's MagicDNS name or Tailscale address>:8463/hold` (or
  `/release`), followed by "Show Result" to see the reply.
- **Seeing the hold without waiting for sleep**: `pmset -g assertions` on the
  Mac lists `PreventUserIdleSystemSleep` held by `insomnimac` while a hold is
  in force, with its timeout.
- **Seeing the wake become a full wake**: after waking the Mac with a magic
  packet and sending a hold, `pmset -g log | grep -E "Wake from|DarkWake"` on
  the Mac should show a `DarkWake` due to `Enet.MagicPacket`, then
  `DarkWake to FullWake`. A `DarkWake` followed by `Maintenance Sleep` means
  the hold did not arrive in time (research, "Waking from a magic packet").
- **Seeing the Mac sleep**: the Mac only sleeps when idle if its Energy
  settings allow it. "Prevent automatic sleeping when the display is off" has
  to be off, or the Mac never sleeps and a release shows no effect.
- **Before relying on it on the Mac mini**: check whether the application
  firewall is on and whether macOS asks for Local Network access for the
  listener (research, "Constraints still to observe on the Mac mini"). Either
  shows up as the Shortcut timing out while `pmset` shows no hold.
