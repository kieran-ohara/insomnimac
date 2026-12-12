import Foundation
import IOKit.pwr_mgt
import Synchronization

public final class SleepHold: Sendable {
    private struct State {
        var held: IOPMAssertionID?
        var userActivity: IOPMAssertionID = 0
    }

    private let limit: TimeInterval
    private let state = Mutex(State())

    public init(limit: TimeInterval) {
        self.limit = limit
    }

    public struct Refused: Error {}

    public func hold(now: Date) throws -> Date {
        try state.withLock { state in
            // An idle-sleep assertion has no effect in dark wake, which is
            // where a Wake-on-LAN packet leaves the Mac; declaring user
            // activity first brings it to full wake.
            let activity = IOPMAssertionDeclareUserActivity(
                "insomnimac remote use" as CFString,
                kIOPMUserActiveRemote,
                &state.userActivity
            )
            guard activity == kIOReturnSuccess, let assertion = takeIdleSleepAssertion() else {
                throw Refused()
            }
            let previous = state.held
            state.held = assertion
            if let previous {
                // Fails harmlessly when power management has already
                // released it at its timeout.
                IOPMAssertionRelease(previous)
            }
        }
        return now.addingTimeInterval(limit)
    }

    public func release() -> Bool {
        state.withLock { state in
            guard let held = state.held else {
                return false
            }
            // Power management ends the assertion on elapsed time, so whether
            // it still exists, not the wall clock, says if the hold is in force.
            let wasInForce = IOPMAssertionCopyProperties(held) != nil
            IOPMAssertionRelease(held)
            // Left in place, the declared activity keeps the Mac awake until
            // the display-sleep time runs out.
            IOPMAssertionRelease(state.userActivity)
            state.held = nil
            state.userActivity = 0
            return wasInForce
        }
    }

    private func takeIdleSleepAssertion() -> IOPMAssertionID? {
        let properties: [String: Any] = [
            kIOPMAssertionTypeKey: kIOPMAssertPreventUserIdleSystemSleep,
            kIOPMAssertionNameKey: "insomnimac hold",
            kIOPMAssertionTimeoutKey: limit,
            kIOPMAssertionTimeoutActionKey: kIOPMAssertionTimeoutActionRelease,
        ]
        var assertion: IOPMAssertionID = 0
        guard IOPMAssertionCreateWithProperties(properties as CFDictionary, &assertion) == kIOReturnSuccess else {
            return nil
        }
        return assertion
    }
}
