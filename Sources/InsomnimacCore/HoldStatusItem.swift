import AppKit
import Foundation

@MainActor
public final class HoldStatusItem: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let sleepHold: SleepHold
    private let line = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    public init(statusItem: NSStatusItem, sleepHold: SleepHold, watch: HoldWatch) {
        self.statusItem = statusItem
        self.sleepHold = sleepHold
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        line.isEnabled = false
        menu.addItem(line)
        statusItem.menu = menu
        show(watch.lastSeen)
        watch.onChange { [weak self] _, now in
            self?.show(now)
        }
    }

    // The watch may not have looked since the hold last changed, and
    // "tomorrow" goes stale at midnight, so the line is worked out afresh on
    // opening.
    public func menuWillOpen(_ menu: NSMenu) {
        line.title = Self.wording(sleepHold.status())
    }

    private static func wording(_ status: SleepHold.Status) -> String {
        guard case .on(let end) = status else {
            return HoldWording.noHold
        }
        return HoldWording.heldUntil(end, now: Date())
    }

    private func show(_ status: SleepHold.Status) {
        line.title = Self.wording(status)
        let image = if case .on = status {
            NSImage(systemSymbolName: "cup.and.heat.waves.fill", accessibilityDescription: "Hold on")
        } else {
            NSImage(systemSymbolName: "moon.zzz", accessibilityDescription: HoldWording.noHold)
        }
        image?.isTemplate = true
        statusItem.button?.image = image
    }
}
