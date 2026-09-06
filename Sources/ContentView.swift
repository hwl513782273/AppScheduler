import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var store: ScheduleStore
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("定时启动器").font(.headline)
                Spacer()
                Button(action: { showSettings = true }) {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.plain)
                .help("设置")
            }
            .padding(.horizontal, 16).padding(.vertical, 10)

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
                Text("调度由本程序内定时器负责：应用保持打开（或开启「开机自启本程序」）即可到点自动打开目标 App，无需系统后台项审批。两种模式——「每天」按固定时间、「倒计时」从点「开始」起算 N 分钟后打开。重开本程序不会补触发今天已过的规则。")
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
        .frame(minWidth: 723, minHeight: 540)
        .sheet(isPresented: $showSettings) { SettingsView() }
        .onReceive(NotificationCenter.default.publisher(for: .openSettingsFromMenuBar)) { _ in
            showSettings = true
        }
        .onAppear {
            MenuBarManager.shared.attachMainWindow()
            // 默认窗口尺寸 723×540（macOS 12 兼容：用 NSWindow.setContentSize，不用仅 13+ 的 defaultSize）
            DispatchQueue.main.async {
                if let w = NSApp.mainWindow ?? NSApp.windows.first(where: { $0.contentView != nil }) {
                    w.setContentSize(NSSize(width: 723, height: 540))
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
                    if rule.mode == "countdown" {
                        HStack(spacing: 4) {
                            Text("沉浸式").font(.system(size: 12))
                            Toggle("", isOn: Binding(
                                get: { rule.immersive },
                                set: { store.setImmersive(rule, on: $0) }   // 互斥：开启此规则自动关闭其它规则的沉浸式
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
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
                .onChange(of: mode) { newMode in
                    // 切走倒计时模式时若沉浸式开着，同步关闭（fireAt 即将清 0，窗口将无人管理）
                    if rule.mode == "countdown", rule.countdownFireAt > 0 {
                        ImmersiveWindowManager.dismiss()
                    }
                    rule.mode = newMode
                    rule.countdownFireAt = 0   // 切换模式重置倒计时状态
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

    func appIcon(for path: String) -> NSImage {
        NSWorkspace.shared.icon(forFile: path)
    }

    /// 打开沉浸式全屏窗口（仅在倒计时已启动时）。只读 fireAt，与规则解耦，退出不影响倒计时。
    private func openImmersive() {
        guard rule.countdownFireAt > 0 else { return }
        ImmersiveWindowManager.show(appName: rule.appName, appPath: rule.appPath, fireAt: rule.countdownFireAt)
    }
}
