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
            let item = HoldStatusItem(statusItem: statusItem, sleepHold: sleepHold)
            #expect(icon(of: statusItem) == "No hold")

            _ = try sleepHold.hold(now: Date())
            #expect(try await becomes("Hold on", within: .seconds(2)) { icon(of: statusItem) })

            _ = try sleepHold.hold(now: Date())
            try await Task.sleep(for: .milliseconds(1500))
            #expect(icon(of: statusItem) == "Hold on")

            _ = sleepHold.release()
            #expect(try await becomes("No hold", within: .seconds(2)) { icon(of: statusItem) })
            withExtendedLifetime(item) {}
        }

        @Test func theIconTurnsOffWhenAForgottenHoldEnds() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 2)
            let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            defer { NSStatusBar.system.removeStatusItem(statusItem) }
            let item = HoldStatusItem(statusItem: statusItem, sleepHold: sleepHold)
            _ = try sleepHold.hold(now: Date())
            #expect(try await becomes("Hold on", within: .seconds(2)) { icon(of: statusItem) })

            #expect(try await becomes("No hold", within: .seconds(6)) { icon(of: statusItem) })
            withExtendedLifetime(item) {}
        }
    }
}

@MainActor
private func icon(of statusItem: NSStatusItem) -> String? {
    statusItem.button?.image?.accessibilityDescription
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
