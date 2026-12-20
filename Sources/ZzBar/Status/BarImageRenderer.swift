import AppKit
import ZzBarCore

/// 把状态画成一枚环形图标：
///
/// ```
///        76            ← 电量数字（顶部缺口）
///     ╭──┴─╮
///    (  ((( )  )      ← 环形电量轨道（左弧 + 右弧）
///     ╰────╯
///     ● ● ● ○         ← 底部四点：音量 0…4 档
/// ```
///
/// 颜色规则（与参考一致）：
/// - 电池供电：白色（跟随菜单栏明暗）轨道 + 白色填充，低电量 ≤20% 转为红色
/// - 充电：绿色按实际电量填充 + 电量数字，不画闪电
/// - 低电量模式：黄色填充
/// - 已插电未充电：同样绿色按实际电量填充
///
/// 右侧可选两根竖条：左 CPU、右内存（面板里可开）。
enum BarImageRenderer {

    static let height: CGFloat = 22
    static let ringWidth: CGFloat = 22
    static let loadWidth: CGFloat = 11

    /// 菜单栏图标相对 22×22 画布的放大倍数。
    ///
    /// macOS 26+ 的菜单栏更高（本机约 33 pt），大号可以放到 1.4 → 30.8 pt，
    /// 留出上下各 1 pt 余量；老系统菜单栏约 24 pt，维持原来的 1.2 → 26.4 pt。
    static var largeScale: CGFloat {
        let barHeight = NSScreen.main.map { $0.frame.maxY - $0.visibleFrame.maxY } ?? 24
        let fit = (barHeight - 2) / height
        return min(1.4, max(1.2, fit))
    }

    /// 整枚图标在画布里向上抬的位移。菜单栏里的系统图标视觉重心偏上，
    /// 画布 22 pt 正中会显得整块往下坠，这里统一上移一点对齐。
    private static let glyphOffsetY: CGFloat = -1.6

    struct Configuration: Equatable {
        var showBatteryNumber: Bool
        var showLoadBars: Bool
        var cpuLoad: Double
        var memoryLoad: Double
        /// 连接耳机动画的进度（0 = 不显示，1 = 完全展开）。
        var headphoneScale: Double = 0
        /// 整体放大倍数：1 = 22 pt 标准大小，大号随菜单栏高度取 1.2...1.4。
        var scale: CGFloat = 1
    }

    // 顶部缺口：给数字让位（300°…420°）
    private static let topGapStart: CGFloat = 300
    private static let topGapEnd: CGFloat = 420
    // 可见轨道：左上缺口端（10 点，300°）为 0%，沿左侧向下绕过底部到右上缺口端
    // （2 点，60°≡420°）为 100%，共 240°。电量百分比按这段可见弧长映射，
    // 填充从左端逆时针推进，角度区间为 [300° - sweep, 300°]。
    private static let trackSweep: CGFloat = 240

    static func image(
        snapshot: BarSnapshot,
        configuration: Configuration,
        appearance: NSAppearance
    ) -> NSImage {
        let width = ringWidth + (configuration.showLoadBars ? loadWidth : 0)
        let scale = max(1, configuration.scale)
        let canvas = NSSize(width: width * scale, height: height * scale)
        let logical = NSRect(x: 0, y: 0, width: width, height: height)

        return NSImage(size: canvas, flipped: true) { _ in
            NSGraphicsContext.saveGraphicsState()
            if let context = NSGraphicsContext.current?.cgContext {
                // 画的时候仍按 22 pt 的逻辑坐标，交给 CG 放大，几何常量不用改。
                context.scaleBy(x: scale, y: scale)
                context.translateBy(x: 0, y: glyphOffsetY)
            }
            appearance.performAsCurrentDrawingAppearance {
                drawRing(snapshot: snapshot, configuration: configuration, in: logical)
                if configuration.showLoadBars {
                    drawLoadBars(configuration: configuration, in: logical)
                }
            }
            NSGraphicsContext.restoreGraphicsState()
            return true
        }
    }

