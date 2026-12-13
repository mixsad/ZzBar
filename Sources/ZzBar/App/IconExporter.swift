import AppKit
import ZzBarCore

/// 开发期工具：把菜单栏图标渲染成 PNG，方便在 README / 设计评审里比对明暗两种外观。
/// 用法：`ZzBar --export-icons docs/assets`
enum IconExporter {

    static func runIfRequested() -> Bool {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--export-icons"), index + 1 < arguments.count else {
            return false
        }
        let directory = arguments[index + 1]
        do {
            try export(to: directory)
            print("已导出图标预览：\(directory)")
        } catch {
            print("导出失败：\(error.localizedDescription)")
        }
        return true
    }

    static func export(to directory: String) throws {
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)

        let sample = BarSnapshot(
            wifi: WiFiState(
                powerOn: true,
                connected: true,
                ssid: "ZzBar-5G",
                rssi: -52,
                channelNumber: 44,
                bandLabel: "5 GHz",
                transmitRateMbps: 866,
                isAvailable: true
            ),
            volume: VolumeState(
                level: 0.42, isMuted: false, deviceName: "MacBook Pro 扬声器", isAvailable: true),
            battery: BatteryState(
                percent: 78,
                isCharging: false,
                isPluggedIn: false,
                minutesToEmpty: 252,
                cycleCount: 213,
                condition: "Good",
                isAvailable: true
            )
        )

        var charging = sample
        charging.battery.isCharging = true
        charging.battery.isPluggedIn = true
        charging.battery.percent = 63

        var plugged = sample
        plugged.battery.isPluggedIn = true
        plugged.battery.percent = 76

        var low = sample
        low.battery.percent = 15

        var offline = sample
        offline.wifi.connected = false
        offline.wifi.powerOn = false

        var loaded = sample
        loaded.metrics = MetricsState(cpuLoad: 0.48, memoryUsed: 9_920_000_000, memoryTotal: 17_179_869_184)

        // 预览按默认（大号图标）导出，和用户实际看到的一致。
        let plain = BarImageRenderer.Configuration(
            showBatteryNumber: true, showLoadBars: false, cpuLoad: 0, memoryLoad: 0,
            scale: BarImageRenderer.largeScale)
        let withLoad = BarImageRenderer.Configuration(
            showBatteryNumber: true, showLoadBars: true, cpuLoad: 0.48, memoryLoad: 0.62,
            scale: BarImageRenderer.largeScale)

        let variants: [(String, BarSnapshot, BarImageRenderer.Configuration)] = [
            ("idle", sample, plain),
            ("plugged", plugged, plain),
            ("charging", charging, plain),
            ("low", low, plain),
            ("off", offline, plain),
            ("load", loaded, withLoad),
        ]

        for appearanceName in [NSAppearance.Name.darkAqua, NSAppearance.Name.aqua] {
            guard let appearance = NSAppearance(named: appearanceName) else { continue }
            for (name, snapshot, configuration) in variants {
                let image = BarImageRenderer.image(
                    snapshot: snapshot,
                    configuration: configuration,
                    appearance: appearance
                )
                try write(
                    image: image, appearance: appearance,
                    to: "\(directory)/bar-\(name)-\(appearanceName.rawValue).png")
            }
        }

        // 连接耳机的 2.5 s 动画：按设计稿的六个时间点定格，方便逐帧比对。
        let cueTimes: [Double] = [0.04, 0.10, 0.24, 1.20, 2.36, 2.50]
        for appearanceName in [NSAppearance.Name.darkAqua, NSAppearance.Name.aqua] {
            guard let appearance = NSAppearance(named: appearanceName) else { continue }
            for time in cueTimes {
                var configuration = plain
                configuration.headphoneScale = HeadphoneCue.scale(at: time)
                let image = BarImageRenderer.image(
                    snapshot: sample,
                    configuration: configuration,
                    appearance: appearance
                )
                let tag = String(format: "%03d", Int((time * 100).rounded()))
                try write(
                    image: image, appearance: appearance,
                    to: "\(directory)/bar-cue\(tag)-\(appearanceName.rawValue).png")
            }
        }
    }

    private enum ExportError: LocalizedError {
        case bitmap
        case encoding
        var errorDescription: String? { "无法生成位图" }
    }

    private static func write(image: NSImage, appearance: NSAppearance, to path: String) throws {
        let scale: CGFloat = 4
        let stripHeight: CGFloat = 32
        let padding: CGFloat = 10
        let pointWidth = image.size.width + padding * 2

        guard
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(pointWidth * scale),
                pixelsHigh: Int(stripHeight * scale),
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        else { throw ExportError.bitmap }

        rep.size = NSSize(width: pointWidth, height: stripHeight)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        appearance.performAsCurrentDrawingAppearance {
            let background =
                appearance.name == .darkAqua
                ? NSColor(calibratedWhite: 0.11, alpha: 1)
                : NSColor(calibratedWhite: 0.95, alpha: 1)
            background.setFill()
            NSRect(x: 0, y: 0, width: pointWidth, height: stripHeight).fill()
            image.draw(
                in: NSRect(
                    x: padding,
                    y: (stripHeight - image.size.height) / 2,
                    width: image.size.width,
                    height: image.size.height
                )
            )
        }
        NSGraphicsContext.restoreGraphicsState()

        guard let data = rep.representation(using: .png, properties: [:]) else { throw ExportError.encoding }
        try data.write(to: URL(fileURLWithPath: path))
    }
}
