import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var store: ScheduleStore
    @State private var showSettings = false
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0-beta"

    var body: some View {
        VStack(spacing: 0) {
            // 顶部品牌头：左上角图标 + 应用名 + 版本号，右上角操作按钮
            HStack(spacing: 10) {
                if let img = NSImage(named: NSImage.Name("AppIcon")) {
                    Image(nsImage: img)
                        .resizable()
                        .frame(width: 36, height: 36)
                        .cornerRadius(8)
                }
                Text("定时启动器")
                    .font(.title2.bold())
                Text("v\(version)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: { showSettings = true }) {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("设置")
                Button(action: { AppDelegate.showAbout() }) {
                    Image(systemName: "info.circle")
                }
                .buttonStyle(.borderless)
                .help("关于")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            if store.rules.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock.badge.plus").font(.system(size: 38)).foregroundStyle(.secondary)
                    Text("还没有规则，点下方「添加 App」开始").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach($store.rules) { $rule in
                        RuleRow(rule: $rule) { updated in store.update(updated) }
                    }
                }
                .listStyle(.inset)
            }

            if !store.lastStatus.isEmpty {
                HStack {
                    Text(store.lastStatus)
                        .font(.system(size: 11))
                        .foregroundStyle(store.lastStatus.hasPrefix("⚠️") ? .red : .secondary)
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.top, 6)
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Text("调度由本程序内定时器负责：应用保持打开（或开启「开机自启本程序」）即可到点自动打开目标 App，无需系统后台项审批。三种模式——「每天」按固定时间打开；「倒计时」从点「开始」起算 N 分钟后打开；「番茄钟」专注+休息循环，暂停随时继续，全部轮次结束后才打开目标 App。重开本程序不会补触发已过的规则。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)

            HStack {
                Button(action: showAppPicker) { Label("添加 App", systemImage: "plus") }
                Spacer()
                Text("共 \(store.rules.count) 条规则").foregroundStyle(.secondary)
            }
            .padding(12)
        }
        .frame(minWidth: 880, minHeight: 568)
        .sheet(isPresented: $showSettings) { SettingsView() }
        .onReceive(NotificationCenter.default.publisher(for: .openSettingsFromMenuBar)) { _ in
            showSettings = true
        }
        .onAppear {
            MenuBarManager.shared.attachMainWindow()
            // 默认窗口尺寸 880×568（macOS 12 兼容：用 NSWindow.setContentSize，不用仅 13+ 的 defaultSize）
            DispatchQueue.main.async {
                if let w = NSApp.mainWindow ?? NSApp.windows.first(where: { $0.contentView != nil }) {
                    w.setContentSize(NSSize(width: 880, height: 568))
                }
            }
        }
    }

    func showAppPicker() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.message = "选择一个 .app 作为定时打开目标"
        if panel.runModal() == .OK, let url = panel.url {
            let name = (url.lastPathComponent as NSString).deletingPathExtension
            let rule = Rule(appPath: url.path, appName: name, hour: 9, minute: 0)
            store.add(rule)
        }
    }
}

struct RuleRow: View {
    @Binding var rule: Rule
    var onUpdate: (Rule) -> Void
    @State private var time: Date
    @State private var mode: String
    @State private var countdownMin: Int
    @State private var countdownMinText: String   // 倒计时分钟输入框（String 绑定，避免 value:formatter 回车不提交）
    @State private var focusMinText: String       // 番茄钟专注分钟输入
    @State private var breakMinText: String       // 番茄钟休息分钟输入
    @State private var pomodoroRounds: Int        // 番茄钟总轮数
    @State private var tick = 0   // 每秒自增，驱动倒计时文本实时刷新
    @EnvironmentObject var store: ScheduleStore

