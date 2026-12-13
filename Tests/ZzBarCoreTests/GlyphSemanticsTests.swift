import XCTest

@testable import ZzBarCore

final class GlyphSemanticsTests: XCTestCase {

    func testWiFiBarsThresholds() {
        XCTAssertEqual(GlyphSemantics.wifiBars(rssi: -40, connected: true), 3)
        XCTAssertEqual(GlyphSemantics.wifiBars(rssi: -60, connected: true), 3)
        XCTAssertEqual(GlyphSemantics.wifiBars(rssi: -61, connected: true), 2)
        XCTAssertEqual(GlyphSemantics.wifiBars(rssi: -72, connected: true), 2)
        XCTAssertEqual(GlyphSemantics.wifiBars(rssi: -73, connected: true), 1)
        XCTAssertEqual(GlyphSemantics.wifiBars(rssi: -95, connected: true), 1)
        XCTAssertEqual(GlyphSemantics.wifiBars(rssi: -40, connected: false), 0)
        XCTAssertEqual(GlyphSemantics.wifiBars(rssi: nil, connected: true), 0)
    }

    func testWiFiAlphaMonotonic() {
        XCTAssertGreaterThan(GlyphSemantics.wifiAlpha(bars: 3), GlyphSemantics.wifiAlpha(bars: 2))
        XCTAssertGreaterThan(GlyphSemantics.wifiAlpha(bars: 2), GlyphSemantics.wifiAlpha(bars: 1))
        XCTAssertGreaterThan(GlyphSemantics.wifiAlpha(bars: 1), GlyphSemantics.wifiAlpha(bars: 0))
    }

    func testWiFiSymbol() {
        XCTAssertEqual(GlyphSemantics.wifiSymbol(powerOn: false, connected: false), "wifi.slash")
        XCTAssertEqual(GlyphSemantics.wifiSymbol(powerOn: true, connected: false), "wifi.exclamationmark")
        XCTAssertEqual(GlyphSemantics.wifiSymbol(powerOn: true, connected: true), "wifi")
    }

    func testVolumeLevel() {
        XCTAssertEqual(GlyphSemantics.volumeLevel(level: 0.5, muted: true), 0)
        XCTAssertEqual(GlyphSemantics.volumeLevel(level: 0, muted: false), 0)
        XCTAssertEqual(GlyphSemantics.volumeLevel(level: 0.1, muted: false), 1)
        XCTAssertEqual(GlyphSemantics.volumeLevel(level: 0.34, muted: false), 2)
        XCTAssertEqual(GlyphSemantics.volumeLevel(level: 0.8, muted: false), 3)
        XCTAssertEqual(GlyphSemantics.volumeSymbol(level: 0.8, muted: true), "speaker.slash.fill")
    }

    func testBatteryFractionClamps() {
        XCTAssertEqual(GlyphSemantics.batteryFraction(percent: nil), 0)
        XCTAssertEqual(GlyphSemantics.batteryFraction(percent: -5), 0)
        XCTAssertEqual(GlyphSemantics.batteryFraction(percent: 150), 1)
        XCTAssertEqual(GlyphSemantics.batteryFraction(percent: 50), 0.5, accuracy: 0.0001)
    }

    func testBatterySymbolBuckets() {
        XCTAssertEqual(GlyphSemantics.batterySymbol(percent: 5, charging: false), "battery.0")
        XCTAssertEqual(GlyphSemantics.batterySymbol(percent: 30, charging: false), "battery.25")
        XCTAssertEqual(GlyphSemantics.batterySymbol(percent: 55, charging: false), "battery.50")
        XCTAssertEqual(GlyphSemantics.batterySymbol(percent: 80, charging: false), "battery.75")
        XCTAssertEqual(GlyphSemantics.batterySymbol(percent: 99, charging: false), "battery.100")
        XCTAssertEqual(GlyphSemantics.batterySymbol(percent: 99, charging: true), "battery.100.bolt")
    }

    func testLowBattery() {
        var state = BatteryState(percent: 15, isCharging: false)
        XCTAssertTrue(GlyphSemantics.isLowBattery(state))
        state.isCharging = true
        XCTAssertFalse(GlyphSemantics.isLowBattery(state))
        state.percent = 55
        state.isCharging = false
        XCTAssertFalse(GlyphSemantics.isLowBattery(state))
    }
}
