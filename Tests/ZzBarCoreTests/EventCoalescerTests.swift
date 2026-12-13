import XCTest

@testable import ZzBarCore

final class EventCoalescerTests: XCTestCase {

    func testLeadingEdgeFiresImmediately() {
        let coalescer = EventCoalescer(interval: 0.2)
        let expectation = expectation(description: "leading")
        let start = Date()
        coalescer.schedule {
            XCTAssertLessThan(Date().timeIntervalSince(start), 0.15)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1)
    }

    func testBurstIsCoalesced() {
        let coalescer = EventCoalescer(interval: 0.1)
        let first = expectation(description: "first")
        let trailing = expectation(description: "trailing")
        var count = 0

        func work() {
            count += 1
            if count == 1 { first.fulfill() }
        }

        coalescer.schedule(work)
        coalescer.schedule(work)
        coalescer.schedule(work)
        coalescer.schedule(work)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            trailing.fulfill()
        }

        wait(for: [first, trailing], timeout: 2)
        XCTAssertEqual(count, 2, "一次前缘 + 一次尾缘")
    }

    func testPauseDropsEvents() {
        let coalescer = EventCoalescer(interval: 0)
        coalescer.setPaused(true)
        let notCalled = expectation(description: "not called")
        notCalled.isInverted = true
        coalescer.schedule { notCalled.fulfill() }
        wait(for: [notCalled], timeout: 0.2)
    }
}
