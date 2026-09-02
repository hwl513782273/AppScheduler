import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var store: ScheduleStore
    @State private var loginEnabled = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("定时启动器").font(.headline)
                Spacer()
                Toggle("开机自启本程序", isOn: $loginEnabled)
                    .help("登录系统时自动启动本程序（规则仍由系统 launchd 独立触发）")
                    .onChange(of: loginEnabled) { store.setLoginItem(enabled: $0) }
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
                Text("调度由本程序内的定时器负责：应用保持打开（或开启上方「开机自启本程序」）即可每天到点自动打开目标 App，无需系统后台项审批。「立即打开」按钮可验证路径是否正确。")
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
        .frame(minWidth: 560, minHeight: 480)
        .onAppear { loginEnabled = store.isLoginItemEnabled() }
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
    @EnvironmentObject var store: ScheduleStore

    init(rule: Binding<Rule>, onUpdate: @escaping (Rule) -> Void) {
        _rule = rule
        self.onUpdate = onUpdate
        let comps = DateComponents(hour: rule.wrappedValue.hour, minute: rule.wrappedValue.minute)
        _time = State(initialValue: Calendar.current.date(from: comps) ?? Date())
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: appIcon(for: rule.appPath))
                .resizable().frame(width: 28, height: 28).cornerRadius(6)
            // 信息区：弹性占位，把右侧控制区推到固定右边界，使时间列对齐
            VStack(alignment: .leading, spacing: 2) {
                Text(rule.appName).font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Text(rule.appPath).font(.system(size: 10)).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle)
                Text(store.nextRunText(for: rule))
                    .font(.system(size: 10))
                    .foregroundStyle(rule.enabled ? .blue : .secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // 控制区：时间 + 开关 + 按钮 整体固定宽度靠右，时间左边缘对齐到同一列
            HStack(spacing: 12) {
                DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .onChange(of: time) { newDate in
                        let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                        rule.hour = comps.hour ?? 0
                        rule.minute = comps.minute ?? 0
                        onUpdate(rule)
                    }
                Toggle("启用", isOn: Binding(
                    get: { rule.enabled },
                    set: { rule.enabled = $0; onUpdate(rule) }
                ))
                .toggleStyle(.switch)

                Button(action: { store.openNow(rule) }) {
                    Image(systemName: "play.fill")
                        .foregroundStyle(.green)
                }
                .buttonStyle(.plain)
                .help("立即打开一次「\(rule.appName)」测试路径是否正确")

                Button(action: { store.remove(rule) }) {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                .help("删除这条规则")
            }
        }
        .padding(.vertical, 6)
    }

    func appIcon(for path: String) -> NSImage {
        NSWorkspace.shared.icon(forFile: path)
    }
}
