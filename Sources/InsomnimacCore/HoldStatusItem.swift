import AppKit
import Foundation

@MainActor
public final class HoldStatusItem: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let sleepHold: SleepHold
    private let line = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let release = NSMenuItem(title: HoldWording.releaseHold, action: nil, keyEquivalent: "")

    public init(statusItem: NSStatusItem, sleepHold: SleepHold, watch: HoldWatch) {
        self.statusItem = statusItem
        self.sleepHold = sleepHold
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        line.isEnabled = false
        menu.addItem(line)
        release.target = self
        release.action = #selector(releaseHold)
        menu.addItem(release)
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
        showInMenu(sleepHold.status())
    }

    @objc private func releaseHold() {
        _ = sleepHold.release()
    }

    private func showInMenu(_ status: SleepHold.Status) {
        line.title = Self.wording(status)
        if case .on = status {
            release.isHidden = false
        } else {
            release.isHidden = true
        }
    }

    private static func wording(_ status: SleepHold.Status) -> String {
        guard case .on(let end) = status else {
            return HoldWording.noHold
        }
        return HoldWording.heldUntil(end, now: Date())
    }

    private func show(_ status: SleepHold.Status) {
        showInMenu(status)
        statusItem.button?.image = if case .on = status {
            OwlStatusImage.awake
        } else {
            OwlStatusImage.asleep
        }
    }
}
