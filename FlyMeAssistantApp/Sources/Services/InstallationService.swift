import Foundation

enum InstallationService {
    static func perform(
        request: InstallationRequest,
        phase: @escaping (OperationPhase) -> Void,
        log: @escaping (String) -> Void
    ) throws -> String {
        switch request.inputKind {
        case .source:
            return try installFromSource(request: request, phase: phase, log: log)
        case .ipa:
            return try installFromIPA(request: request, phase: phase, log: log)
        }
    }

    private static func installFromSource(
        request: InstallationRequest,
        phase: @escaping (OperationPhase) -> Void,
        log: @escaping (String) -> Void
    ) throws -> String {
        guard let project = request.sourceProject,
              let scheme = request.scheme,
              !scheme.isEmpty else {
            throw AssistantError("请选择有效的 Xcode 工程和 Scheme。")
        }

        phase(.building)
        try ProvisioningProfileService.quarantineXcodeBackupProfiles(log: log)
        let temporary = try TemporaryDirectory(prefix: "FlyMeAssistantSource")
        let derivedData = temporary.url.appendingPathComponent("DerivedData", isDirectory: true)
        try FileManager.default.createDirectory(at: derivedData, withIntermediateDirectories: true)

        var arguments = SourceProjectService.xcodeArguments(for: project)
        arguments += [
            "-scheme", scheme,
            "-configuration", "Debug",
            "-destination", "platform=iOS,id=\(request.device.udid)",
            "-destination-timeout", "30",
            "-derivedDataPath", derivedData.path,
            "-allowProvisioningUpdates",
            "-allowProvisioningDeviceRegistration",
            "-quiet"
        ]
        log("使用 Xcode 工程配置的开发团队进行自动签名。\n")
        arguments.append("build")
        log("开始构建 Scheme：\(scheme)\n")
        try ProcessRunner.run("/usr/bin/xcodebuild", arguments: arguments, stream: log)

        guard let builtApp = findBuiltIPhoneApp(in: derivedData) else {
            throw AssistantError("构建成功，但没有找到 iPhone .app。请确认选择的是 iOS App Scheme。")
        }
        let staging = temporary.url.appendingPathComponent("Staging", isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        let stagedApp = staging.appendingPathComponent(builtApp.lastPathComponent, isDirectory: true)
        try FileManager.default.copyItem(at: builtApp, to: stagedApp)

        switch request.composition {
        case .phoneOnly:
            phase(.signing)
            try SigningService.preparePhoneOnlyApp(
                at: stagedApp,
                identity: request.identity,
                log: log
            )
        case .phoneAndWatch:
            guard SigningService.hasWatchApp(in: stagedApp) else {
                throw AssistantError("所选 Scheme 的产物不包含 Watch App。请改选“仅 iPhone”或选择包含 Watch target 的 App Scheme。")
            }
        }

        phase(.installing)
        try install(stagedApp, on: request.device, log: log)
        return "已从源码构建并安装到 \(request.device.name)"
    }

    private static func installFromIPA(
        request: InstallationRequest,
        phase: @escaping (OperationPhase) -> Void,
        log: @escaping (String) -> Void
    ) throws -> String {
        phase(.signing)
        let temporary = try TemporaryDirectory(prefix: "FlyMeAssistantIPA")
        let result = try SigningService.resignIPA(
            ipaURL: request.inputURL,
            composition: request.composition,
            device: request.device,
            identity: request.identity,
            workingDirectory: temporary.url,
            log: log
        )

        phase(.installing)
        try install(result.appURL, on: request.device, log: log)
        return "安装完成；签名后的 IPA 已保存到 \(result.signedIPAURL.path)"
    }

    private static func install(
        _ appURL: URL,
        on device: DeviceInfo,
        log: @escaping (String) -> Void
    ) throws {
        log("通过 Wi-Fi 安装到 \(device.name)…\n")
        try ProcessRunner.run(
            "/usr/bin/xcrun",
            arguments: [
                "devicectl", "device", "install", "app",
                "--device", device.coreDeviceIdentifier,
                "--timeout", "120",
                appURL.path
            ],
            stream: log
        )
    }

    private static func findBuiltIPhoneApp(in derivedData: URL) -> URL? {
        let products = derivedData.appendingPathComponent("Build/Products", isDirectory: true)
        let fileManager = FileManager.default
        var candidates: [URL] = []
        let configurationDirectories = (try? fileManager.contentsOfDirectory(
            at: products,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        for directory in configurationDirectories where directory.lastPathComponent.hasSuffix("-iphoneos") {
            let apps = (try? fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )) ?? []
            candidates.append(contentsOf: apps.filter {
                $0.pathExtension == "app" && supportsIPhoneOS($0)
            })
        }
        return candidates.sorted { $0.path.count < $1.path.count }.first
    }

    private static func supportsIPhoneOS(_ appURL: URL) -> Bool {
        let infoURL = appURL.appendingPathComponent("Info.plist")
        guard let data = try? Data(contentsOf: infoURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let platforms = plist["CFBundleSupportedPlatforms"] as? [String] else {
            return appURL.path.contains("iphoneos")
        }
        return platforms.contains("iPhoneOS")
    }
}
