import Foundation
import IOKit.pwr_mgt
import Synchronization

public final class SleepHold: Sendable {
    private struct Held {
        var assertion: IOPMAssertionID
        var endsAt: Date
    }

    private struct State {
        var held: Held?
        var userActivity: IOPMAssertionID = 0
    }

    private let limit: TimeInterval
    private let state = Mutex(State())

    public init(limit: TimeInterval) {
        self.limit = limit
    }

    public func hold(now: Date) -> Date {
        let endsAt = now.addingTimeInterval(limit)
        state.withLock { state in
            // An idle-sleep assertion has no effect in dark wake, which is
            // where a Wake-on-LAN packet leaves the Mac; declaring user
            // activity first brings it to full wake.
            IOPMAssertionDeclareUserActivity(
                "insomnimac remote use" as CFString,
                kIOPMUserActiveRemote,
                &state.userActivity
            )
            let previous = state.held?.assertion
            state.held = Held(assertion: takeIdleSleepAssertion(), endsAt: endsAt)
            if let previous {
                // Fails harmlessly when power management has already
                // released it at its timeout.
                IOPMAssertionRelease(previous)
            }
        }
        return endsAt
    }

    private func takeIdleSleepAssertion() -> IOPMAssertionID {
        let properties: [String: Any] = [
            kIOPMAssertionTypeKey: kIOPMAssertPreventUserIdleSystemSleep,
            kIOPMAssertionNameKey: "insomnimac hold",
            kIOPMAssertionTimeoutKey: limit,
            kIOPMAssertionTimeoutActionKey: kIOPMAssertionTimeoutActionRelease,
        ]
        var assertion: IOPMAssertionID = 0
        IOPMAssertionCreateWithProperties(properties as CFDictionary, &assertion)
        return assertion
    }
}
