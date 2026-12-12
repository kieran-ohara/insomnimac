import Foundation

@MainActor
public protocol Notifications {
    func post(title: String, body: String)
}

@MainActor
public final class HoldNotifier {
    private let notifications: Notifications

    public init(watch: HoldWatch, notifications: Notifications) {
        self.notifications = notifications
        watch.onChange { [weak self] before, now in
            self?.announce(from: before, to: now)
        }
    }

    private func announce(from before: SleepHold.Status, to now: SleepHold.Status) {
        switch (before, now) {
        case (.on, .on(let end)):
            notifications.post(title: HoldWording.holdRenewed, body: HoldWording.heldUntil(end, now: Date()))
        case (_, .on(let end)):
            notifications.post(title: HoldWording.holdStarted, body: HoldWording.heldUntil(end, now: Date()))
        case (.on, .off):
            notifications.post(title: HoldWording.holdReleased, body: HoldWording.sleepsWhenIdle)
        case (.on, .ranOut):
            notifications.post(title: HoldWording.holdRanOut, body: HoldWording.sleepsWhenIdle)
        default:
            break
        }
    }
}
