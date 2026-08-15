import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        ApplicationModeController.shared.prepareForLaunch()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        ApplicationModeController.shared.finishLaunching()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main
struct FlyMeAssistantApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = AssistantViewModel()
    @StateObject private var applicationMode = ApplicationModeController.shared

    var body: some Scene {
        WindowGroup("iPhone编译助手", id: "main") {
            ContentView(viewModel: viewModel, applicationMode: applicationMode)
                .frame(minWidth: 1080, minHeight: 720)
        }
        .defaultSize(width: 1240, height: 820)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("选择输入…") {
                    viewModel.chooseInput()
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("刷新设备") {
                    viewModel.refreshEnvironment()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Divider()

                Toggle("静默后台运行", isOn: $applicationMode.isSilentMode)
            }
        }

        MenuBarExtra("iPhone编译助手", systemImage: "iphone.and.arrow.forward") {
            MenuBarStatusView(viewModel: viewModel, applicationMode: applicationMode)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(viewModel: viewModel, applicationMode: applicationMode)
        }
    }
}
