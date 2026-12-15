import Foundation
import Combine

/// 一条定时打开规则
struct Rule: Identifiable {
    var id: String
    var appPath: String
    var appName: String
    var hour: Int
    var minute: Int
    var enabled: Bool
    /// 触发模式："daily" 每天固定时间 / "countdown" 倒计时
    var mode: String
    /// 倒计时总时长（秒）
    var countdownSeconds: Int
    /// 倒计时目标触发时间戳（TimeInterval，since1970）；0 表示未启动
    var countdownFireAt: TimeInterval
    /// 当天已触发日期 "yyyy-MM-dd"；"" 表示今天还没触发过（用于每天模式去重）
    var lastFiredDate: String
    /// 倒计时是否启用沉浸式全屏视图
    var immersive: Bool
    // —— 番茄钟模式 ——
    /// 专注时长（秒，默认 25 分钟）
    var pomodoroFocusSeconds: Int
    /// 休息时长（秒，默认 5 分钟）
    var pomodoroBreakSeconds: Int
    /// 总轮数（默认 4）
    var pomodoroRounds: Int
    /// 当前阶段："" 未启动 / "focus" 专注中 / "break" 休息中
    var pomodoroPhase: String
    /// 当前阶段（1 起）
    var pomodoroRound: Int
    /// 当前阶段结束时间戳；0 表示未启动或已暂停
    var pomodoroFireAt: TimeInterval
    /// 番茄钟是否暂停中（暂停时 fireAt 清 0，剩余秒数存 pomodoroRemaining）
    var pomodoroPaused: Bool
    /// 暂停时记录的当前阶段剩余秒数
    var pomodoroRemaining: Int

    init(appPath: String, appName: String, hour: Int, minute: Int, enabled: Bool = true, mode: String = "daily") {
        self.id = UUID().uuidString
        self.appPath = appPath
        self.appName = appName
        self.hour = hour
        self.minute = minute
        self.enabled = enabled
        self.mode = mode
        self.countdownSeconds = 30 * 60
        self.countdownFireAt = 0
        self.lastFiredDate = ""
        self.immersive = false
        self.pomodoroFocusSeconds = 25 * 60
        self.pomodoroBreakSeconds = 5 * 60
        self.pomodoroRounds = 4
        self.pomodoroPhase = ""
        self.pomodoroRound = 0
        self.pomodoroFireAt = 0
        self.pomodoroPaused = false
        self.pomodoroRemaining = 0
    }
}

