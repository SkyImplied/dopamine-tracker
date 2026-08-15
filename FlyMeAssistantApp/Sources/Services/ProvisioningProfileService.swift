import Foundation

struct ProvisioningProfile {
    let url: URL
    let plist: [String: Any]
    let expirationDate: Date

    var entitlements: [String: Any] {
        plist["Entitlements"] as? [String: Any] ?? [:]
    }
}

enum ProvisioningProfileService {
    static func quarantineXcodeBackupProfiles(log: (String) -> Void) throws {
        let fileManager = FileManager.default
        let userData = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Developer/Xcode/UserData", isDirectory: true)
        let profileDirectory = userData.appendingPathComponent("Provisioning Profiles", isDirectory: true)
        guard fileManager.fileExists(atPath: profileDirectory.path) else { return }

        let backupFiles = try fileManager.contentsOfDirectory(
            at: profileDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ).filter { $0.lastPathComponent.hasSuffix(".mobileprovision.bak") }
        guard !backupFiles.isEmpty else { return }

        let backupDirectory = userData.appendingPathComponent("Provisioning Profile Backups", isDirectory: true)
        try fileManager.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        for source in backupFiles {
            var destination = backupDirectory.appendingPathComponent(source.lastPathComponent)
            if fileManager.fileExists(atPath: destination.path) {
                destination = backupDirectory.appendingPathComponent(
                    "\(UUID().uuidString)-\(source.lastPathComponent)"
                )
            }
            try fileManager.moveItem(at: source, to: destination)
            log("已将会被 Xcode 误读的备份描述文件移出扫描目录：\(source.lastPathComponent)\n")
        }
    }

    static func profile(
        bundleIdentifier: String,
        deviceUDID: String,
        teamIdentifier: String? = nil
    ) throws -> ProvisioningProfile {
        let fileManager = FileManager.default
        let directories = [
            fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Developer/Xcode/UserData/Provisioning Profiles"),
            fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/MobileDevice/Provisioning Profiles")
        ]
        var matches: [ProvisioningProfile] = []

        for directory in directories where fileManager.fileExists(atPath: directory.path) {
            let profiles = (try? fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )) ?? []

            for profileURL in profiles where profileURL.pathExtension == "mobileprovision" {
                guard let decoded = try? decode(profileURL),
                      let entitlements = decoded["Entitlements"] as? [String: Any],
                      let applicationIdentifier = entitlements["application-identifier"] as? String,
                      applicationIdentifier.hasSuffix(".\(bundleIdentifier)"),
                      let provisionedDevices = decoded["ProvisionedDevices"] as? [String],
                      provisionedDevices.contains(deviceUDID),
                      let expiration = decoded["ExpirationDate"] as? Date,
                      expiration > Date(),
                      profileMatchesTeam(decoded, entitlements: entitlements, teamIdentifier: teamIdentifier)
                else { continue }

                matches.append(ProvisioningProfile(url: profileURL, plist: decoded, expirationDate: expiration))
            }
        }

        guard let best = matches.max(by: { $0.expirationDate < $1.expirationDate }) else {
            throw AssistantError(
                "没有找到适用于 \(bundleIdentifier) 和所选 iPhone 的有效描述文件。若只有 IPA，请先用 Xcode 或选择该 App 的源码构建一次，让 Xcode 创建描述文件。"
            )
        }
        return best
    }

    private static func profileMatchesTeam(
        _ profile: [String: Any],
        entitlements: [String: Any],
        teamIdentifier: String?
    ) -> Bool {
        guard let teamIdentifier else { return true }
        if let entitlementTeam = entitlements["com.apple.developer.team-identifier"] as? String {
            return entitlementTeam == teamIdentifier
        }
        if let teams = profile["TeamIdentifier"] as? [String] {
            return teams.contains(teamIdentifier)
        }
        return false
    }

    static func decode(_ profileURL: URL) throws -> [String: Any] {
        let result = try ProcessRunner.run(
            "/usr/bin/security",
            arguments: ["cms", "-D", "-i", profileURL.path]
        )
        guard let data = result.output.data(using: .utf8),
              let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            throw AssistantError("无法解析描述文件：\(profileURL.lastPathComponent)")
        }
        return plist
    }

    static func writeEntitlements(_ entitlements: [String: Any], to url: URL) throws {
        let data = try PropertyListSerialization.data(
            fromPropertyList: entitlements,
            format: .xml,
            options: 0
        )
        try data.write(to: url, options: .atomic)
    }
}
