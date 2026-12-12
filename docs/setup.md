# Setting up insomnimac

The Mac needs Tailscale running and, to be woken remotely, "Wake for network
access" turned on.

Build the binary:

```sh
make
```

Put it in place, then install the launch agent with its paths pointing into
your home folder:

```sh
mkdir -p ~/.local/bin ~/Library/LaunchAgents ~/Library/Logs
cp .build/release/insomnimac ~/.local/bin/
cp launchd/me.kieranohara.insomnimac.plist ~/Library/LaunchAgents/
plutil -replace ProgramArguments.0 -string "$HOME/.local/bin/insomnimac" ~/Library/LaunchAgents/me.kieranohara.insomnimac.plist
plutil -replace StandardErrorPath -string "$HOME/Library/Logs/insomnimac.log" ~/Library/LaunchAgents/me.kieranohara.insomnimac.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/me.kieranohara.insomnimac.plist
```

It now starts at every login. To update it, build again, stop it, copy the
binary in place and start it again. Copying over the binary while it runs can
get the running copy killed for an invalid code signature.

```sh
make
launchctl bootout gui/$(id -u)/me.kieranohara.insomnimac
cp .build/release/insomnimac ~/.local/bin/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/me.kieranohara.insomnimac.plist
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
