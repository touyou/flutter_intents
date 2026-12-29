import Foundation
import Testing
@testable import AppIntentsBridge

@Suite("DartDate Tests")
struct DartDateTests {
    private func seconds(_ text: String) -> TimeInterval? {
        DartDate.parse(text)?.timeIntervalSince1970
    }

    @Test("Reads a UTC time with milliseconds or microseconds")
    func utc() throws {
        #expect(seconds("2026-01-02T03:04:05Z") == 1_767_323_045)
        #expect(abs(try #require(seconds("2026-01-02T03:04:05.250Z")) - 1_767_323_045.25) < 0.001)
        #expect(abs(try #require(seconds("2026-01-02T03:04:05.250500Z")) - 1_767_323_045.2505) < 0.0001)
    }

    @Test("Reads a time with an offset")
    func offset() {
        #expect(seconds("2026-01-02T12:04:05+09:00") == 1_767_323_045)
        #expect(seconds("2026-01-01T22:04:05-05:00") == 1_767_323_045)
    }

    @Test("Reads a time without an offset as local time")
    func local() throws {
        let expected = try #require(
            Calendar(identifier: .gregorian).date(
                from: DateComponents(year: 2026, month: 1, day: 2, hour: 3, minute: 4, second: 5)
            )
        )
        #expect(DartDate.parse("2026-01-02T03:04:05.000") == expected)
        let precise = try #require(DartDate.parse("2026-01-02T03:04:05.250500"))
        #expect(abs(precise.timeIntervalSince(expected) - 0.2505) < 0.0001)
    }

    @Test("Adds the fraction before 1970 too")
    func beforeEpoch() throws {
        #expect(abs(try #require(seconds("1969-12-31T23:59:59.250Z")) + 0.75) < 0.001)
    }

    @Test("Returns nil for anything else")
    func other() {
        #expect(DartDate.parse(nil) == nil)
        #expect(DartDate.parse(1_767_323_045) == nil)
        #expect(DartDate.parse("tomorrow") == nil)
    }
}
