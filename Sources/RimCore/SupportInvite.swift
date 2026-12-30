import Foundation

/// When to ask whether someone wants to support Rim: after three months, then every six months.
public enum SupportInvite {
    public static func isDue(firstUse: Date, lastAsked: Date?, now: Date, calendar: Calendar = .current) -> Bool {
        let (start, months) = lastAsked.map { ($0, 6) } ?? (firstUse, 3)
        guard let due = calendar.date(byAdding: .month, value: months, to: start) else { return false }
        return now >= due
    }
}
