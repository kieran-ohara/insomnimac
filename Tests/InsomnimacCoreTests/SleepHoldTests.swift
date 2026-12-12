import Foundation
import InsomnimacCore
import Testing

extension PowerAssertionTests {
    @Suite struct SleepHoldTests {
        @Test func holdKeepsTheMacFromIdleSleepUntilTheLimitAndDeclaresRemoteActivity() throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let now = Date(timeIntervalSince1970: 1_800_000_000)

            let endsAt = try SleepHold(limit: 60).hold(now: now)

            #expect(endsAt == Date(timeIntervalSince1970: 1_800_000_060))
            let held = assertionsHeldByThisProcess()
            let idleSleep = held.filter { $0.type == "PreventUserIdleSystemSleep" }
            #expect(idleSleep.count == 1)
            #expect(idleSleep.first?.timeoutSeconds == 60)
            #expect(idleSleep.first?.timeoutAction == "TimeoutActionRelease")
            #expect(held.contains { $0.type == "UserIsActive" })
        }

        @Test func aSecondHoldMovesTheEndAndReplacesTheAssertion() throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            _ = try sleepHold.hold(now: Date(timeIntervalSince1970: 1_800_000_000))
            let first = assertionsHeldByThisProcess().filter { $0.type == "PreventUserIdleSystemSleep" }

            let endsAt = try sleepHold.hold(now: Date(timeIntervalSince1970: 1_800_000_010))

            #expect(endsAt == Date(timeIntervalSince1970: 1_800_000_070))
            let second = assertionsHeldByThisProcess().filter { $0.type == "PreventUserIdleSystemSleep" }
            #expect(second.count == 1)
            #expect(second.first?.id != first.first?.id)
        }

        @Test func releaseEndsTheHoldAndTheDeclaredActivity() throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            _ = try sleepHold.hold(now: Date(timeIntervalSince1970: 1_800_000_000))

            let wasHeld = sleepHold.release()

            #expect(wasHeld)
            #expect(assertionsHeldByThisProcess().isEmpty)
        }

        @Test func releaseWithNoHoldSaysSo() {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)

            #expect(sleepHold.release() == false)
        }

        @Test func aForgottenHoldEndsByItselfAndReleaseThenFindsNone() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 2)
            _ = try sleepHold.hold(now: Date())

            var idleSleepHeld = true
            for _ in 0..<50 where idleSleepHeld {
                try await Task.sleep(for: .milliseconds(100))
                idleSleepHeld = assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" }
            }
            let wasHeld = sleepHold.release()

            #expect(!idleSleepHeld)
            #expect(!wasHeld)
            #expect(assertionsHeldByThisProcess().isEmpty)
        }

        @Test func aSecondReleaseFindsNoHold() throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            _ = try sleepHold.hold(now: Date(timeIntervalSince1970: 1_800_000_000))
            _ = sleepHold.release()

            #expect(sleepHold.release() == false)
        }
    }
}
