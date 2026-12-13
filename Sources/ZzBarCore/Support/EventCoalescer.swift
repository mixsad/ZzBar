import Foundation

/// 把短时间内的密集事件合并成一次刷新。
///
/// 设计目的：CoreWLAN 的 linkQuality 事件可能在信号抖动时成串触发，
/// 每次都会重绘状态栏图标。用「前缘立即 + 尾缘合并」既保证响应速度，
/// 又把重绘次数压到 `1/interval` 的上限。
public final class EventCoalescer {

    private let interval: TimeInterval
    private let queue: DispatchQueue
    private var pending: DispatchWorkItem?
    private var lastFire: Date = .distantPast
    private var isPaused = false

    public init(interval: TimeInterval = 0.4, queue: DispatchQueue = .main) {
        self.interval = max(0, interval)
        self.queue = queue
    }

    /// 请求一次执行。若距上次执行已超过 interval，则立即执行；否则在剩余时间后补一次。
    public func schedule(_ block: @escaping () -> Void) {
        guard !isPaused else { return }
        queue.async { [weak self] in
            guard let self else { return }
            let now = Date()
            let elapsed = now.timeIntervalSince(self.lastFire)
            if elapsed >= self.interval {
                self.pending?.cancel()
                self.pending = nil
                self.lastFire = now
                block()
            } else {
                let delay = self.interval - elapsed
                self.pending?.cancel()
                let work = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    self.pending = nil
                    self.lastFire = Date()
                    block()
                }
                self.pending = work
                self.queue.asyncAfter(deadline: .now() + delay, execute: work)
            }
        }
    }

    /// 立即兑现尚未执行的尾缘任务。
    public func flush() {
        queue.async { [weak self] in
            guard let self, let work = self.pending else { return }
            self.pending = nil
            self.lastFire = Date()
            work.perform()
        }
    }

    /// 窗口隐藏 / 系统睡眠时暂停，避免后台空转。
    public func setPaused(_ paused: Bool) {
        isPaused = paused
        if paused {
            pending?.cancel()
            pending = nil
        }
    }

    public func cancel() {
        pending?.cancel()
        pending = nil
    }
}
