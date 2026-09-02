import Foundation
import Combine

/// 一条定时打开规则
struct Rule: Identifiable, Codable {
    var id: String
    var appPath: String
    var appName: String
    var hour: Int
    var minute: Int
    var enabled: Bool

    init(appPath: String, appName: String, hour: Int, minute: Int, enabled: Bool = true) {
        self.id = UUID().uuidString
        self.appPath = appPath
        self.appName = appName
        self.hour = hour
        self.minute = minute
        self.enabled = enabled
    }
}

/// 调度核心：规则持久化 + launchd plist 生成/加载/卸载 + 开机自启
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
    /// 最近一条 launchctl / open 操作的反馈
    @Published var lastStatus: String = ""

    init() { load(); reinstallAll() }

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
    // 说明：触发由应用内定时器（Scheduler）负责，不再写 launchd 日历 plist，
    // 避免「后台项目」审批拦截与「只正点触发一次」的坑。开机自启由 login plist 负责。
    func add(_ rule: Rule) {
        rules.append(rule)
        save()
        // 第一次添加：若今天设定时间已过，抑制今天补触发，避免刚添加就立刻弹出
        if rule.enabled { Scheduler.shared.suppressToday(rule) }
        setStatus("已添加「\(rule.appName)」：\(rule.enabled ? "启用，" : "未启用，")\(nextRunText(for: rule)) 自动打开")
    }

    func remove(_ rule: Rule) {
        rules.removeAll { $0.id == rule.id }
        save()
        setStatus("已删除「\(rule.appName)」的规则")
    }

    func update(_ rule: Rule) {
        guard let idx = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        rules[idx] = rule
        save()
        setStatus("已更新「\(rule.appName)」：\(rule.enabled ? "启用，" : "未启用，")\(nextRunText(for: rule)) 自动打开")
    }

    // MARK: - launchd 仅用于「开机自启本程序」（RunAtLoad 打开自身），不用于逐条规则
    func label(for rule: Rule) -> String { "\(ScheduleStore.labelPrefix).\(rule.id)" }

    func plistURL(for rule: Rule) -> URL {
        ScheduleStore.launchAgentsDir.appendingPathComponent("\(label(for: rule)).plist")
    }

    /// 启动时无需重新注册逐条规则（触发交给定时器）；保留为兼容空实现
    func reinstallAll() {}

    /// 返回应用包内辅助脚本路径（open -a 目标 App 用，避免依赖系统 open 行为差异）
    private var launcherScriptPath: String {
        Bundle.main.path(forResource: "open_app", ofType: "sh")
            ?? Bundle.main.path(forResource: "open_app", ofType: nil)
            ?? "/usr/bin/open"
    }

    /// 立即打开一次目标 App（用于测试路径是否正确）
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

    /// 计算下次触发时间文本
    func nextRunText(for rule: Rule) -> String {
        let now = Date()
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: now)
        comps.hour = rule.hour
        comps.minute = rule.minute
        let today = Calendar.current.date(from: comps) ?? now
        if today <= now {
            return "明天 \(String(format: "%02d:%02d", rule.hour, rule.minute))"
        } else {
            return "今天 \(String(format: "%02d:%02d", rule.hour, rule.minute))"
        }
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

    // MARK: - launchctl 封装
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

        // 排空管道避免悬停
        _ = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
        _ = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
        return proc.terminationStatus
    }

    private func setStatus(_ text: String) {
        DispatchQueue.main.async { [weak self] in
            self?.lastStatus = text
        }
    }
}
