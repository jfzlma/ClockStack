import Foundation

/// A searchable entry in the time zone picker.
public struct ZoneOption: Identifiable, Hashable {
    public let zoneID: String
    public let city: String
    public let detail: String
    public var id: String { zoneID + "|" + city }
    let haystack: String
    let names: [String]
}

public enum ZoneCatalog {
    /// Cities people look for that are not themselves time zone identifiers.
    private static let extraCities: [(String, String)] = [
        ("San Francisco", "America/Los_Angeles"), ("Seattle", "America/Los_Angeles"),
        ("San Diego", "America/Los_Angeles"), ("Las Vegas", "America/Los_Angeles"),
        ("Austin", "America/Chicago"), ("Dallas", "America/Chicago"), ("Houston", "America/Chicago"),
        ("Boston", "America/New_York"), ("Washington DC", "America/New_York"),
        ("Miami", "America/New_York"), ("Atlanta", "America/New_York"),
        ("Philadelphia", "America/New_York"), ("Montreal", "America/Toronto"),
        ("Ottawa", "America/Toronto"), ("Calgary", "America/Edmonton"),
        ("Rio de Janeiro", "America/Sao_Paulo"), ("Brasilia", "America/Sao_Paulo"),
        ("Delhi", "Asia/Kolkata"), ("New Delhi", "Asia/Kolkata"), ("Mumbai", "Asia/Kolkata"),
        ("Bengaluru", "Asia/Kolkata"), ("Bangalore", "Asia/Kolkata"), ("Chennai", "Asia/Kolkata"),
        ("Hyderabad", "Asia/Kolkata"), ("Pune", "Asia/Kolkata"), ("Kolkata", "Asia/Kolkata"),
        ("Islamabad", "Asia/Karachi"), ("Lahore", "Asia/Karachi"),
        ("Beijing", "Asia/Shanghai"), ("Shenzhen", "Asia/Shanghai"), ("Guangzhou", "Asia/Shanghai"),
        ("Osaka", "Asia/Tokyo"), ("Kyoto", "Asia/Tokyo"), ("Hanoi", "Asia/Ho_Chi_Minh"),
        ("Abu Dhabi", "Asia/Dubai"), ("Doha", "Asia/Qatar"), ("Tel Aviv", "Asia/Jerusalem"),
        ("Kyiv", "Europe/Kiev"), ("Munich", "Europe/Berlin"), ("Frankfurt", "Europe/Berlin"),
        ("Hamburg", "Europe/Berlin"), ("Geneva", "Europe/Zurich"), ("Barcelona", "Europe/Madrid"),
        ("Milan", "Europe/Rome"), ("Edinburgh", "Europe/London"), ("Manchester", "Europe/London"),
        ("Saint Petersburg", "Europe/Moscow"), ("Cape Town", "Africa/Johannesburg"),
        ("Canberra", "Australia/Sydney"), ("Wellington", "Pacific/Auckland"),
    ]

    public static let all: [ZoneOption] = build()

    static func city(from zoneID: String) -> String {
        (zoneID.split(separator: "/").last.map(String.init) ?? zoneID)
            .replacingOccurrences(of: "_", with: " ")
    }

    private static func build() -> [ZoneOption] {
        let now = Date()
        let abbreviations = Dictionary(
            grouping: TimeZone.abbreviationDictionary, by: { $0.value }
        ).mapValues { $0.map(\.key) }

        func option(_ city: String, _ zoneID: String) -> ZoneOption? {
            guard let tz = TimeZone(identifier: zoneID) else { return nil }
            let name = tz.localizedName(for: .generic, locale: Locale(identifier: "en_US")) ?? zoneID
            let gmt = gmtOffset(tz, now)
            let short = abbreviations[zoneID] ?? []
            return ZoneOption(
                zoneID: zoneID, city: city, detail: "\(name) · \(gmt)",
                haystack: fold([city, zoneID.replacingOccurrences(of: "_", with: " "), name, gmt]
                    .joined(separator: " ")),
                names: [fold(city)] + short.map(fold))
        }

        var seen = Set<String>()
        let cities = TimeZone.knownTimeZoneIdentifiers.compactMap { option(city(from: $0), $0) }
            + extraCities.compactMap { option($0.0, $0.1) }
        let sorted = cities.filter { seen.insert($0.city + $0.detail).inserted }
            .sorted { $0.city.localizedCaseInsensitiveCompare($1.city) == .orderedAscending }
        let local = ZoneOption(zoneID: Clock.localZoneID, city: "Local time",
                               detail: "Follows this Mac's time zone",
                               haystack: "local time this mac current", names: ["local time"])
        let utc = ZoneOption(zoneID: "UTC", city: "UTC", detail: "Coordinated Universal Time · GMT",
                             haystack: "utc gmt coordinated universal time", names: ["utc", "gmt"])
        return [local, utc] + sorted.filter { !["UTC", "GMT"].contains($0.zoneID) }
    }

    static func gmtOffset(_ tz: TimeZone, _ date: Date) -> String {
        let minutes = tz.secondsFromGMT(for: date) / 60
        if minutes == 0 { return "GMT" }
        return String(format: "GMT%@%d:%02d", minutes < 0 ? "-" : "+", abs(minutes) / 60, abs(minutes) % 60)
    }

    private static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    }

    /// Every word must match; exact name and abbreviation matches come first, then prefixes.
    public static func search(_ query: String) -> [ZoneOption] {
        let q = fold(query.trimmingCharacters(in: .whitespaces))
        guard !q.isEmpty else { return all }
        let words = q.split(separator: " ")
        func rank(_ o: ZoneOption) -> Int? {
            if o.names.contains(q) { return 0 }
            if o.names.contains(where: { $0.hasPrefix(q) }) { return 1 }
            return words.allSatisfy { o.haystack.contains($0) } ? 2 : nil
        }
        return all.enumerated()
            .compactMap { i, o in rank(o).map { (rank: $0, index: i, option: o) } }
            .sorted { ($0.rank, $0.index) < ($1.rank, $1.index) }
            .map(\.option)
    }
}
