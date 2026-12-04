import Foundation

/// One clock the user has configured.
public struct Clock: Codable, Identifiable, Equatable {
    /// Stored instead of a real identifier for a clock that follows the Mac's own zone.
    public static let localZoneID = "local"

    public var id: UUID
    public var zoneID: String
    public var label: String
    public var showInBar: Bool

    public init(id: UUID = UUID(), zoneID: String, label: String, showInBar: Bool = true) {
        self.id = id
        self.zoneID = zoneID
        self.label = label
        self.showInBar = showInBar
    }

    public var timeZone: TimeZone {
        zoneID == Self.localZoneID ? .current : (TimeZone(identifier: zoneID) ?? .current)
    }
}

/// All user preferences.
public struct Preferences: Codable, Equatable {
    public var clocks: [Clock]
    public var use24Hour = false
    public var showSeconds = false
    public var showLabels = true
    public var showDayShift = true
    /// Name above time in small type. Much narrower than one line, so it fits beside a notch.
    public var stacked = true

    public init(clocks: [Clock]) { self.clocks = clocks }

    /// Tolerates missing keys so settings survive app updates.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        clocks = try c.decode([Clock].self, forKey: .clocks)
        use24Hour = try c.decodeIfPresent(Bool.self, forKey: .use24Hour) ?? false
        showSeconds = try c.decodeIfPresent(Bool.self, forKey: .showSeconds) ?? false
        showLabels = try c.decodeIfPresent(Bool.self, forKey: .showLabels) ?? true
        showDayShift = try c.decodeIfPresent(Bool.self, forKey: .showDayShift) ?? true
        stacked = try c.decodeIfPresent(Bool.self, forKey: .stacked) ?? true
    }

    public static let initial = Preferences(clocks: [
        Clock(zoneID: "America/New_York", label: "New York"),
        Clock(zoneID: "Europe/London", label: "London"),
        Clock(zoneID: "Asia/Tokyo", label: "Tokyo"),
    ])
}

public enum ClockFormat {
    private static var cache: [String: DateFormatter] = [:]

    private static func formatter(_ pattern: String, _ zone: TimeZone) -> DateFormatter {
        let key = pattern + "|" + zone.identifier
        if let cached = cache[key] { return cached }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = pattern
        cache[key] = f
        return f
    }

    public static func time(_ date: Date, zone: TimeZone, prefs: Preferences) -> String {
        let seconds = prefs.showSeconds ? ":ss" : ""
        let pattern = prefs.use24Hour ? "HH:mm\(seconds)" : "h:mm\(seconds) a"
        return formatter(pattern, zone).string(from: date)
    }

    public static func day(_ date: Date, zone: TimeZone) -> String {
        formatter("EEE d MMM", zone).string(from: date)
    }

    /// Calendar-day difference between `zone` and `local`: -1, 0 or +1.
    public static func dayShift(_ date: Date, zone: TimeZone, local: TimeZone = .current) -> Int {
        func dayNumber(_ tz: TimeZone) -> Int {
            let shifted = date.timeIntervalSince1970 + Double(tz.secondsFromGMT(for: date))
            return Int((shifted / 86_400).rounded(.down))
        }
        return dayNumber(zone) - dayNumber(local)
    }

    /// "3h 30m ahead", "5h behind" or "same time", relative to `local`.
    public static func offset(_ date: Date, zone: TimeZone, local: TimeZone = .current) -> String {
        let minutes = (zone.secondsFromGMT(for: date) - local.secondsFromGMT(for: date)) / 60
        if minutes == 0 { return "same time" }
        let h = abs(minutes) / 60, m = abs(minutes) % 60
        let parts = [h > 0 ? "\(h)h" : nil, m > 0 ? "\(m)m" : nil].compactMap { $0 }
        return parts.joined(separator: " ") + (minutes > 0 ? " ahead" : " behind")
    }

    /// Time plus an optional "+1" / "−1" day marker, as shown in the menu bar.
    public static func barTime(_ date: Date, clock: Clock, prefs: Preferences,
                               local: TimeZone = .current) -> String {
        let base = time(date, zone: clock.timeZone, prefs: prefs)
        let shift = dayShift(date, zone: clock.timeZone, local: local)
        guard prefs.showDayShift, shift != 0 else { return base }
        return base + (shift > 0 ? " +\(shift)" : " −\(-shift)")
    }

    /// How long to wait so that the next refresh lands on a second or minute boundary.
    public static func delayToNextTick(after date: Date, showSeconds: Bool) -> TimeInterval {
        let step: TimeInterval = showSeconds ? 1 : 60
        return step - date.timeIntervalSince1970.truncatingRemainder(dividingBy: step)
    }
}
