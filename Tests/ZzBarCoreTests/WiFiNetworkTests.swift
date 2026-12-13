import XCTest

@testable import ZzBarCore

final class WiFiNetworkTests: XCTestCase {

    func testSignalBarsFollowRSSIThresholds() {
        XCTAssertEqual(WiFiNetworkInfo(ssid: "a", rssi: -40, isOpen: false).signalBars, 4)
        XCTAssertEqual(WiFiNetworkInfo(ssid: "a", rssi: -58, isOpen: false).signalBars, 4)
        XCTAssertEqual(WiFiNetworkInfo(ssid: "a", rssi: -60, isOpen: false).signalBars, 3)
        XCTAssertEqual(WiFiNetworkInfo(ssid: "a", rssi: -70, isOpen: false).signalBars, 2)
        XCTAssertEqual(WiFiNetworkInfo(ssid: "a", rssi: -85, isOpen: false).signalBars, 1)
    }

    func testConsolidateKeepsStrongestAPPerSSID() {
        let networks = [
            WiFiNetworkInfo(ssid: "Home", rssi: -70, isOpen: false),
            WiFiNetworkInfo(ssid: "Home", rssi: -45, isOpen: false),
            WiFiNetworkInfo(ssid: "Cafe", rssi: -60, isOpen: true),
        ]
        let result = WiFiNetworkInfo.consolidate(networks)
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result.first?.ssid, "Home")
        XCTAssertEqual(result.first?.rssi, -45)
    }

    func testConsolidateKeepsPersonalHotspotFlag() {
        let networks = [
            WiFiNetworkInfo(
                ssid: "Air", rssi: -60, isOpen: false, isPersonalHotspot: true, bandLabel: "5G"),
            WiFiNetworkInfo(
                ssid: "Air", rssi: -48, isOpen: false, isPersonalHotspot: true, bandLabel: "5G"),
        ]
        let result = WiFiNetworkInfo.consolidate(networks)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.rssi, -48)
        XCTAssertTrue(result.first?.isPersonalHotspot == true)
        XCTAssertEqual(result.first?.bandLabel, "5G")
    }

    func testConsolidateSortsBySignalThenName() {
        let networks = [
            WiFiNetworkInfo(ssid: "B", rssi: -70, isOpen: true),
            WiFiNetworkInfo(ssid: "A", rssi: -70, isOpen: true),
            WiFiNetworkInfo(ssid: "Strong", rssi: -50, isOpen: false),
        ]
        let result = WiFiNetworkInfo.consolidate(networks)
        XCTAssertEqual(result.map(\.ssid), ["Strong", "A", "B"])
    }
}
