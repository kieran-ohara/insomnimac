import AppKit
import Foundation
import InsomnimacCore
import Testing

extension PowerAssertionTests {
    @MainActor @Suite struct HoldStatusItemTests {
        @Test func theIconFollowsAHoldItsRenewalAndItsRelease() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            defer { NSStatusBar.system.removeStatusItem(statusItem) }
            let watch = HoldWatch(sleepHold: sleepHold)
            let item = HoldStatusItem(statusItem: statusItem, sleepHold: sleepHold, watch: watch)
            #expect(icon(of: statusItem) == "No hold")

            _ = try sleepHold.hold(now: Date())
            #expect(try await becomes("Hold on", within: .seconds(2)) { icon(of: statusItem) })

            _ = try sleepHold.hold(now: Date())
            try await Task.sleep(for: .milliseconds(1500))
            #expect(icon(of: statusItem) == "Hold on")

            _ = sleepHold.release()
            #expect(try await becomes("No hold", within: .seconds(2)) { icon(of: statusItem) })
            withExtendedLifetime((item, watch)) {}
        }

        @Test func clickingTheIconShowsWhenTheHoldEnds() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            defer { NSStatusBar.system.removeStatusItem(statusItem) }
            let watch = HoldWatch(sleepHold: sleepHold)
            let item = HoldStatusItem(statusItem: statusItem, sleepHold: sleepHold, watch: watch)
            #expect(statusItem.menu?.items.filter { !$0.isHidden }.count == 1)
            #expect(statusItem.menu?.items.first?.isEnabled == false)
            #expect(menuLine(of: statusItem) == "No hold")

            _ = try sleepHold.hold(now: Date())
            #expect(try await becomesTrue(within: .seconds(2)) {
                menuLine(of: statusItem)?.wholeMatch(of: /Held until \d\d:\d\d( tomorrow)?/) != nil
            })
            let first = menuLine(of: statusItem)

            _ = try sleepHold.hold(now: Date().addingTimeInterval(120))
            #expect(try await becomesTrue(within: .seconds(2)) {
                menuLine(of: statusItem) != first
                    && menuLine(of: statusItem)?.wholeMatch(of: /Held until \d\d:\d\d( tomorrow)?/) != nil
            })

            _ = sleepHold.release()
            #expect(try await becomesTrue(within: .seconds(2)) { menuLine(of: statusItem) == "No hold" })
            withExtendedLifetime((item, watch)) {}
        }

        @Test func openingTheMenuShowsTheHoldAsItIsNow() throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            defer { NSStatusBar.system.removeStatusItem(statusItem) }
            let watch = HoldWatch(sleepHold: sleepHold)
            let item = HoldStatusItem(statusItem: statusItem, sleepHold: sleepHold, watch: watch)
            let menu = try #require(statusItem.menu)

            _ = try sleepHold.hold(now: Date())
            menu.delegate?.menuWillOpen?(menu)
            #expect(menuLine(of: statusItem)?.wholeMatch(of: /Held until \d\d:\d\d( tomorrow)?/) != nil)

            _ = sleepHold.release()
            menu.delegate?.menuWillOpen?(menu)
            #expect(menuLine(of: statusItem) == "No hold")
            withExtendedLifetime((item, watch)) {}
        }

        @Test func releaseHoldIsOfferedWhileAHoldIsOnAndEndsIt() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            defer { NSStatusBar.system.removeStatusItem(statusItem) }
            let watch = HoldWatch(sleepHold: sleepHold)
            let item = HoldStatusItem(statusItem: statusItem, sleepHold: sleepHold, watch: watch)
            let posted = RecordedNotifications()
            let notifier = HoldNotifier(watch: watch, notifications: posted)
            let menu = try #require(statusItem.menu)
            menu.delegate?.menuWillOpen?(menu)
            #expect(menu.items.filter { !$0.isHidden }.map(\.title) == ["No hold"])

            _ = try sleepHold.hold(now: Date())
            #expect(try await becomesTrue(within: .seconds(2)) { releaseHold(in: menu)?.isHidden == false })
            let release = try #require(releaseHold(in: menu))
            #expect(release.isEnabled)
            #expect(menu.index(of: release) == 1)

            menu.performActionForItem(at: menu.index(of: release))
            #expect(sleepHold.status() == .off)
            #expect(try await becomes("No hold", within: .seconds(2)) { icon(of: statusItem) })
            #expect(release.isHidden)
            #expect(posted.titles.last == "Hold released")
            withExtendedLifetime((item, watch, notifier)) {}
        }

        @Test func releaseHoldIsHiddenOnceAHoldHasRunOut() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 2)
            let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            defer { NSStatusBar.system.removeStatusItem(statusItem) }
            let watch = HoldWatch(sleepHold: sleepHold)
            let item = HoldStatusItem(statusItem: statusItem, sleepHold: sleepHold, watch: watch)
            let menu = try #require(statusItem.menu)
            _ = try sleepHold.hold(now: Date())
            #expect(try await becomesTrue(within: .seconds(2)) { releaseHold(in: menu)?.isHidden == false })

            #expect(try await becomesTrue(within: .seconds(5)) { sleepHold.status() == .ranOut })
            menu.delegate?.menuWillOpen?(menu)

            #expect(releaseHold(in: menu)?.isHidden == true)
            withExtendedLifetime((item, watch)) {}
        }

        @Test func theIconTurnsOffWhenAForgottenHoldEnds() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 2)
            let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            defer { NSStatusBar.system.removeStatusItem(statusItem) }
            let watch = HoldWatch(sleepHold: sleepHold)
            let item = HoldStatusItem(statusItem: statusItem, sleepHold: sleepHold, watch: watch)
            _ = try sleepHold.hold(now: Date())
            #expect(try await becomes("Hold on", within: .seconds(2)) { icon(of: statusItem) })

            #expect(try await becomes("No hold", within: .seconds(6)) { icon(of: statusItem) })
            withExtendedLifetime((item, watch)) {}
        }
    }
}

@MainActor
private func icon(of statusItem: NSStatusItem) -> String? {
    statusItem.button?.image?.accessibilityDescription
}

@MainActor
private final class RecordedNotifications: Notifications {
    var titles: [String] = []

    func post(title: String, body: String) {
        titles.append(title)
    }
}

@MainActor
private func releaseHold(in menu: NSMenu) -> NSMenuItem? {
    menu.items.first { $0.title == "Release Hold" }
}

@MainActor
private func menuLine(of statusItem: NSStatusItem) -> String? {
    statusItem.menu?.items.first?.title
}

@MainActor
private func becomesTrue(within limit: Duration, _ condition: () -> Bool) async throws -> Bool {
    let deadline = ContinuousClock.now + limit
    while ContinuousClock.now < deadline {
        if condition() {
            return true
        }
        try await Task.sleep(for: .milliseconds(50))
    }
    return condition()
}

@MainActor
private func becomes(
    _ expected: String,
    within limit: Duration,
    _ current: () -> String?
) async throws -> Bool {
    let deadline = ContinuousClock.now + limit
    while ContinuousClock.now < deadline {
        if current() == expected {
            return true
        }
        try await Task.sleep(for: .milliseconds(50))
    }
    return current() == expected
}
