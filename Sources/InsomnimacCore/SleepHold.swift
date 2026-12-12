import Foundation
import IOKit.pwr_mgt
import Synchronization

public final class SleepHold: Sendable {
    private struct Held {
        let assertion: IOPMAssertionID
        // For display only: whether the hold is in force comes from the
        // assertion, which power management ends on elapsed time.
        let endsAt: Date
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

    public struct Refused: Error {}

    public func hold(now: Date) throws -> Date {
        let endsAt = now.addingTimeInterval(limit)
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
            let previous = state.held?.assertion
            state.held = Held(assertion: assertion, endsAt: endsAt)
            if let previous {
                // Fails harmlessly when power management has already
                // released it at its timeout.
                IOPMAssertionRelease(previous)
            }
        }
        return endsAt
    }

    public enum Status: Equatable, Sendable {
        case off
        case on(until: Date)
        case ranOut
    }

    public func status() -> Status {
        state.withLock { state in
            guard let held = state.held else {
                return .off
            }
            return Self.exists(held.assertion) ? .on(until: held.endsAt) : .ranOut
        }
    }

    public func release() -> Bool {
        state.withLock { state in
            guard let held = state.held else {
                return false
            }
            let wasInForce = Self.exists(held.assertion)
            IOPMAssertionRelease(held.assertion)
            // Left in place, the declared activity keeps the Mac awake until
            // the display-sleep time runs out.
            IOPMAssertionRelease(state.userActivity)
            state.held = nil
            state.userActivity = 0
            return wasInForce
        }
    }

    private static func exists(_ assertion: IOPMAssertionID) -> Bool {
        IOPMAssertionCopyProperties(assertion) != nil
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
