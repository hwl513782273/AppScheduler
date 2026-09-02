import Foundation
import Combine

/// 应用内定时器调度器：每 20 秒检查启用规则，到 HH:MM（今天已过即补触发）且今日该时间点未触发则打开目标 App。
/// 不依赖 launchd 的 StartCalendarInterval（那只在正点触发一次、晚一秒注册就等到明天，且受后台项审批影响）。
final class Scheduler: ObservableObject {
    static let shared = Scheduler()

    @Published var running = false
    private var timer: Timer?
    /// 触发去重 key："\(rule.id)-\(hour)-\(minute)" -> 已触发的日期(yyyy-MM-dd)
    /// key 带上 hour:minute，改时间后旧时间记录不会锁死新时间的触发。
    private var lastFired: [String: String] = [:]

    func start() {
        guard !running else { return }
        running = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            self?.tick()
        }
        // 立即检查一次（覆盖刚启动/开机自启就到点的场景，并补触发今天已过期的规则）
        tick()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        running = false
    }

    private func tick() {
        let store = ScheduleStore.shared
        let now = Date()
        let today = dayString(now)
        for rule in store.rules where rule.enabled {
            if shouldFire(rule, now: now, today: today) {
                store.openNow(rule)
            }
        }
    }

    /// 是否应在本次 tick 触发。会把 key 写入 lastFired。key 带 hour:minute，
    /// 因此改时间后旧时间记录不会锁死新时间的触发；今天 target 已过即补触发。
    func shouldFire(_ rule: Rule, now: Date, today: String) -> Bool {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: now)
        comps.hour = rule.hour
        comps.minute = rule.minute
        comps.second = 0
        guard let target = cal.date(from: comps) else { return false }
        if now >= target {
            let key = "\(rule.id)-\(rule.hour)-\(rule.minute)"
            if lastFired[key] != today {
                lastFired[key] = today
                return true
            }
        }
        return false
    }

    /// 添加规则时调用：若今天目标时间已过，标记今天已触发，避免「刚添加就立刻弹出」。
    /// 从明天（或下一个设定时间）起才正常触发。
    func suppressToday(_ rule: Rule) {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: Date())
        comps.hour = rule.hour
        comps.minute = rule.minute
        comps.second = 0
        guard let target = cal.date(from: comps) else { return }
        if Date() >= target {
            let key = "\(rule.id)-\(rule.hour)-\(rule.minute)"
            lastFired[key] = dayString(Date())
        }
    }

    /// 给 UI 用：距离下一条规则还有多久
    func secondsToNext() -> Int? {
        let now = Date()
        let cal = Calendar.current
        var best: Int?
        for rule in ScheduleStore.shared.rules where rule.enabled {
            var target = cal.date(from: DateComponents(hour: rule.hour, minute: rule.minute)) ?? now
            if target <= now { target = cal.date(byAdding: .day, value: 1, to: target) ?? target }
            let sec = Int(target.timeIntervalSince(now))
            if best == nil || sec < best! { best = sec }
        }
        return best
    }

    private func dayString(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
}
