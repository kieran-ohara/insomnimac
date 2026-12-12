import Foundation
import InsomnimacCore
import Testing

extension PowerAssertionTests {
    @Suite struct SleepHoldTests {
        @Test func holdKeepsTheMacFromIdleSleepUntilTheLimitAndDeclaresRemoteActivity() {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let now = Date(timeIntervalSince1970: 1_800_000_000)

            let endsAt = SleepHold(limit: 60).hold(now: now)

            #expect(endsAt == Date(timeIntervalSince1970: 1_800_000_060))
            let held = assertionsHeldByThisProcess()
            let idleSleep = held.filter { $0.type == "PreventUserIdleSystemSleep" }
            #expect(idleSleep.count == 1)
            #expect(idleSleep.first?.timeoutSeconds == 60)
            #expect(idleSleep.first?.timeoutAction == "TimeoutActionRelease")
            #expect(held.contains { $0.type == "UserIsActive" })
        }

        @Test func aSecondHoldMovesTheEndAndReplacesTheAssertion() {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let sleepHold = SleepHold(limit: 60)
            _ = sleepHold.hold(now: Date(timeIntervalSince1970: 1_800_000_000))
            let first = assertionsHeldByThisProcess().filter { $0.type == "PreventUserIdleSystemSleep" }

            let endsAt = sleepHold.hold(now: Date(timeIntervalSince1970: 1_800_000_010))

            #expect(endsAt == Date(timeIntervalSince1970: 1_800_000_070))
            let second = assertionsHeldByThisProcess().filter { $0.type == "PreventUserIdleSystemSleep" }
            #expect(second.count == 1)
            #expect(second.first?.id != first.first?.id)
        }
    }
}