    // MARK: - 环

    private static func drawRing(
        snapshot: BarSnapshot,
        configuration: Configuration,
        in rect: NSRect
    ) {
        let ink = NSColor.labelColor
        let center = CGPoint(x: ringWidth / 2, y: 13.85)
        let radius: CGFloat = 7.0
        let lineWidth: CGFloat = 2.05

        let battery = snapshot.battery
        let charging = battery.isCharging
        let pluggedIn = battery.isPluggedIn
        let low = GlyphSemantics.isLowBattery(battery)
        let lowPower = battery.isLowPowerMode && !charging && !pluggedIn

        let fillColor: NSColor
        if charging || pluggedIn {
            // 插着电就用绿色表示"外接供电"，不再单独画插头。
            fillColor = .systemGreen
        } else if low {
            fillColor = .systemRed
        } else if lowPower {
            fillColor = .systemYellow
        } else {
            fillColor = ink
        }

        // 轨道：整圈，只有顶部为数字留缺口
        strokeArc(
            center: center,
            radius: radius,
            lineWidth: lineWidth,
            from: 0,
            sweep: 360,
            skip: (topGapStart, topGapEnd),
            color: ink.withAlphaComponent(0.3)
        )

        // 电量填充：统一从左上缺口端（0%）出发，沿可见轨道（240°）按电量比例向下/向右推进
        if let percent = battery.percent {
            let amount = max(0, min(1, Double(percent) / 100))
            let sweep = CGFloat(amount) * trackSweep
            strokeArc(
                center: center,
                radius: radius,
                lineWidth: lineWidth,
                from: topGapStart - sweep,
                sweep: sweep,
                skip: (topGapStart, topGapEnd),
                color: fillColor
            )
        } else if charging {
            strokeArc(
                center: center,
                radius: radius,
                lineWidth: lineWidth,
                from: topGapStart - trackSweep,
                sweep: trackSweep,
                skip: (topGapStart, topGapEnd),
                color: fillColor
            )
        }

        // 连接耳机的 2.5 s 动画：耳机升起时 Wi-Fi 让位，收回去时再回来。
        let cue = configuration.headphoneScale
        let wifiOpacity = max(0, 1 - cue * 1.15)
        if wifiOpacity > 0.03 {
            drawWiFi(
                snapshot: snapshot,
                center: CGPoint(x: ringWidth / 2, y: 13.85),
                ink: ink,
                dim: false,
                opacity: wifiOpacity
            )
        }
        if cue > 0.02 {
            drawHeadphones(scale: cue)
        }
        drawVolumeDots(
            level: snapshot.volume.isMuted ? 0 : snapshot.volume.level,
            center: center,
            radius: radius,
            ink: ink
        )

        if configuration.showBatteryNumber, let percent = battery.percent {
            // 充不充电都只看数字：绿环已经表示"接着电源"，不画闪电也不画插头。
            drawNumber(percent, ink: ink, low: low, lowPower: lowPower)
        }
    }

