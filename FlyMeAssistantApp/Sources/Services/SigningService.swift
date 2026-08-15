import Foundation

enum SigningService {
    static func preparePhoneOnlyApp(
        at appURL: URL,
        identity: SigningIdentity,
        log: @escaping (String) -> Void
    ) throws {
        let watchURL = appURL.appendingPathComponent("Watch", isDirectory: true)
        if FileManager.default.fileExists(atPath: watchURL.path) {
            log("移除 Watch App，生成仅 iPhone 版本…\n")
            try FileManager.default.removeItem(at: watchURL)
        }

        let embeddedProfile = appURL.appendingPathComponent("embedded.mobileprovision")
        guard FileManager.default.fileExists(atPath: embeddedProfile.path) else {
            throw AssistantError("构建产物中缺少 embedded.mobileprovision，无法重新签名仅 iPhone 版本。")
        }
        let decoded = try ProvisioningProfileService.decode(embeddedProfile)
        let entitlements = decoded["Entitlements"] as? [String: Any] ?? [:]
        try signBundle(appURL, profileURL: embeddedProfile, entitlements: entitlements, identity: identity, log: log)
    }

    static func resignIPA(
        ipaURL: URL,
        composition: InstallComposition,
        device: DeviceInfo,
        identity: SigningIdentity,
        workingDirectory: URL,
        log: @escaping (String) -> Void
    ) throws -> (appURL: URL, signedIPAURL: URL) {
        log("解压 IPA…\n")
        try ProcessRunner.run(
            "/usr/bin/ditto",
            arguments: ["-x", "-k", ipaURL.path, workingDirectory.path],
            stream: log
        )

        let payload = workingDirectory.appendingPathComponent("Payload", isDirectory: true)
        let apps = try FileManager.default.contentsOfDirectory(
            at: payload,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ).filter { $0.pathExtension == "app" }
        guard let mainApp = apps.first else {
            throw AssistantError("IPA 中没有找到 Payload/*.app。")
        }

        let watchDirectory = mainApp.appendingPathComponent("Watch", isDirectory: true)
        switch composition {
        case .phoneOnly:
            if FileManager.default.fileExists(atPath: watchDirectory.path) {
                log("移除 IPA 内的 Watch App…\n")
                try FileManager.default.removeItem(at: watchDirectory)
            }
        case .phoneAndWatch:
            guard containsApp(in: watchDirectory) else {
                throw AssistantError("所选 IPA 不包含 Watch App，请改选“仅 iPhone”或使用包含 Watch App 的 IPA。")
            }
        }

        try signFrameworks(in: mainApp, identity: identity, log: log)
        let bundles = codeBundles(in: mainApp).sorted { $0.path.count > $1.path.count }
        for bundle in bundles {
            let bundleIdentifier = try bundleID(at: bundle)
            let profile = try ProvisioningProfileService.profile(
                bundleIdentifier: bundleIdentifier,
                deviceUDID: device.udid,
                teamIdentifier: identity.teamIdentifier
            )
            try signBundle(
                bundle,
                profileURL: profile.url,
                entitlements: profile.entitlements,
                identity: identity,
                log: log
            )
        }

        log("校验完整签名…\n")
        try ProcessRunner.run(
            "/usr/bin/codesign",
            arguments: ["--verify", "--deep", "--strict", mainApp.path],
            stream: log
        )

        let downloads = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        let stem = ipaURL.deletingPathExtension().lastPathComponent
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let output = downloads.appendingPathComponent("\(stem)-signed-\(formatter.string(from: Date())).ipa")
        try ProcessRunner.run(
            "/usr/bin/ditto",
            arguments: ["-c", "-k", "--sequesterRsrc", "Payload", output.path],
            currentDirectory: workingDirectory,
            stream: log
        )
        return (mainApp, output)
    }

    static func hasWatchApp(in appURL: URL) -> Bool {
        containsApp(in: appURL.appendingPathComponent("Watch", isDirectory: true))
    }

    private static func signBundle(
        _ bundle: URL,
        profileURL: URL,
        entitlements: [String: Any],
        identity: SigningIdentity,
        log: @escaping (String) -> Void
    ) throws {
        let identifier = try bundleID(at: bundle)
        log("签名 \(identifier)…\n")

        let embedded = bundle.appendingPathComponent("embedded.mobileprovision")
        if embedded.standardizedFileURL != profileURL.standardizedFileURL {
            if FileManager.default.fileExists(atPath: embedded.path) {
                try FileManager.default.removeItem(at: embedded)
            }
            try FileManager.default.copyItem(at: profileURL, to: embedded)
        }

        let signature = bundle.appendingPathComponent("_CodeSignature", isDirectory: true)
        if FileManager.default.fileExists(atPath: signature.path) {
            try FileManager.default.removeItem(at: signature)
        }

        let temporary = try TemporaryDirectory(prefix: "FlyMeAssistantEntitlements")
        let entitlementURL = temporary.url.appendingPathComponent("entitlements.plist")
        try ProvisioningProfileService.writeEntitlements(entitlements, to: entitlementURL)
        try ProcessRunner.run(
            "/usr/bin/codesign",
            arguments: [
                "--force",
                "--sign", identity.hash,
                "--entitlements", entitlementURL.path,
                "--generate-entitlement-der",
                "--timestamp=none",
                bundle.path
            ],
            stream: log
        )
    }

    private static func signFrameworks(
        in appURL: URL,
        identity: SigningIdentity,
        log: @escaping (String) -> Void
    ) throws {
        let fileManager = FileManager.default
        guard let enumerator = fileManager.enumerator(
            at: appURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        var codeContainers: [URL] = []
        while let item = enumerator.nextObject() as? URL {
            if item.pathExtension == "framework" {
                codeContainers.append(item)
                enumerator.skipDescendants()
            } else if item.pathExtension == "dylib" {
                codeContainers.append(item)
            }
        }

        for container in codeContainers.sorted(by: { $0.path.count > $1.path.count }) {
            log("签名组件 \(container.lastPathComponent)…\n")
            try ProcessRunner.run(
                "/usr/bin/codesign",
                arguments: ["--force", "--sign", identity.hash, "--timestamp=none", container.path],
                stream: log
            )
        }
    }

    private static func codeBundles(in appURL: URL) -> [URL] {
        let fileManager = FileManager.default
        guard let enumerator = fileManager.enumerator(
            at: appURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [appURL] }

        var bundles = [appURL]
        while let item = enumerator.nextObject() as? URL {
            if item == appURL { continue }
            if item.pathExtension == "app" || item.pathExtension == "appex" {
                bundles.append(item)
            }
        }
        return bundles
    }

    private static func bundleID(at bundleURL: URL) throws -> String {
        let infoURL = bundleURL.appendingPathComponent("Info.plist")
        let data = try Data(contentsOf: infoURL)
        guard let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let identifier = plist["CFBundleIdentifier"] as? String else {
            throw AssistantError("无法读取 Bundle ID：\(bundleURL.lastPathComponent)")
        }
        return identifier
    }

    private static func containsApp(in directory: URL) -> Bool {
        guard let children = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return false }
        return children.contains { $0.pathExtension == "app" }
    }
}