    /// 倒计时分钟数的输入格式化器（夹取 1–600，整数）
    static let intFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.minimum = 1
        f.maximum = 600
        f.allowsFloats = false
        f.zeroSymbol = "1"
        return f
    }()

    init(rule: Binding<Rule>, onUpdate: @escaping (Rule) -> Void) {
        _rule = rule
        self.onUpdate = onUpdate
        let r = rule.wrappedValue
        let comps = DateComponents(hour: r.hour, minute: r.minute)
        _time = State(initialValue: Calendar.current.date(from: comps) ?? Date())
        _mode = State(initialValue: r.mode)
        _countdownMin = State(initialValue: max(1, r.countdownSeconds / 60))
        _countdownMinText = State(initialValue: String(max(1, r.countdownSeconds / 60)))
        _focusMinText = State(initialValue: String(max(1, r.pomodoroFocusSeconds / 60)))
        _breakMinText = State(initialValue: String(max(1, r.pomodoroBreakSeconds / 60)))
        _pomodoroRounds = State(initialValue: max(1, r.pomodoroRounds))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 顶部行：图标 + 名称/路径 + 右侧开关组（沉浸式仅倒计时、启用常显）
            // 开关提到最上行，避免被底部密集控制区在窄窗口下挤压遮挡
            HStack(spacing: 12) {
                Image(nsImage: appIcon(for: rule.appPath))
                    .resizable().frame(width: 28, height: 28).cornerRadius(6)
                VStack(alignment: .leading, spacing: 2) {
                    Text(rule.appName).font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    Text(rule.appPath).font(.system(size: 10)).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle)
                }
                Spacer()
                HStack(spacing: 14) {
                    if rule.mode == "countdown" || rule.mode == "pomodoro" {
                        HStack(spacing: 4) {
                            Text("沉浸式").font(.system(size: 12))
                        Toggle("", isOn: Binding(
                            get: { rule.immersive },
                            set: {
                                store.setImmersive(rule, on: $0)   // 互斥：开启此规则自动关闭其它规则的沉浸式
                                // 番茄钟运行中（含暂停态）开沉浸式：立即拉起窗口跟随当前阶段
                                if $0, rule.mode == "pomodoro", rule.pomodoroFireAt > 0 || rule.pomodoroPaused { openImmersive() }
                            }
                        ))
                            .toggleStyle(.switch)
                            .labelsHidden()
                        }
                        .help("开启后点「开始」自动进入全屏沉浸式倒计时")
                    }
                    HStack(spacing: 4) {
                        Text("启用").font(.system(size: 12))
                        Toggle("", isOn: Binding(
                            get: { rule.enabled },
                            set: { rule.enabled = $0; onUpdate(rule) }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                    }
                }
            }

            // 底部行：模式 + 时间/分钟 + 开始/停止 + 状态 + 操作按钮
            HStack(spacing: 12) {
                Picker("", selection: $mode) {
                    Text("每天").tag("daily")
                    Text("倒计时").tag("countdown")
                    Text("番茄钟").tag("pomodoro")
                }
                .pickerStyle(.segmented)
                .frame(width: 190)
                .onChange(of: mode) { newMode in
                    // 切走倒计时模式时若沉浸式开着，同步关闭（fireAt 即将清 0，窗口将无人管理）
                    if rule.mode == "countdown", rule.countdownFireAt > 0 {
                        ImmersiveWindowManager.dismiss()
                    }
                    // 切走番茄钟时同理：关沉浸式 + 清阶段状态
                    if rule.mode == "pomodoro", rule.pomodoroFireAt > 0 || rule.pomodoroPaused {
                        ImmersiveWindowManager.dismiss()
                    }
                    rule.mode = newMode
                    rule.countdownFireAt = 0   // 切换模式重置倒计时状态
                    rule.pomodoroPhase = ""
                    rule.pomodoroRound = 0
                    rule.pomodoroFireAt = 0
                    onUpdate(rule)
                }
                if rule.mode == "countdown" {
                    HStack(spacing: 6) {
                        TextField("分", text: $countdownMinText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 56)
                            .help("可输入分钟数（1–600），例如 90")
                            .onChange(of: countdownMinText) { _ in parseCountdownMin() }
                            .onSubmit { parseCountdownMin() }
                        Text("分").font(.system(size: 11)).foregroundStyle(.secondary)
                        Stepper("", value: $countdownMin, in: 1...600)
                            .frame(width: 18)
                    }
                    .frame(width: 132)
                    .onChange(of: countdownMin) { v in
                        let c = min(600, max(1, v))   // 夹取合法范围
                        if c != v { countdownMin = c }
                        countdownMinText = String(c)   // 与输入框双向同步
                        rule.countdownSeconds = c * 60
                        if rule.countdownFireAt > 0 { rule.countdownFireAt = 0 }  // 改时长需重启倒计时
                        onUpdate(rule)
                    }
                    Button(rule.countdownFireAt > 0 ? "停止" : "开始") {
                        if rule.countdownFireAt > 0 {
                            rule.countdownFireAt = 0
                            ImmersiveWindowManager.dismiss()   // 停止倒计时同步关闭沉浸式
                        } else {
                            rule.countdownFireAt = Date().timeIntervalSince1970 + Double(max(1, rule.countdownSeconds))
                            if rule.immersive { openImmersive() }
                        }
                        onUpdate(rule)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .font(.system(size: 13, weight: .medium))
                    .frame(minWidth: 72)
                    Button(action: openImmersive) {
                        Image(systemName: "rectangle.expand.vertical")
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .help("打开沉浸式全屏倒计时（随时可退，倒计时继续）")
                } else if rule.mode == "pomodoro" {
                    // 番茄钟：专注/休息分钟 + 轮数 + 开始/停止
                    HStack(spacing: 6) {
                        TextField("25", text: $focusMinText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 44)
                            .help("专注时长（分钟，1–600）")
                            .onChange(of: focusMinText) { _ in parseFocusMin() }
                            .onSubmit { parseFocusMin() }
                        Text("专注").font(.system(size: 11)).foregroundStyle(.secondary)
                        TextField("5", text: $breakMinText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 44)
                            .help("休息时长（分钟，1–60）")
                            .onChange(of: breakMinText) { _ in parseBreakMin() }
                            .onSubmit { parseBreakMin() }
                        Text("休息").font(.system(size: 11)).foregroundStyle(.secondary)
                        Stepper("\(pomodoroRounds)轮", value: $pomodoroRounds, in: 1...12)
                            .font(.system(size: 11))
                            .frame(width: 74)
                            .help("循环轮数（1–12）")
                            .onChange(of: pomodoroRounds) { v in
                                rule.pomodoroRounds = v
                                if rule.pomodoroFireAt > 0 || rule.pomodoroPaused { resetPomodoro(); ImmersiveWindowManager.dismiss() }   // 改轮数需重启
                                onUpdate(rule)
                            }
                    }
                    // 运行中：暂停/继续 + 停止；未启动：开始
                    if rule.pomodoroFireAt > 0 || rule.pomodoroPaused {
                        Button(rule.pomodoroPaused ? "继续" : "暂停") {
                            store.togglePomodoroPause(rule)   // 内部已含沉浸式窗口原地刷新
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                        .font(.system(size: 13, weight: .medium))
                        .frame(minWidth: 72)
                        Button("停止") {
                            store.stopPomodoro(rule)
                            ImmersiveWindowManager.dismiss()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                        .font(.system(size: 13, weight: .medium))
                        .frame(minWidth: 72)
                        // 独立重进入口：退出沉浸式（ESC/×）后可随时一键回到全屏（计时不中断）
                        Button(action: openImmersive) {
                            Image(systemName: "rectangle.expand.vertical")
                                .foregroundStyle(Color.accentColor)
                        }
                        .buttonStyle(.plain)
                        .help("进入沉浸式番茄钟（随时可退，计时不中断）")
                    } else {
                        Button("开始") {
                            rule.pomodoroPhase = "focus"
                            rule.pomodoroRound = 1
                            rule.pomodoroPaused = false
                            rule.pomodoroRemaining = 0
                            rule.pomodoroFireAt = Date().timeIntervalSince1970 + Double(max(60, rule.pomodoroFocusSeconds))
                            if rule.immersive { openImmersive() }
                            onUpdate(rule)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                        .font(.system(size: 13, weight: .medium))
                        .frame(minWidth: 72)
                    }
                } else {
                    DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .onChange(of: time) { newDate in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                            rule.hour = comps.hour ?? 0
                            rule.minute = comps.minute ?? 0
                            onUpdate(rule)
                        }
                }
                if rule.mode == "countdown" {
                    Text(rule.countdownFireAt > 0 ? countdownText : "倒计时未启动（点「开始」）")
                        .font(.system(size: 10))
                        .foregroundStyle(rule.countdownFireAt > 0 ? .orange : .secondary)
                } else if rule.mode == "pomodoro" {
                    Text(pomodoroStatus)
                        .font(.system(size: 10))
                        .foregroundStyle(pomodoroColor)
                } else {
                    Text(store.nextRunText(for: rule))
                        .font(.system(size: 10))
                        .foregroundStyle(rule.enabled ? .blue : .secondary)
                }
                Spacer()
                Button(action: { store.openNow(rule) }) {
                    Image(systemName: "play.fill")
                        .foregroundStyle(.green)
                }
                .buttonStyle(.plain)
                .help("立即打开一次「\(rule.appName)」测试路径是否正确")
                Button(action: {
                    // 修复：删除倒计时进行中的规则时，同步关闭其沉浸式全屏窗口
                    //（fireAt 随规则删除后，窗口到点不会再被调度器自动关闭）
                    if rule.mode == "countdown", rule.countdownFireAt > 0 {
                        ImmersiveWindowManager.dismiss()
                    }
                    if rule.mode == "pomodoro", rule.pomodoroFireAt > 0 || rule.pomodoroPaused {
                        ImmersiveWindowManager.dismiss()
                    }
                    store.remove(rule)
                }) {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                .help("删除这条规则")
            }
        }
        .padding(.vertical, 8)
        // 每秒自增 tick，驱动界面重绘，使「剩余 mm:ss」实时变化
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in tick += 1 }
    }

    /// 解析倒计时分钟输入框文本：夹取 1–600，写入 rule.countdownSeconds，已启动时重置倒计时
    private func parseCountdownMin() {
        let v = Int(countdownMinText) ?? 1
        let c = min(600, max(1, v))
        if String(c) != countdownMinText { countdownMinText = String(c) }   // 规范化回写（含非法/超范围输入）
        countdownMin = c
        rule.countdownSeconds = c * 60
        if rule.countdownFireAt > 0 { rule.countdownFireAt = 0 }  // 改时长需重启倒计时
        onUpdate(rule)
    }

    var countdownText: String {
        let rem = max(0, Int(rule.countdownFireAt - Date().timeIntervalSince1970))
        return "剩余 \(String(format: "%02d:%02d", rem / 60, rem % 60))"
    }

    var pomodoroText: String {
        let rem = max(0, Int(rule.pomodoroFireAt - Date().timeIntervalSince1970))
        let phase = rule.pomodoroPhase == "break" ? "休息" : "专注"
        return "第\(rule.pomodoroRound)/\(rule.pomodoroRounds)轮 \(phase)剩余 \(String(format: "%02d:%02d", rem / 60, rem % 60))"
    }

    /// 番茄钟状态行文案（含暂停态与未启动）
    var pomodoroStatus: String {
        if rule.pomodoroPaused {
            let rem = max(0, rule.pomodoroRemaining)
            let phase = rule.pomodoroPhase == "break" ? "休息" : "专注"
            return "已暂停 · 第\(rule.pomodoroRound)/\(rule.pomodoroRounds)轮 \(phase)剩余 \(String(format: "%02d:%02d", rem / 60, rem % 60))"
        }
        if rule.pomodoroFireAt > 0 { return pomodoroText }
        return "番茄钟未启动（点「开始」）"
    }

    var pomodoroColor: Color {
        if rule.pomodoroPaused { return .gray }
        if rule.pomodoroFireAt > 0 { return rule.pomodoroPhase == "break" ? .green : .orange }
        return .secondary
    }

    /// 番茄钟专注分钟输入：夹取 1–600，运行中修改则重启
    private func parseFocusMin() {
        let c = min(600, max(1, Int(focusMinText) ?? 25))
        if String(c) != focusMinText { focusMinText = String(c) }
        rule.pomodoroFocusSeconds = c * 60
        if rule.pomodoroFireAt > 0 || rule.pomodoroPaused { resetPomodoro(); ImmersiveWindowManager.dismiss() }
        onUpdate(rule)
    }

    /// 番茄钟休息分钟输入：夹取 1–60，运行中修改则重启
    private func parseBreakMin() {
        let c = min(60, max(1, Int(breakMinText) ?? 5))
        if String(c) != breakMinText { breakMinText = String(c) }
        rule.pomodoroBreakSeconds = c * 60
        if rule.pomodoroFireAt > 0 || rule.pomodoroPaused { resetPomodoro(); ImmersiveWindowManager.dismiss() }
        onUpdate(rule)
    }

    /// 清空番茄钟运行状态（停止/改参数时）
    private func resetPomodoro() {
        rule.pomodoroPhase = ""
        rule.pomodoroRound = 0
        rule.pomodoroFireAt = 0
        rule.pomodoroPaused = false
        rule.pomodoroRemaining = 0
    }

    func appIcon(for path: String) -> NSImage {
        NSWorkspace.shared.icon(forFile: path)
    }

    /// 打开沉浸式全屏窗口（倒计时/番茄钟运行中时，含暂停态）。只读规则快照，退出不影响计时。
    private func openImmersive() {
        guard rule.mode == "countdown" ? rule.countdownFireAt > 0
                                       : (rule.pomodoroFireAt > 0 || rule.pomodoroPaused) else { return }
        ImmersiveWindowManager.show(for: rule)
    }
}
