import Foundation

enum HoldWording {
    static let noHold = "No hold"
    static let released = "Released"
    static let releaseHold = "Release Hold"
    static let holdStarted = "Hold started"
    static let holdRenewed = "Hold renewed"
    static let holdReleased = "Hold released"
    static let holdRanOut = "Hold ran out"
    static let sleepsWhenIdle = "The Mac sleeps when idle"

    static func heldUntil(_ endsAt: Date, now: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: endsAt)
        let day = Calendar.current.isDate(endsAt, inSameDayAs: now) ? "" : " tomorrow"
        return "Held until \(time)\(day)"
    }
}
