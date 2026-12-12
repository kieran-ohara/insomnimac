import AppKit
import InsomnimacCore

let sleepHold = SleepHold(limit: 8 * 60 * 60)
let listener = TailnetListener(
    sleepHold: sleepHold,
    port: 8463,
    bindAddress: TailnetAddress.current
)
// Without a declared activity App Nap may slow a process with no window;
// this kind still lets the Mac sleep when idle.
let activity = ProcessInfo.processInfo.beginActivity(
    options: .userInitiatedAllowingIdleSystemSleep,
    reason: "Serving holds from the iPad"
)

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let (watch, statusItem) = MainActor.assumeIsolated {
    let watch = HoldWatch(sleepHold: sleepHold)
    let statusItem = HoldStatusItem(
        statusItem: NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength),
        sleepHold: sleepHold,
        watch: watch
    )
    return (watch, statusItem)
}
listener.start()
app.run()
