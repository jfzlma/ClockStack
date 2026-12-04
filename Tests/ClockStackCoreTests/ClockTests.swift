import XCTest
@testable import ClockStackCore

final class ClockTests: XCTestCase {
    // 2026-01-15 20:05:09 UTC
    let winter = Date(timeIntervalSince1970: 1_768_507_509)
    let summer = Date(timeIntervalSince1970: 1_768_507_509 + 181 * 86_400)
    let kolkata = TimeZone(identifier: "Asia/Kolkata")!
    let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    let newYork = TimeZone(identifier: "America/New_York")!
    let utc = TimeZone(identifier: "UTC")!

    func testFormats() {
        var p = Preferences.initial
        XCTAssertEqual(ClockFormat.time(winter, zone: newYork, prefs: p), "3:05 PM")
        p.use24Hour = true
        XCTAssertEqual(ClockFormat.time(winter, zone: newYork, prefs: p), "15:05")
        p.showSeconds = true
        XCTAssertEqual(ClockFormat.time(winter, zone: tokyo, prefs: p), "05:05:09")
    }

    func testDaylightSaving() {
        XCTAssertEqual(ClockFormat.time(summer, zone: newYork, prefs: .initial), "4:05 PM")
        XCTAssertEqual(ClockFormat.offset(winter, zone: newYork, local: kolkata), "10h 30m behind")
        XCTAssertEqual(ClockFormat.offset(summer, zone: newYork, local: kolkata), "9h 30m behind")
    }

    func testDayShift() {
        XCTAssertEqual(ClockFormat.dayShift(winter, zone: tokyo, local: utc), 1)
        XCTAssertEqual(ClockFormat.dayShift(winter, zone: newYork, local: tokyo), -1)
        XCTAssertEqual(ClockFormat.dayShift(winter, zone: kolkata, local: tokyo), 0)
        var p = Preferences.initial
        let c = Clock(zoneID: "Asia/Tokyo", label: "T")
        XCTAssertEqual(ClockFormat.barTime(winter, clock: c, prefs: p, local: utc), "5:05 AM +1")
        p.showDayShift = false
        XCTAssertEqual(ClockFormat.barTime(winter, clock: c, prefs: p, local: utc), "5:05 AM")
    }

    func testOffset() {
        XCTAssertEqual(ClockFormat.offset(winter, zone: utc, local: utc), "same time")
        XCTAssertEqual(ClockFormat.offset(winter, zone: kolkata, local: utc), "5h 30m ahead")
    }

    func testTickAlignment() {
        XCTAssertEqual(ClockFormat.delayToNextTick(after: winter, showSeconds: false), 51, accuracy: 0.001)
        XCTAssertEqual(ClockFormat.delayToNextTick(after: winter.addingTimeInterval(0.25), showSeconds: true),
                       0.75, accuracy: 0.001)
    }

    func testSearch() {
        for (q, zone) in [("tokyo", "Asia/Tokyo"), ("mumbai", "Asia/Kolkata"), ("utc", "UTC"),
                          ("sao paulo", "America/Sao_Paulo"), ("san fran", "America/Los_Angeles"),
                          ("local", Clock.localZoneID)] {
            XCTAssertEqual(ZoneCatalog.search(q).first?.zoneID, zone, q)
        }
        for (q, zone) in [("pst", "America/Los_Angeles"), ("ist", "Asia/Kolkata"), ("est", "America/New_York")] {
            XCTAssertTrue(ZoneCatalog.search(q).prefix(20).contains { $0.zoneID == zone }, q)
        }
        XCTAssertTrue(ZoneCatalog.search("zzzz").isEmpty)
    }

    func testCatalogIDsUniqueAndValid() {
        XCTAssertEqual(Set(ZoneCatalog.all.map(\.id)).count, ZoneCatalog.all.count)
        for o in ZoneCatalog.all where o.zoneID != Clock.localZoneID {
            XCTAssertNotNil(TimeZone(identifier: o.zoneID), o.zoneID)
        }
    }

    func testPreferencesWithMissingKeys() throws {
        let p = try JSONDecoder().decode(Preferences.self, from: Data(#"{"clocks":[],"use24Hour":true}"#.utf8))
        XCTAssertTrue(p.use24Hour)
        XCTAssertTrue(p.stacked)
        XCTAssertTrue(p.clocks.isEmpty)
    }

    func testPreferencesRoundTrip() throws {
        let data = try JSONEncoder().encode(Preferences.initial)
        XCTAssertEqual(try JSONDecoder().decode(Preferences.self, from: data), .initial)
    }
}
