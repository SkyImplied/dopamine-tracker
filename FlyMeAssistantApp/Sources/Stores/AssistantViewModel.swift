import Foundation

@MainActor
final class AssistantViewModel: ObservableObject {
    private enum Key {
        static let inputKind = "assistant.inputKind"
        static let inputPath = "assistant.inputPath"
        static let composition = "assistant.composition"
        static let scheme = "assistant.scheme"
        static let deviceID = "assistant.deviceID"
        static let identityHash = "assistant.identityHash"
        static let automaticEnabled = "assistant.automaticEnabled"
        static let automaticIntervalHours = "assistant.automaticIntervalHours"
        static let lastAutomaticRun = "assistant.lastAutomaticRun"
    }

    @Published var inputKind: AssistantInputKind = .source {
        didSet {
            guard !isRestoring, inputKind != oldValue else { return }
            defaults.set(inputKind.rawValue, forKey: Key.inputKind)
            inputURL = nil
            sourceProject = nil
            selectedScheme = ""
            defaults.removeObject(forKey: Key.inputPath)
            phase = .idle
            updateAutomationStatus()
        }
    }
    @Published var composition: InstallComposition = .phoneAndWatch {
        didSet {
            guard !isRestoring else { return }
            defaults.set(composition.rawValue, forKey: Key.composition)
        }
    }
    @Published var inputURL: URL?
    @Published var sourceProject: SourceProject?
    @Published var selectedScheme = "" {
        didSet {
            guard !isRestoring else { return }
            defaults.set(selectedScheme, forKey: Key.scheme)
            updateAutomationStatus()
        }
    }
    @Published var devices: [DeviceInfo] = []
    @Published var selectedDeviceID: String? {
        didSet {
            guard !isRestoring else { return }
            persistOptional(selectedDeviceID, key: Key.deviceID)
        }
    }
    @Published var signingIdentities: [SigningIdentity] = []
    @Published var selectedIdentityHash: String? {
        didSet {
            guard !isRestoring else { return }
            persistOptional(selectedIdentityHash, key: Key.identityHash)
            updateAutomationStatus()
        }
    }
    @Published var xcodeVersion = "正在检查 Xcode…"
    @Published var phase: OperationPhase = .idle
    @Published var logText = "欢迎使用 iPhone编译助手。\n请选择 IPA 文件或包含 Xcode 工程的源码文件夹。\n"

    @Published var automaticInstallEnabled = false {
        didSet {
            guard !isRestoring, automaticInstallEnabled != oldValue else { return }
            defaults.set(automaticInstallEnabled, forKey: Key.automaticEnabled)
            nextAutomationAttemptAt = nil
            updateNextAutomaticRun()
            updateAutomationStatus()
            if automaticInstallEnabled {
                appendLog("\n已开启自动签名安装。连接 iPhone 后将按设定周期执行。\n")
                evaluateAutomation(force: true)
            }
        }
    }
    @Published var automaticIntervalHours = 72 {
        didSet {
            guard !isRestoring else { return }
            let bounded = min(max(automaticIntervalHours, 1), 168)
            if bounded != automaticIntervalHours {
                automaticIntervalHours = bounded
                return
            }
            defaults.set(automaticIntervalHours, forKey: Key.automaticIntervalHours)
            updateNextAutomaticRun()
            updateAutomationStatus()
        }
    }
    @Published private(set) var automationStatus = "自动安装未开启"
    @Published private(set) var lastAutomaticRun: Date?
    @Published private(set) var nextAutomaticRun: Date?

