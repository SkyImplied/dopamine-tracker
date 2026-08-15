import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: AssistantViewModel
    @ObservedObject var applicationMode: ApplicationModeController

    var body: some View {
        TabView {
            Form {
                Section("运行方式") {
                    Toggle("静默后台运行", isOn: $applicationMode.isSilentMode)
                    Text("开启后隐藏 Dock 与应用切换器图标，通过菜单栏中的手机图标重新打开窗口。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("自动签名安装") {
                    Toggle("连接 iPhone 后自动执行", isOn: $viewModel.automaticInstallEnabled)
                    Stepper(
                        "频率：\(viewModel.automaticIntervalDescription)",
                        value: $viewModel.automaticIntervalHours,
                        in: 1...168
                    )
                    .disabled(!viewModel.automaticInstallEnabled)
                    Text("自动任务使用主窗口中保存的输入、组件、设备和签名身份。Mac 必须处于登录状态。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("通用", systemImage: "gearshape") }

            Form {
                Section("当前签名身份") {
                    if viewModel.signingIdentities.isEmpty {
                        Label("没有 Apple Development 证书", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    } else {
                        Picker("开发者", selection: $viewModel.selectedIdentityHash) {
                            ForEach(viewModel.signingIdentities, id: \.hash) { identity in
                                Text(identity.displayName).tag(Optional(identity.hash))
                            }
                        }
                    }
                }

                Section("Apple ID 与隐私") {
                    Text("助手不保存 Apple ID 或密码，只使用当前 Mac 上 Xcode 已登录账号创建的证书和描述文件。把 App 发给别人后，对方可以在自己的 Xcode 登录自己的 Apple ID。")
                    Text("IPA 重签仍需要对方本机已有匹配 Bundle ID、iPhone 和所选团队的描述文件。")
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("签名账号", systemImage: "person.badge.key") }
        }
        .frame(width: 540, height: 390)
        .padding(12)
    }
}
