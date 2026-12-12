import Foundation
import InsomnimacCore
import Testing

extension PowerAssertionTests {
    @MainActor @Suite struct HoldNotifierTests {
        @Test func aHoldItsRenewalAndItsReleaseEachGiveOneNotification() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            let watch = HoldWatch(sleepHold: sleepHold)
            let posted = RecordedNotifications()
            let notifier = HoldNotifier(watch: watch, notifications: posted)

            _ = try sleepHold.hold(now: Date())
            try await waitUntil(within: .seconds(2)) { posted.all.count == 1 }
            _ = try sleepHold.hold(now: Date().addingTimeInterval(120))
            try await waitUntil(within: .seconds(2)) { posted.all.count == 2 }
            _ = sleepHold.release()
            try await waitUntil(within: .seconds(2)) { posted.all.count == 3 }
            try await Task.sleep(for: .milliseconds(1500))

            #expect(posted.all.map(\.title) == ["Hold started", "Hold renewed", "Hold released"])
            #expect(posted.all[0].body.wholeMatch(of: /Held until \d\d:\d\d( tomorrow)?/) != nil)
            #expect(posted.all[1].body.wholeMatch(of: /Held until \d\d:\d\d( tomorrow)?/) != nil)
            #expect(posted.all[1].body != posted.all[0].body)
            #expect(posted.all[2].body == "The Mac sleeps when idle")
            withExtendedLifetime(notifier) {}
        }

        @Test func aHoldThatRunsOutSaysSoAndTheNextHoldStartsAfresh() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 2)
            let watch = HoldWatch(sleepHold: sleepHold)
            let posted = RecordedNotifications()
            let notifier = HoldNotifier(watch: watch, notifications: posted)

            _ = try sleepHold.hold(now: Date())
            try await waitUntil(within: .seconds(2)) { posted.all.count == 1 }
            try await waitUntil(within: .seconds(4)) { posted.all.count == 2 }
            _ = try sleepHold.hold(now: Date())
            try await waitUntil(within: .seconds(2)) { posted.all.count == 3 }
            try await waitUntil(within: .seconds(4)) { posted.all.count == 4 }
            _ = sleepHold.release()
            try await Task.sleep(for: .milliseconds(1500))

            #expect(posted.all.map(\.title) == ["Hold started", "Hold ran out", "Hold started", "Hold ran out"])
            #expect(posted.all[1].body == "The Mac sleeps when idle")
            withExtendedLifetime(notifier) {}
        }
    }
}

@MainActor
private final class RecordedNotifications: Notifications {
    var all: [(title: String, body: String)] = []

    func post(title: String, body: String) {
        all.append((title, body))
    }
}

@MainActor
private func waitUntil(within limit: Duration, _ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now + limit
    while ContinuousClock.now < deadline {
        if condition() {
            return
        }
        try await Task.sleep(for: .milliseconds(50))
    }
    throw TimedOut(limit: limit)
}

private struct TimedOut: Error {
    let limit: Duration
}
