# Setting up insomnimac

The Mac needs Tailscale running and, to be woken remotely, "Wake for network
access" turned on.

Build the app:

```sh
make
```

Install the app in your Applications folder and configure the launch agent:

```sh
mkdir -p ~/Applications ~/Library/LaunchAgents ~/Library/Logs
ditto .build/Insomnimac.app ~/Applications/Insomnimac.app
cp launchd/me.kieranohara.insomnimac.plist ~/Library/LaunchAgents/
plutil -replace ProgramArguments.0 -string "$HOME/Applications/Insomnimac.app/Contents/MacOS/insomnimac" ~/Library/LaunchAgents/me.kieranohara.insomnimac.plist
plutil -replace StandardErrorPath -string "$HOME/Library/Logs/insomnimac.log" ~/Library/LaunchAgents/me.kieranohara.insomnimac.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/me.kieranohara.insomnimac.plist
```

It now starts at every login. To update it, stop the running agent before
replacing the app, then start it again. The path update also migrates an
existing launch agent that pointed to the standalone binary.

```sh
make
launchctl bootout gui/$(id -u)/me.kieranohara.insomnimac
mkdir -p ~/Applications
ditto .build/Insomnimac.app ~/Applications/Insomnimac.app
plutil -replace ProgramArguments.0 -string "$HOME/Applications/Insomnimac.app/Contents/MacOS/insomnimac" ~/Library/LaunchAgents/me.kieranohara.insomnimac.plist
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
