import SwiftUI
import AppKit

/// 设置面板：开机静默启动 + 菜单栏图标模式（随系统/彩色）+ 关于
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var silent = MenuBarManager.shared.isSilentLaunchEnabled()
    @State private var hideDock = MenuBarManager.shared.isHideFromDockEnabled()
    @State private var iconMode = MenuBarManager.shared.menuBarIconMode()
    @State private var immersiveOpacity = Int(MenuBarManager.shared.immersiveDefaultOpacity() * 100)

    private var versionText: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "版本 \(v) (Build \(b))"
    }

    private var appIcon: NSImage {
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: url) { return img }
        return NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("设置").font(.headline)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("关闭")
            }

            Toggle("开机静默启动", isOn: $silent)
                .toggleStyle(.switch)
                .onChange(of: silent) { MenuBarManager.shared.setSilentLaunch($0) }

            Text("开启后登录系统自动启动本程序并常驻菜单栏，登录时默认隐藏主窗口。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Toggle("在程序坞不显示", isOn: $hideDock)
                .toggleStyle(.switch)
                .onChange(of: hideDock) { MenuBarManager.shared.setHideFromDock($0) }

            Text("隐藏程序坞图标，仅在菜单栏显示。单击图标弹菜单，双击打开主界面。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("菜单栏图标")
                    .font(.system(size: 12))
                Spacer()
                Picker("", selection: $iconMode) {
                    Text("随系统").tag("system")
                    Text("彩色").tag("color")
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
                .labelsHidden()
                .onChange(of: iconMode) { MenuBarManager.shared.setMenuBarIconMode($0) }
            }

            Text("「随系统」为剪影时钟，自动跟随系统深浅色外观；「彩色」为品牌蓝手绘时钟轮廓。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("单击图标弹菜单，双击直接打开主界面，右键弹菜单。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            // 沉浸式默认不透明度（20–100%，默认 80，实时持久化）
            HStack {
                Text("沉浸式默认不透明度")
                    .font(.system(size: 12))
                Spacer()
                Slider(value: Binding(
                    get: { Double(immersiveOpacity) },
                    set: { newVal in
                        let p = Int(newVal)
                        guard p != immersiveOpacity else { return }
                        immersiveOpacity = p
                        MenuBarManager.shared.setImmersiveDefaultOpacity(percent: p)
                    }
                ), in: 20...100)
                .frame(width: 130)
                Text("\(immersiveOpacity)%")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .frame(width: 44, alignment: .trailing)
            }

            Divider()

            // 关于
            HStack(spacing: 14) {
                Image(nsImage: appIcon)
                    .resizable()
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text("定时启动器 (AppScheduler)")
                        .font(.system(size: 13, weight: .semibold))
                    Text(versionText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Text("Copyright © 2026 banqiu. Released under the MIT License.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            Spacer()
        }
        .padding(20)
        .frame(width: 380, height: 478)
    }
}
