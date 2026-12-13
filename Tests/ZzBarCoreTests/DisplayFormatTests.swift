import XCTest

@testable import ZzBarCore

final class DisplayFormatTests: XCTestCase {

    func testDuration() {
        XCTAssertEqual(DisplayFormat.duration(minutes: 252), "4 小时 12 分")
        XCTAssertEqual(DisplayFormat.duration(minutes: 60), "1 小时")
        XCTAssertEqual(DisplayFormat.duration(minutes: 45), "45 分")
        XCTAssertEqual(DisplayFormat.duration(minutes: 0), "—")
        XCTAssertEqual(DisplayFormat.duration(minutes: nil), "—")
        XCTAssertEqual(DisplayFormat.duration(minutes: -1), "—")
    }

    func testRate() {
        XCTAssertEqual(DisplayFormat.rate(433), "433 Mbps")
        XCTAssertEqual(DisplayFormat.rate(1200), "1.2 Gbps")
        XCTAssertEqual(DisplayFormat.rate(nil), "—")
        XCTAssertEqual(DisplayFormat.rate(0), "—")
    }

    func testPercent() {
        XCTAssertEqual(DisplayFormat.percent(0.424), "42%")
        XCTAssertEqual(DisplayFormat.percent(1), "100%")
        XCTAssertEqual(DisplayFormat.batteryPercent(nil), "—")
        XCTAssertEqual(DisplayFormat.batteryPercent(140), "100%")
    }

    func testConditionLocalization() {
        XCTAssertEqual(DisplayFormat.batteryCondition("Good"), "状况正常")
        XCTAssertEqual(DisplayFormat.batteryCondition("Service Battery"), "建议维修")
        XCTAssertEqual(DisplayFormat.batteryCondition(nil), "—")
    }

    func testRelativeTime() {
        let now = Date()
        XCTAssertEqual(DisplayFormat.relativeTime(since: now, now: now), "刚刚")
        XCTAssertEqual(DisplayFormat.relativeTime(since: now.addingTimeInterval(-30), now: now), "30 秒前")
        XCTAssertEqual(DisplayFormat.relativeTime(since: now.addingTimeInterval(-120), now: now), "2 分钟前")
        XCTAssertEqual(DisplayFormat.relativeTime(since: now.addingTimeInterval(-7200), now: now), "2 小时前")
    }
}
