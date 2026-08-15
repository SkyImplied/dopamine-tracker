import AppKit
import Foundation

@MainActor
final class ApplicationModeController: ObservableObject {
    static let shared = ApplicationModeController()
    static let silentModeKey = "assistant.silentMode"

    @Published var isSilentMode: Bool {
        didSet {
            guard isSilentMode != oldValue else { return }
            UserDefaults.standard.set(isSilentMode, forKey: Self.silentModeKey)
            applyCurrentMode(hideWindows: isSilentMode)
        }
    }
    private var isRequestingMainWindow = false

    private init() {
        isSilentMode = UserDefaults.standard.bool(forKey: Self.silentModeKey)
    }

    func prepareForLaunch() {
        NSApp.setActivationPolicy(isSilentMode ? .accessory : .regular)
    }

    func finishLaunching() {
        deduplicateMainWindows()
        configureMainWindows()
        applyCurrentMode(hideWindows: isSilentMode)
    }

    func showMainWindow() {
        deduplicateMainWindows()
        configureMainWindows()
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            self.mainWindows.first?.makeKeyAndOrderFront(nil)
        }
    }

    func showOrOpenMainWindow(open: () -> Void) {
        if !mainWindows.isEmpty {
            showMainWindow()
            return
        }
        guard !isRequestingMainWindow else { return }
        isRequestingMainWindow = true
        open()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard let self else { return }
            self.isRequestingMainWindow = false
            self.deduplicateMainWindows()
            self.showMainWindow()
        }
    }

    func hideMainWindow() {
        mainWindows.forEach { $0.orderOut(nil) }
    }

    private var mainWindows: [NSWindow] {
        NSApp.windows.filter { $0.title == "iPhone编译助手" }
    }

    private func deduplicateMainWindows() {
        let windows = mainWindows
        guard windows.count > 1 else { return }
        windows.dropFirst().forEach { $0.close() }
    }

    private func configureMainWindows() {
        mainWindows.forEach {
            $0.titleVisibility = .hidden
            $0.titlebarAppearsTransparent = true
            $0.isMovableByWindowBackground = true
        }
    }

    private func applyCurrentMode(hideWindows: Bool) {
        if isSilentMode {
            NSApp.setActivationPolicy(.accessory)
            if hideWindows { DispatchQueue.main.async { [weak self] in self?.hideMainWindow() } }
        } else {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            DispatchQueue.main.async { [weak self] in self?.showMainWindow() }
        }
    }
}
