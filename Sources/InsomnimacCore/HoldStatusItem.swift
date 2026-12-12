import AppKit
import Foundation

@MainActor
public final class HoldStatusItem {
    private static let checkInterval: DispatchTimeInterval = .seconds(1)

    private let statusItem: NSStatusItem
    private let sleepHold: SleepHold
    private let check = DispatchSource.makeTimerSource(queue: .main)
    private var shownOn: Bool?

    public init(statusItem: NSStatusItem, sleepHold: SleepHold) {
        self.statusItem = statusItem
        self.sleepHold = sleepHold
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

    private func show() {
        let on = sleepHold.heldUntil() != nil
        guard on != shownOn else {
            return
        }
        shownOn = on
        let image = on
            ? NSImage(systemSymbolName: "cup.and.heat.waves.fill", accessibilityDescription: "Hold on")
            : NSImage(systemSymbolName: "moon.zzz", accessibilityDescription: "No hold")
        image?.isTemplate = true
        statusItem.button?.image = image
    }
}
