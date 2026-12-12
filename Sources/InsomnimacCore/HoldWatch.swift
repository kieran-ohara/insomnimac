import Foundation

@MainActor
public final class HoldWatch {
    private static let checkInterval: DispatchTimeInterval = .seconds(1)

    private let sleepHold: SleepHold
    private let check = DispatchSource.makeTimerSource(queue: .main)
    public private(set) var lastSeen: SleepHold.Status
    private var watchers: [@MainActor (SleepHold.Status, SleepHold.Status) -> Void] = []

    public init(sleepHold: SleepHold) {
        self.sleepHold = sleepHold
        lastSeen = sleepHold.status()
        check.schedule(deadline: .now() + Self.checkInterval, repeating: Self.checkInterval)
        check.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.look() }
        }
        check.resume()
    }

    deinit {
        check.cancel()
    }

    public func onChange(_ watcher: @escaping @MainActor (SleepHold.Status, SleepHold.Status) -> Void) {
        watchers.append(watcher)
    }

    private func look() {
        let now = sleepHold.status()
        guard now != lastSeen else {
            return
        }
        let before = lastSeen
        lastSeen = now
        for watcher in watchers {
            watcher(before, now)
        }
    }
}
