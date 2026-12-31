import Foundation

/// When Rim looks for a new version by itself: once a week.
public enum UpdateSchedule {
    static let week: TimeInterval = 7 * 24 * 60 * 60

    public static func isDue(lastCheck: Date, now: Date) -> Bool {
        // A clock that was set back must not stop the checks until it catches up.
        now.timeIntervalSince(lastCheck) >= week || lastCheck > now
    }
}
