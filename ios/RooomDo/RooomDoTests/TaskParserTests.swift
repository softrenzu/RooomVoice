import XCTest
@testable import RooomDo

final class TaskParserTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        calendar.locale = Locale(identifier: "ja_JP")
        return calendar
    }

    private var now: Date {
        DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: 2026,
            month: 8,
            day: 25,
            hour: 8,
            minute: 30
        ).date!
    }

    func testParsesTomorrowAtTen() {
        let result = TaskParser().parse("明日の10時に歯医者へ電話", now: now, calendar: calendar)
        XCTAssertEqual(result.title, "歯医者へ電話")
        XCTAssertEqual(calendar.component(.day, from: result.dueDate!), 26)
        XCTAssertEqual(calendar.component(.hour, from: result.dueDate!), 10)
    }

    func testParsesHighPriorityTonight() {
        let result = TaskParser().parse("至急 今夜 請求書を送る", now: now, calendar: calendar)
        XCTAssertEqual(result.title, "請求書を送る")
        XCTAssertEqual(result.priority, .high)
        XCTAssertEqual(calendar.component(.hour, from: result.dueDate!), 20)
    }

    func testTimeOnlyMovesToTomorrowWhenPast() {
        let result = TaskParser().parse("7時にゴミを出す", now: now, calendar: calendar)
        XCTAssertEqual(result.title, "ゴミを出す")
        XCTAssertEqual(calendar.component(.day, from: result.dueDate!), 26)
    }

    func testPlainSpeechRemainsPlainTask() {
        let result = TaskParser().parse("見積書を確認する", now: now, calendar: calendar)
        XCTAssertEqual(result.title, "見積書を確認する")
        XCTAssertNil(result.dueDate)
        XCTAssertEqual(result.priority, .normal)
    }
}
