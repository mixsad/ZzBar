import Foundation

/// 连接耳机时菜单栏图标里那段 2.5 秒蓝色动画的时间轴。
///
/// 与设计稿一致：0.24 s 内放大到位 → 保持到 2.36 s → 0.14 s 内收回 → 2.5 s 结束。
public enum HeadphoneCue {

    public static let duration: Double = 2.5
    public static let settle: Double = 0.24
    public static let holdUntil: Double = 2.36

    /// 某一时刻耳机图形的缩放（0 表示不显示）。
    public static func scale(at elapsed: Double) -> Double {
        guard elapsed > 0, elapsed < duration else { return 0 }
        if elapsed < settle {
            let t = elapsed / settle
            // easeOutCubic：先快后慢地"弹"出来，和参考的 0.04 / 0.10 / 0.24 三帧对得上。
            let eased = 1 - pow(1 - t, 3)
            return min(1, eased * 1.04)
        }
        if elapsed < holdUntil { return 1 }
        let t = (elapsed - holdUntil) / (duration - holdUntil)
        return max(0, 1 - t)
    }

    /// Wi-Fi 的透明度：耳机出来时让位，收回去时回来。
    public static func wifiOpacity(at elapsed: Double) -> Double {
        1 - scale(at: elapsed)
    }
}