    /// 画一段圆弧，`skip` 指定的角度区间不画（顶部缺口给数字让位）。
    ///
    /// `skip` 可以跨越 360°（wrap-around），例如 (300, 420) 表示 [300, 360]
    /// 与 [0, 60] 两个区间。gap 循环通过 ±360 offset 覆盖所有可能的 skip 位置。
    /// 关键：每个 gap 必须先被裁剪到当前 segment 的范围内，不能让 segment
    /// 起点左侧或终点右侧的 gap 部分也被算进来——否则轨道会被错误地挖掉。
    private static func strokeArc(
        center: CGPoint,
        radius: CGFloat,
        lineWidth: CGFloat,
        from: CGFloat,
        sweep: CGFloat,
        skip: (CGFloat, CGFloat),
        color: NSColor
    ) {
        guard sweep > 0.5 else { return }
        let end = from + sweep
        var segments: [(CGFloat, CGFloat)] = [(from, end)]

        // skip 宽度与枚举所有 wrap 位置
        let skipWidth = skip.1 - skip.0
        for k in -2...2 {
            let gapStart = skip.0 + CGFloat(k) * 360
            let gapEnd = gapStart + skipWidth
            var next: [(CGFloat, CGFloat)] = []
            for segment in segments {
                // gap 先裁剪到 segment 的实际范围内，避免 segment 外侧的
                // gap 也被算进 overlap（旧 bug：gap=-60 误挖轨道的 0→60）
                let trimmedGapStart = max(gapStart, segment.0)
                let trimmedGapEnd = min(gapEnd, segment.1)
                if trimmedGapEnd <= trimmedGapStart {
                    next.append(segment)
                    continue
                }
                if trimmedGapStart > segment.0 {
                    next.append((segment.0, trimmedGapStart))
                }
                if trimmedGapEnd < segment.1 {
                    next.append((trimmedGapEnd, segment.1))
                }
            }
            segments = next
        }

        color.setStroke()
        for segment in segments where segment.1 - segment.0 > 0.4 {
            let path = NSBezierPath()
            path.lineWidth = lineWidth
            path.lineCapStyle = .round
            appendArc(
                to: path,
                center: center,
                radius: radius,
                from: segment.0,
                to: segment.1
            )
            path.stroke()
        }
    }

    /// 角度以 12 点为 0°、顺时针增加；转换为 AppKit 的弧度（y 轴向下）。
    private static func appendArc(
        to path: NSBezierPath,
        center: CGPoint,
        radius: CGFloat,
        from: CGFloat,
        to: CGFloat
    ) {
        let steps = max(2, Int((to - from) / 4))
        for index in 0...steps {
            let angle = from + (to - from) * CGFloat(index) / CGFloat(steps)
            let radians = (angle - 90) * .pi / 180
            let point = CGPoint(
                x: center.x + radius * cos(radians),
                y: center.y + radius * sin(radians)
            )
            if index == 0 { path.move(to: point) } else { path.line(to: point) }
        }
    }

    // MARK: - Wi-Fi / 音量 / 数字

    private static func drawWiFi(
        snapshot: BarSnapshot,
        center: CGPoint,
        ink: NSColor,
        dim: Bool,
        opacity: Double = 1
    ) {
        let alpha: CGFloat = (dim ? 0.45 : 1) * CGFloat(max(0, min(1, opacity)))
        let bars = GlyphSemantics.wifiBars(rssi: snapshot.wifi.rssi, connected: snapshot.wifi.connected)
        let off = !snapshot.wifi.powerOn || !snapshot.wifi.connected

        let radii: [CGFloat] = [4.0, 2.95, 1.75]
        let visible = off ? 0 : max(1, bars)
        if !off {
            ink.withAlphaComponent(alpha).setStroke()
            for index in 0..<visible {
                let path = NSBezierPath()
                path.lineWidth = 1.05
                path.lineCapStyle = .round
                let radius = radii[index]
                let steps = 12
                for step in 0...steps {
                    let angle = 220 + 100 * CGFloat(step) / CGFloat(steps)
                    let radians = angle * .pi / 180
                    let point = CGPoint(
                        x: center.x + radius * cos(radians),
                        y: center.y + radius * sin(radians)
                    )
                    if step == 0 { path.move(to: point) } else { path.line(to: point) }
                }
                path.stroke()
            }
            // 信号发射点
            let dot = NSRect(x: center.x - 1.0, y: center.y - 1.0, width: 2.0, height: 2.0)
            ink.withAlphaComponent(alpha).setFill()
            NSBezierPath(ovalIn: dot).fill()
        } else {
            // 关闭/未连接：一条斜杠
            let path = NSBezierPath()
            path.lineWidth = 1.8
            path.lineCapStyle = .round
            path.move(to: CGPoint(x: center.x - 4.6, y: center.y - 3.6))
            path.line(to: CGPoint(x: center.x + 4.6, y: center.y + 3.6))
            ink.withAlphaComponent(0.55).setStroke()
            path.stroke()
        }
    }