    private let defaults: UserDefaults
    private var isRestoring = true
    private var isRefreshing = false
    private var hasStarted = false
    private var automaticCheckInProgress = false
    private var nextAutomationAttemptAt: Date?
    private var automationTimer: Timer?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        inputKind = AssistantInputKind(rawValue: defaults.string(forKey: Key.inputKind) ?? "") ?? .source
        composition = InstallComposition(rawValue: defaults.string(forKey: Key.composition) ?? "") ?? .phoneAndWatch
        selectedScheme = defaults.string(forKey: Key.scheme) ?? ""
        selectedDeviceID = defaults.string(forKey: Key.deviceID)
        selectedIdentityHash = defaults.string(forKey: Key.identityHash)
        automaticInstallEnabled = defaults.bool(forKey: Key.automaticEnabled)
        let storedHours = defaults.integer(forKey: Key.automaticIntervalHours)
        automaticIntervalHours = storedHours == 0 ? 72 : min(max(storedHours, 1), 168)
        let storedRun = defaults.double(forKey: Key.lastAutomaticRun)
        lastAutomaticRun = storedRun > 0 ? Date(timeIntervalSince1970: storedRun) : nil
        isRestoring = false
        updateNextAutomaticRun()
        updateAutomationStatus()
        DispatchQueue.main.async { [weak self] in self?.start() }
    }

    var selectedDevice: DeviceInfo? { devices.first { $0.id == selectedDeviceID } }
    var signingIdentity: SigningIdentity? { signingIdentities.first { $0.hash == selectedIdentityHash } }

    var canInstall: Bool {
        guard inputURL != nil, selectedDevice != nil, signingIdentity != nil, !phase.isWorking else { return false }
        return inputKind == .ipa || (sourceProject != nil && !selectedScheme.isEmpty)
    }

    var inputSummary: String {
        inputURL?.path ?? (inputKind == .ipa ? "尚未选择 IPA" : "尚未选择源代码文件夹")
    }

    var automaticIntervalDescription: String {
        automaticIntervalHours % 24 == 0
            ? "每 \(automaticIntervalHours / 24) 天"
            : "每 \(automaticIntervalHours) 小时"
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        automationTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.evaluateAutomation() }
        }
        if !restorePersistedInput() {
            refreshEnvironment { [weak self] _ in self?.evaluateAutomation() }
        }
    }

    func chooseInput() {
        guard !phase.isWorking, let url = OpenPanelService.chooseInput(kind: inputKind) else { return }
        acceptInput(url)
    }

    func acceptInput(_ url: URL) {
        inputURL = url
        defaults.set(url.path, forKey: Key.inputPath)
        appendLog("\n已选择：\(url.path)\n")
        if inputKind == .source {
            selectedScheme = ""
            inspectSource(url, preferredScheme: nil)
        } else {
            sourceProject = nil
            selectedScheme = ""
            phase = .ready
            updateAutomationStatus()
            evaluateAutomation()
        }
    }

    func refreshEnvironment(quiet: Bool = false, completion: ((Bool) -> Void)? = nil) {
        guard !isRefreshing, !phase.isWorking else {
            completion?(false)
            return
        }
        isRefreshing = true
        if !quiet {
            phase = .inspecting
            appendLog("\n正在检查 Xcode、证书和在线设备…\n")
        }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let version = try EnvironmentService.xcodeVersion()
                let identities = try EnvironmentService.signingIdentities()
                let devices = try EnvironmentService.pairedIPhones()
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.xcodeVersion = version
                    self.signingIdentities = identities
                    self.selectedIdentityHash = identities.contains(where: { $0.hash == self.selectedIdentityHash })
                        ? self.selectedIdentityHash : identities.first?.hash
                    self.devices = devices
                    self.selectedDeviceID = devices.contains(where: { $0.id == self.selectedDeviceID })
                        ? self.selectedDeviceID : devices.first?.id
                    if !quiet {
                        self.phase = self.inputURL == nil ? .idle : .ready
                        self.appendLog("检测到 \(devices.count) 台可连接 iPhone、\(identities.count) 个开发签名身份。\n")
                    }
                    self.isRefreshing = false
                    self.updateAutomationStatus()
                    completion?(true)
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self else { return }
                    if !quiet {
                        self.phase = .failed(error.localizedDescription)
                        self.appendLog("环境检查失败：\(error.localizedDescription)\n")
                    }
                    self.isRefreshing = false
                    if self.automaticInstallEnabled {
                        self.automationStatus = "环境检查失败，5 分钟后重试"
                        self.nextAutomationAttemptAt = Date().addingTimeInterval(300)
                    }
                    completion?(false)
                }
            }
        }
    }

    func startInstallation(isAutomatic: Bool = false) {
        guard canInstall, let inputURL, let device = selectedDevice, let identity = signingIdentity else { return }
        let request = InstallationRequest(
            inputKind: inputKind,
            inputURL: inputURL,
            composition: composition,
            device: device,
            identity: identity,
            sourceProject: sourceProject,
            scheme: inputKind == .source ? selectedScheme : nil
        )
        logText = isAutomatic ? "🤖 自动任务已开始\n" : ""
        phase = inputKind == .source ? .building : .signing
        if isAutomatic { automationStatus = "正在自动签名并安装" }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let message = try InstallationService.perform(
                    request: request,
                    phase: { phase in DispatchQueue.main.async { self?.phase = phase } },
                    log: { text in DispatchQueue.main.async { self?.appendLog(text) } }
                )
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.phase = .success(message)
                    self.appendLog("\n✅ \(message)\n")
                    if self.automaticInstallEnabled { self.recordSuccessfulInstall() }
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.phase = .failed(error.localizedDescription)
                    self.appendLog("\n❌ \(error.localizedDescription)\n")
                    if isAutomatic, self.automaticInstallEnabled {
                        if Self.isSigningConfigurationError(error) {
                            self.automaticInstallEnabled = false
                            self.automationStatus = "自动任务已暂停，请检查 Xcode 账号与签名设置"
                            self.appendLog("自动任务已暂停；修复签名配置后请重新开启。\n")
                        } else {
                            self.automationStatus = "自动任务失败，5 分钟后重试"
                            self.nextAutomationAttemptAt = Date().addingTimeInterval(300)
                        }
                    }
                }
            }
        }
    }

    func triggerAutomaticInstallNow() {
        guard automaticInstallEnabled else { return }
        nextAutomaticRun = Date()
        nextAutomationAttemptAt = nil
        evaluateAutomation(force: true)
    }

    func clearLog() { logText = "" }

    private func restorePersistedInput() -> Bool {
        guard let path = defaults.string(forKey: Key.inputPath),
              FileManager.default.fileExists(atPath: path) else {
            defaults.removeObject(forKey: Key.inputPath)
            updateAutomationStatus()
            return false
        }
        let url = URL(fileURLWithPath: path)
        inputURL = url
        appendLog("已恢复上次输入：\(path)\n")
        if inputKind == .source {
            inspectSource(url, preferredScheme: selectedScheme, refreshAfterInspection: true)
            return true
        }
        phase = .ready
        return false
    }

    private func inspectSource(_ url: URL, preferredScheme: String?, refreshAfterInspection: Bool = false) {
        phase = .inspecting
        sourceProject = nil
        appendLog("正在识别 Xcode 工程与 Scheme…\n")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let project = try SourceProjectService.resolve(in: url)
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.sourceProject = project
                    self.selectedScheme = preferredScheme.flatMap { project.schemes.contains($0) ? $0 : nil }
                        ?? Self.preferredScheme(project.schemes, folderName: url.lastPathComponent)
                    self.phase = .ready
                    self.appendLog("已识别 \(project.displayName)，共 \(project.schemes.count) 个 Scheme。\n")
                    self.updateAutomationStatus()
                    if refreshAfterInspection {
                        self.refreshEnvironment { [weak self] _ in self?.evaluateAutomation() }
                    } else {
                        self.evaluateAutomation()
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.phase = .failed(error.localizedDescription)
                    self.appendLog("识别失败：\(error.localizedDescription)\n")
                    self.updateAutomationStatus()
                    if refreshAfterInspection { self.refreshEnvironment() }
                }
            }
        }
    }

    private func evaluateAutomation(force: Bool = false) {
        guard automaticInstallEnabled else { automationStatus = "自动安装未开启"; return }
        guard !automaticCheckInProgress, !phase.isWorking, !isRefreshing else { return }
        guard let inputURL, FileManager.default.fileExists(atPath: inputURL.path) else {
            automationStatus = "请选择并保留一个输入文件"; return
        }
        if inputKind == .source, sourceProject == nil || selectedScheme.isEmpty {
            automationStatus = "等待识别源码工程"; return
        }
        if !force, let nextAutomaticRun, nextAutomaticRun > Date() { updateAutomationStatus(); return }
        if !force, let nextAutomationAttemptAt, nextAutomationAttemptAt > Date() { return }

        automaticCheckInProgress = true
        automationStatus = "正在检查 iPhone 连接"
        refreshEnvironment(quiet: true) { [weak self] success in
            guard let self else { return }
            self.automaticCheckInProgress = false
            guard success else { return }
            guard self.selectedDevice != nil else {
                self.automationStatus = "等待 iPhone 连接"
                self.nextAutomationAttemptAt = Date().addingTimeInterval(60)
                return
            }
            guard self.signingIdentity != nil else {
                self.automationStatus = "没有可用的开发签名身份"
                self.nextAutomationAttemptAt = Date().addingTimeInterval(300)
                return
            }
            guard self.canInstall else {
                self.automationStatus = "自动配置尚未准备完成"
                self.nextAutomationAttemptAt = Date().addingTimeInterval(60)
                return
            }
            self.startInstallation(isAutomatic: true)
        }
    }

    private func recordSuccessfulInstall() {
        let now = Date()
        lastAutomaticRun = now
        defaults.set(now.timeIntervalSince1970, forKey: Key.lastAutomaticRun)
        nextAutomationAttemptAt = nil
        updateNextAutomaticRun()
        updateAutomationStatus()
    }

    private func updateNextAutomaticRun() {
        guard automaticInstallEnabled else { nextAutomaticRun = nil; return }
        nextAutomaticRun = lastAutomaticRun?.addingTimeInterval(Double(automaticIntervalHours) * 3600) ?? Date()
    }

    private func updateAutomationStatus() {
        guard automaticInstallEnabled else { automationStatus = "自动安装未开启"; return }
        guard inputURL != nil else { automationStatus = "请选择要自动安装的输入文件"; return }
        if let nextAutomaticRun, nextAutomaticRun > Date() {
            automationStatus = "已启用 · \(automaticIntervalDescription)"
        } else {
            automationStatus = devices.isEmpty ? "等待 iPhone 连接" : "等待执行自动任务"
        }
    }

    private func persistOptional(_ value: String?, key: String) {
        if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
    }

    private func appendLog(_ text: String) {
        logText.append(text)
        if logText.count > 300_000 { logText.removeFirst(logText.count - 250_000) }
    }

    private static func preferredScheme(_ schemes: [String], folderName: String) -> String {
        let normalizedFolder = folderName.lowercased()
        if let exact = schemes.first(where: { $0.lowercased() == normalizedFolder }) { return exact }
        if let appLike = schemes.first(where: {
            !$0.localizedCaseInsensitiveContains("watch") && !$0.localizedCaseInsensitiveContains("test")
        }) { return appLike }
        return schemes.first ?? ""
    }

    private static func isSigningConfigurationError(_ error: Error) -> Bool {
        let message = error.localizedDescription.lowercased()
        return [
            "no account for team",
            "no profiles for",
            "provisioning profile",
            "provisioningprofile",
            "signing certificate",
            "requires a development team",
            "valid credentials"
        ].contains { message.contains($0) }
    }
}