extension Rule: Codable {
    private enum C: String, CodingKey {
        case id, appPath, appName, hour, minute, enabled, mode, countdownSeconds, countdownFireAt, lastFiredDate, immersive
        case pomodoroFocusSeconds, pomodoroBreakSeconds, pomodoroRounds, pomodoroPhase, pomodoroRound, pomodoroFireAt
        case pomodoroPaused, pomodoroRemaining
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: C.self)
        id = try c.decode(String.self, forKey: .id)
        appPath = try c.decode(String.self, forKey: .appPath)
        appName = try c.decode(String.self, forKey: .appName)
        hour = try c.decodeIfPresent(Int.self, forKey: .hour) ?? 9
        minute = try c.decodeIfPresent(Int.self, forKey: .minute) ?? 0
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        mode = try c.decodeIfPresent(String.self, forKey: .mode) ?? "daily"
        countdownSeconds = try c.decodeIfPresent(Int.self, forKey: .countdownSeconds) ?? 1800
        countdownFireAt = try c.decodeIfPresent(TimeInterval.self, forKey: .countdownFireAt) ?? 0
        lastFiredDate = try c.decodeIfPresent(String.self, forKey: .lastFiredDate) ?? ""
        immersive = try c.decodeIfPresent(Bool.self, forKey: .immersive) ?? false
        pomodoroFocusSeconds = try c.decodeIfPresent(Int.self, forKey: .pomodoroFocusSeconds) ?? 1500
        pomodoroBreakSeconds = try c.decodeIfPresent(Int.self, forKey: .pomodoroBreakSeconds) ?? 300
        pomodoroRounds = try c.decodeIfPresent(Int.self, forKey: .pomodoroRounds) ?? 4
        pomodoroPhase = try c.decodeIfPresent(String.self, forKey: .pomodoroPhase) ?? ""
        pomodoroRound = try c.decodeIfPresent(Int.self, forKey: .pomodoroRound) ?? 0
        pomodoroFireAt = try c.decodeIfPresent(TimeInterval.self, forKey: .pomodoroFireAt) ?? 0
        pomodoroPaused = try c.decodeIfPresent(Bool.self, forKey: .pomodoroPaused) ?? false
        pomodoroRemaining = try c.decodeIfPresent(Int.self, forKey: .pomodoroRemaining) ?? 0
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: C.self)
        try c.encode(id, forKey: .id)
        try c.encode(appPath, forKey: .appPath)
        try c.encode(appName, forKey: .appName)
        try c.encode(hour, forKey: .hour)
        try c.encode(minute, forKey: .minute)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(mode, forKey: .mode)
        try c.encode(countdownSeconds, forKey: .countdownSeconds)
        try c.encode(countdownFireAt, forKey: .countdownFireAt)
        try c.encode(lastFiredDate, forKey: .lastFiredDate)
        try c.encode(immersive, forKey: .immersive)
        try c.encode(pomodoroFocusSeconds, forKey: .pomodoroFocusSeconds)
        try c.encode(pomodoroBreakSeconds, forKey: .pomodoroBreakSeconds)
        try c.encode(pomodoroRounds, forKey: .pomodoroRounds)
        try c.encode(pomodoroPhase, forKey: .pomodoroPhase)
        try c.encode(pomodoroRound, forKey: .pomodoroRound)
        try c.encode(pomodoroFireAt, forKey: .pomodoroFireAt)
        try c.encode(pomodoroPaused, forKey: .pomodoroPaused)
        try c.encode(pomodoroRemaining, forKey: .pomodoroRemaining)
    }
}

/// 调度核心：规则持久化 + 开机自启（不依赖 launchd 逐条规则）
final class ScheduleStore: ObservableObject {
    static let shared = ScheduleStore()