    /// 连接耳机时环内升起的蓝色耳机，缩放跟随 2.5 s 时间轴。
    private static func drawHeadphones(scale: Double) {
        let progress = CGFloat(max(0.18, min(1, scale)))
        let alpha = CGFloat(min(1, max(0.18, scale) * 1.3))
        drawSymbol(
            "headphones",
            at: CGPoint(x: ringWidth / 2, y: 13.7),
            size: 7.2 * progress,
            color: NSColor.systemBlue.withAlphaComponent(alpha)
        )
    }

    private static func drawVolumeDots(level: Double, center: CGPoint, radius: CGFloat, ink: NSColor) {
        let lit = Int((max(0, min(1, level)) * 4).rounded())
        let spacing: CGFloat = 2.05
        let dotRadius: CGFloat = 0.62
        let y = center.y + radius - 3.25
        for index in 0..<4 {
            let x = center.x + (CGFloat(index) - 1.5) * spacing
            let rect = NSRect(
                x: x - dotRadius, y: y - dotRadius, width: dotRadius * 2, height: dotRadius * 2)
            (index < lit ? ink : ink.withAlphaComponent(0.28)).setFill()
            NSBezierPath(ovalIn: rect).fill()
        }
    }

    private static func drawNumber(_ percent: Int, ink: NSColor, low: Bool, lowPower: Bool) {
        let text = "\(max(0, min(100, percent)))"
        let color: NSColor = low ? .systemRed : (lowPower ? .systemYellow : ink)
        // 字号按位数挑：三位数要窄一点才塞得进环的缺口。
        let size: CGFloat = text.count >= 3 ? 6.4 : 7.4
        let font = NSFont.systemFont(ofSize: size, weight: .medium)
        let attributed = NSAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color.withAlphaComponent(0.96), .kern: -0.3]
        )
        let line = CTLineCreateWithAttributedString(attributed)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, nil))

        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        // 翻转上下文里再翻一次，让字形正立、基线精确落在 baseline 上。
        context.translateBy(x: ringWidth / 2 - width / 2, y: 8.8)
        context.scaleBy(x: 1, y: -1)
        context.textPosition = .zero
        CTLineDraw(line, context)
        context.restoreGState()
    }

    private static func drawSymbol(_ name: String, at center: CGPoint, size: CGFloat, color: NSColor) {
        guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) else { return }
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        guard let symbol = base.withSymbolConfiguration(configuration) else { return }
        let symbolSize = symbol.size
        symbol.draw(
            in: NSRect(
                x: center.x - symbolSize.width / 2,
                y: center.y - symbolSize.height / 2,
                width: symbolSize.width,
                height: symbolSize.height
            ))
    }

    // MARK: - CPU / 内存竖条

    private static func drawLoadBars(configuration: Configuration, in rect: NSRect) {
        let ink = NSColor.labelColor
        let values = [configuration.cpuLoad, configuration.memoryLoad]
        let barWidth: CGFloat = 3.1
        let gap: CGFloat = 2.4
        let height: CGFloat = 15
        let top: CGFloat = 3.0
        let x0 = ringWidth + 2.2

        for (index, value) in values.enumerated() {
            let x = x0 + CGFloat(index) * (barWidth + gap)
            let track = NSRect(x: x, y: top, width: barWidth, height: height)
            ink.withAlphaComponent(0.22).setFill()
            NSBezierPath(roundedRect: track, xRadius: barWidth / 2, yRadius: barWidth / 2).fill()

            let fraction = CGFloat(max(0, min(1, value)))
            if fraction > 0.02 {
                let fillHeight = max(barWidth, height * fraction)
                let fill = NSRect(x: x, y: top + height - fillHeight, width: barWidth, height: fillHeight)
                ink.withAlphaComponent(0.92).setFill()
                NSBezierPath(roundedRect: fill, xRadius: barWidth / 2, yRadius: barWidth / 2).fill()
            }
        }
    }
}
