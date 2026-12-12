import Foundation
import InsomnimacCore
import Testing

extension PowerAssertionTests {
    @MainActor @Suite struct HoldWatchTests {
        @Test func aWatcherIsToldOfAHoldItsRenewalAndItsRunningOut() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 2)
            let watch = HoldWatch(sleepHold: sleepHold)
            var changes: [(SleepHold.Status, SleepHold.Status)] = []
            watch.onChange { changes.append(($0, $1)) }

            let first = try sleepHold.hold(now: Date())
            try await waitUntil(within: .seconds(2)) { changes.count == 1 }
            let renewed = try sleepHold.hold(now: Date().addingTimeInterval(1))
            try await waitUntil(within: .seconds(2)) { changes.count == 2 }
            try await waitUntil(within: .seconds(4)) { changes.count == 3 }

            #expect(changes.map(\.0) == [.off, .on(until: first), .on(until: renewed)])
            #expect(changes.map(\.1) == [.on(until: first), .on(until: renewed), .ranOut])
        }

        @Test func aWatcherIsToldOfARelease() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            let watch = HoldWatch(sleepHold: sleepHold)
            var changes: [(SleepHold.Status, SleepHold.Status)] = []
            watch.onChange { changes.append(($0, $1)) }

            let end = try sleepHold.hold(now: Date())
            try await waitUntil(within: .seconds(2)) { changes.count == 1 }
            _ = sleepHold.release()
            try await waitUntil(within: .seconds(2)) { changes.count == 2 }

            #expect(changes.last.map { [$0.0, $0.1] } == [.on(until: end), .off])
        }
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
    Issue.record("Timed out after \(limit)")
}
