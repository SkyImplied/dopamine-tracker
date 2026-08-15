import AppKit
import SwiftUI

struct MenuBarStatusView: View {
    @ObservedObject var viewModel: AssistantViewModel
    @ObservedObject var applicationMode: ApplicationModeController
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("显示主窗口") {
            applicationMode.showOrOpenMainWindow {
                openWindow(id: "main")
            }
        }

        Divider()

        Text(viewModel.phase.title)
        Text(viewModel.automationStatus)

        Button("立即签名并安装") {
            viewModel.startInstallation()
        }
        .disabled(!viewModel.canInstall)

        if viewModel.automaticInstallEnabled {
            Button("立即执行自动任务") {
                viewModel.triggerAutomaticInstallNow()
            }
            .disabled(viewModel.phase.isWorking)
        }

        Divider()

        Toggle("静默后台运行", isOn: $applicationMode.isSilentMode)
        Button("偏好设置…") {
            openSettings()
        }
        .keyboardShortcut(",", modifiers: .command)

        Divider()

        Button("退出") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
