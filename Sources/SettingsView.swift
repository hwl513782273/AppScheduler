import SwiftUI
import AppKit

/// 设置面板：呈现「开机静默启动」开关
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var silent = MenuBarManager.shared.isSilentLaunchEnabled()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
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

            Text("不占用程序坞位置，只在菜单栏显示图标。开启后登录系统自动启动本程序并常驻菜单栏，点击菜单栏图标可唤出窗口。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()
        }
        .padding(20)
        .frame(width: 380, height: 170)
    }
}
