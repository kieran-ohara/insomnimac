import AppKit
import Foundation

@MainActor
public final class HoldStatusItem: NSObject, NSMenuDelegate {
    private static let checkInterval: DispatchTimeInterval = .seconds(1)

    private let statusItem: NSStatusItem
    private let sleepHold: SleepHold
    private let check = DispatchSource.makeTimerSource(queue: .main)
    private let line = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var shownEnd: Date??

    public init(statusItem: NSStatusItem, sleepHold: SleepHold) {
        self.statusItem = statusItem
        self.sleepHold = sleepHold
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        line.isEnabled = false
        menu.addItem(line)
        statusItem.menu = menu
        show()
        check.schedule(deadline: .now() + Self.checkInterval, repeating: Self.checkInterval)
        check.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.show() }
        }
        check.resume()
    }

    deinit {
        check.cancel()
    }

    // The timer may not have run since the hold last changed, and "tomorrow"
    // goes stale at midnight, so the line is worked out afresh on opening.
    public func menuWillOpen(_ menu: NSMenu) {
        line.title = Self.wording(sleepHold.heldUntil())
    }

    private static func wording(_ end: Date?) -> String {
        end.map { HoldWording.heldUntil($0, now: Date()) } ?? HoldWording.noHold
    }

    private func show() {
        let end = sleepHold.heldUntil()
        guard end != shownEnd else {
            return
        }
        shownEnd = end
        line.title = Self.wording(end)
        let image = end != nil
            ? NSImage(systemSymbolName: "cup.and.heat.waves.fill", accessibilityDescription: "Hold on")
            : NSImage(systemSymbolName: "moon.zzz", accessibilityDescription: HoldWording.noHold)
        image?.isTemplate = true
        statusItem.button?.image = image
    }
}
