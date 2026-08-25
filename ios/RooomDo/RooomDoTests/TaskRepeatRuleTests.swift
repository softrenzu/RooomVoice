import XCTest
@testable import RooomDo

final class TaskRepeatRuleTests: XCTestCase {
    func testWeeklyRepeatAddsSevenDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let date = DateComponents(calendar: calendar, year: 2026, month: 8, day: 25, hour: 9).date!
        let next = TaskRepeatRule.weekly.nextDate(after: date, calendar: calendar)!
        XCTAssertEqual(calendar.dateComponents([.day], from: date, to: next).day, 7)
    }

    func testNeverHasNoNextDate() {
        XCTAssertNil(TaskRepeatRule.never.nextDate(after: Date()))
    }
}
