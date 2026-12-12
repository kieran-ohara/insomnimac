import AppKit
import InsomnimacCore

let sleepHold = SleepHold(limit: 8 * 60 * 60)
let listener = TailnetListener(
    sleepHold: sleepHold,
    port: 8463,
    bindAddress: TailnetAddress.current
)
listener.start()

// Without a declared activity App Nap may slow a process with no window;
// this kind still lets the Mac sleep when idle.
let activity = ProcessInfo.processInfo.beginActivity(
    options: .userInitiatedAllowingIdleSystemSleep,
    reason: "Serving holds from the iPad"
)

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let statusItem = MainActor.assumeIsolated {
    HoldStatusItem(
        statusItem: NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength),
        sleepHold: sleepHold
    )
}
app.run()