    static var launchAgentsDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents")
    }
    static var configDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".appscheduler")
    }
    static var configURL: URL { configDir.appendingPathComponent("config.json") }

    static let labelPrefix = "com.banqiu.appscheduler.rule"
    static let loginLabel = "com.banqiu.appscheduler.login"

    @Published var rules: [Rule] = []
    /// 本程序自身 .app 路径（用于开机自启）
    var selfAppPath: String = Bundle.main.bundlePath
    /// 最近一条 open 操作的反馈
    @Published var lastStatus: String = ""

    init() { load() }

    // MARK: - 持久化
    func load() {
        guard let data = try? Data(contentsOf: ScheduleStore.configURL),
              let decoded = try? JSONDecoder().decode([Rule].self, from: data) else {
            rules = []
            return
        }
        rules = decoded
    }

    func save() {
        try? FileManager.default.createDirectory(at: ScheduleStore.configDir,
                                                 withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(rules) {
            try? data.write(to: ScheduleStore.configURL)
        }
    }

    // MARK: - 增删改
    // 触发由应用内定时器（Scheduler）负责。仅开机自启用 launchd（RunAtLoad 打开自身）。
    func add(_ rule: Rule) {
        var r = rule
        let now = Date()
        // 防御：若「每天」模式且今天设定时间已过的，标记今天已触发，避免刚添加就立刻弹出
        if r.mode == "daily", let t = todayTarget(r, now: now), now >= t {
            r.lastFiredDate = dayString(now)
        }
        rules.append(r)
        save()
        setStatus("已添加「\(r.appName)」：\(r.enabled ? "启用，" : "未启用，")\(nextRunText(for: r)) 自动打开")
    }

    func remove(_ rule: Rule) {
        rules.removeAll { $0.id == rule.id }
        save()
        setStatus("已删除「\(rule.appName)」的规则")
    }

    func update(_ rule: Rule) {
        guard let idx = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        var r = rule
        // 修复：每天模式更新时无条件重置当天已触发标记。
        // 不能用「rules[idx].hour != r.hour」判断时间是否变了——RuleRow 持有的是
        // ForEach($store.rules) 的 Binding，改时间时 store.rules[idx] 已被提前回写成新值，
        // 到 update() 执行时比较永远相等，重置永远不会发生（上一版修复失效的根因）。
        // 无条件重置是安全的：触发要求本次运行真正跨过目标时刻（prev < target <= now），
        // 已过去的目标今天不可能再跨过，重置不会导致重复弹窗；今天未来时刻正常触发，明天照常。
        if r.mode == "daily" {
            r.lastFiredDate = ""
        }
        rules[idx] = r
        save()
        setStatus("已更新「\(r.appName)」：\(r.enabled ? "启用，" : "未启用，")\(nextRunText(for: r)) 自动打开")
    }

    // MARK: - 沉浸式互斥
    /// 同一时刻仅允许一条规则开启沉浸式：on=true 时仅该规则置 true、其余全部 false；on=false 时仅该规则置 false。
    func setImmersive(_ rule: Rule, on: Bool) {
        for i in rules.indices {
            rules[i].immersive = (on && rules[i].id == rule.id)
        }
        save()
        if on {
            setStatus("「\(rule.appName)」已启用沉浸式（其他规则自动关闭沉浸式）")
        }
    }

    /// 沉浸式窗口关闭（ESC / × / 到点 / 停止）时同步清空 immersive 标志，
    /// 让主界面开关回到真实的「关」状态——否则开关卡在假"开"，用户再点一次
    /// 实际执行的是"关"，体感即「退出沉浸式后无法再进入」（2026-09-07 修复）。
    /// 整数组赋值走 setter，可靠触发 SwiftUI 重绘（原地改元素偶发不刷新的教训）。
    func clearImmersiveFlags() {
        guard rules.contains(where: { $0.immersive }) else { return }
        var updated = rules
        for i in updated.indices { updated[i].immersive = false }
        rules = updated
        save()
    }

    // MARK: - 番茄钟 暂停/继续/停止
    /// 暂停中→继续（fireAt = now + 剩余秒数）；运行中→暂停（记下剩余秒数，fireAt 清 0 冻结计时）
    func togglePomodoroPause(_ rule: Rule) {
        guard let idx = rules.firstIndex(where: { $0.id == rule.id }),
              rules[idx].pomodoroFireAt > 0 || rules[idx].pomodoroPaused else { return }
        var updated = rules
        if updated[idx].pomodoroPaused {
            updated[idx].pomodoroFireAt = Date().timeIntervalSince1970 + Double(max(0, updated[idx].pomodoroRemaining))
            updated[idx].pomodoroPaused = false
        } else {
            updated[idx].pomodoroRemaining = max(0, Int(updated[idx].pomodoroFireAt - Date().timeIntervalSince1970))
            updated[idx].pomodoroFireAt = 0
            updated[idx].pomodoroPaused = true
        }
        rules = updated   // 整数组赋值：可靠触发 SwiftUI 重绘（原地改元素偶发不刷新的教训）
        save()
        refreshImmersiveIfActive(ruleID: rule.id)
    }

    /// 停止并清空番茄钟运行状态（不打开目标 App）
    func stopPomodoro(_ rule: Rule) {
        guard let idx = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        var updated = rules
        updated[idx].pomodoroPhase = ""
        updated[idx].pomodoroRound = 0
        updated[idx].pomodoroFireAt = 0
        updated[idx].pomodoroPaused = false
        updated[idx].pomodoroRemaining = 0
        rules = updated
        save()
        setStatus("已停止「\(rule.appName)」的番茄钟")
    }

    /// 沉浸式窗口开着且对应规则仍在运行时，原地刷新其内容（暂停切换后同步显示状态）
    func refreshImmersiveIfActive(ruleID: String) {
        guard let r = rules.first(where: { $0.id == ruleID }), r.immersive,
              r.pomodoroFireAt > 0 || r.pomodoroPaused else { return }
        ImmersiveWindowManager.show(for: r)
    }

    // MARK: - 时间计算
    /// 今天的 target 时刻（秒清零）。每天模式用。
    func todayTarget(_ rule: Rule, now: Date) -> Date? {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: now)
        comps.hour = rule.hour
        comps.minute = rule.minute
        comps.second = 0
        return Calendar.current.date(from: comps)
    }

    /// 计算下次/状态文本（每天：今天/明天；倒计时：剩余或「未启动」）
    func nextRunText(for rule: Rule) -> String {
        if rule.mode == "countdown" {
            if rule.countdownFireAt > 0 {
                let rem = max(0, Int(rule.countdownFireAt - Date().timeIntervalSince1970))
                return "倒计时剩余 \(String(format: "%02d:%02d", rem / 60, rem % 60))"
            }
            return "倒计时未启动"
        }
        if rule.mode == "pomodoro" {
            if rule.pomodoroPaused {
                let rem = max(0, rule.pomodoroRemaining)
                let phase = rule.pomodoroPhase == "break" ? "休息" : "专注"
                return "已暂停 · 第\(rule.pomodoroRound)/\(rule.pomodoroRounds)轮 \(phase)剩余 \(String(format: "%02d:%02d", rem / 60, rem % 60))"
            }
            if rule.pomodoroFireAt > 0 {
                let rem = max(0, Int(rule.pomodoroFireAt - Date().timeIntervalSince1970))
                let phase = rule.pomodoroPhase == "break" ? "休息" : "专注"
                return "第\(rule.pomodoroRound)/\(rule.pomodoroRounds)轮 \(phase)剩余 \(String(format: "%02d:%02d", rem / 60, rem % 60))"
            }
            return "番茄钟未启动"
        }
        let now = Date()
        if let t = todayTarget(rule, now: now), t > now {
            return "今天 \(String(format: "%02d:%02d", rule.hour, rule.minute))"
        }
        return "明天 \(String(format: "%02d:%02d", rule.hour, rule.minute))"
    }

    // MARK: - 开机自启（RunAtLoad 打开本程序自身）
    func setLoginItem(enabled: Bool) {
        let url = ScheduleStore.launchAgentsDir
            .appendingPathComponent("\(ScheduleStore.loginLabel).plist")
        if enabled {
            let dict: [String: Any] = [
                "Label": ScheduleStore.loginLabel,
                "ProgramArguments": ["/usr/bin/open", selfAppPath],
                "RunAtLoad": true,
                "ProcessType": "Interactive"
            ]
            if let xml = try? PropertyListSerialization.data(fromPropertyList: dict as CFDictionary,
                                                           format: .xml, options: 0) {
                try? xml.write(to: url)
            }
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
            _ = runLaunchctl(["bootout", "gui/\(getuid())", ScheduleStore.loginLabel])
            _ = runLaunchctl(["bootstrap", "gui/\(getuid())", url.path])
        } else {
            _ = runLaunchctl(["bootout", "gui/\(getuid())", ScheduleStore.loginLabel])
            try? FileManager.default.removeItem(at: url)
        }
    }

    func isLoginItemEnabled() -> Bool {
        FileManager.default.fileExists(atPath:
            ScheduleStore.launchAgentsDir
                .appendingPathComponent("\(ScheduleStore.loginLabel).plist").path)
    }

    // MARK: - 立即打开目标 App（验证路径）
    func openNow(_ rule: Rule) {
        let launcher = launcherScriptPath
        let task = Process()
        if launcher.hasSuffix(".sh") || launcher.contains("/open_app") {
            task.executableURL = URL(fileURLWithPath: launcher)
            task.arguments = [rule.appPath]
        } else {
            task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            task.arguments = [rule.appPath]
        }
        do {
            try task.run()
            task.waitUntilExit()
            setStatus("已尝试打开 \(rule.appName)")
        } catch {
            setStatus("⚠️ 打开失败：\(error.localizedDescription)")
        }
    }

    private var launcherScriptPath: String {
        Bundle.main.path(forResource: "open_app", ofType: "sh")
            ?? Bundle.main.path(forResource: "open_app", ofType: nil)
            ?? "/usr/bin/open"
    }

    // MARK: - launchctl 封装（仅开机自启用）
    @discardableResult
    func runLaunchctl(_ args: [String]) -> Int32 {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        proc.arguments = args
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        try? proc.run()
        proc.waitUntilExit()
        _ = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
        _ = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
        return proc.terminationStatus
    }

    private func dayString(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    private func setStatus(_ text: String) {
        DispatchQueue.main.async { [weak self] in
            self?.lastStatus = text
        }
    }
}
