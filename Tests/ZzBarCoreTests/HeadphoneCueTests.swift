import XCTest

@testable import ZzBarCore

final class HeadphoneCueTests: XCTestCase {

    // MARK: - 耳机动画时间轴

    func testCueStartsAtZero() {
        XCTAssertEqual(HeadphoneCue.scale(at: 0), 0)
        XCTAssertEqual(HeadphoneCue.scale(at: -0.5), 0)
        // 设计稿 0.04 s 那一帧耳机已经露出小半个身子。
        let early = HeadphoneCue.scale(at: 0.04)
        XCTAssertGreaterThan(early, 0.2)
        XCTAssertLessThan(early, 0.55)
        XCTAssertGreaterThan(HeadphoneCue.scale(at: 0.10), early)
    }

    func testCueSettlesAndHolds() {
        XCTAssertEqual(HeadphoneCue.scale(at: 0.24), 1, accuracy: 0.05)
        XCTAssertEqual(HeadphoneCue.scale(at: 1.2), 1, accuracy: 0.001)
        XCTAssertEqual(HeadphoneCue.scale(at: 2.36), 1, accuracy: 0.001)
    }

    func testCueRetractsAndEnds() {
        XCTAssertLessThan(HeadphoneCue.scale(at: 2.43), 0.6)
        XCTAssertEqual(HeadphoneCue.scale(at: 2.5), 0, accuracy: 0.001)
        XCTAssertEqual(HeadphoneCue.scale(at: 3.0), 0)
    }

    func testCueIsMonotonicWithinSettle() {
        let samples = stride(from: 0.02, through: 0.24, by: 0.02).map { HeadphoneCue.scale(at: $0) }
        for (lhs, rhs) in zip(samples, samples.dropFirst()) {
            XCTAssertLessThanOrEqual(lhs, rhs + 0.0001)
        }
    }

    func testWifiYieldsToCue() {
        XCTAssertEqual(HeadphoneCue.wifiOpacity(at: 0), 1, accuracy: 0.001)
        XCTAssertLessThan(HeadphoneCue.wifiOpacity(at: 0.24), 0.05)
    }
}
