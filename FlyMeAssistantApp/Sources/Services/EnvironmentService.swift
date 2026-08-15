import Foundation

enum EnvironmentService {
    static func xcodeVersion() throws -> String {
        let result = try ProcessRunner.run("/usr/bin/xcodebuild", arguments: ["-version"])
        return result.output
            .split(separator: "\n")
            .map(String.init)
            .joined(separator: " · ")
    }

    static func signingIdentities() throws -> [SigningIdentity] {
        let result = try ProcessRunner.run(
            "/usr/bin/security",
            arguments: ["find-identity", "-p", "codesigning", "-v"]
        )

        var identities: [SigningIdentity] = []
        for line in result.output.split(separator: "\n") {
            let text = String(line)
            guard text.contains("Apple Development:") else { continue }
            let parts = text.split(separator: "\"")
            guard parts.count >= 2 else { continue }
            let prefixParts = parts[0].split(whereSeparator: { $0.isWhitespace })
            guard let hash = prefixParts.last, hash.count == 40 else { continue }
            identities.append(SigningIdentity(hash: String(hash), displayName: String(parts[1])))
        }

        return identities.reduce(into: []) { result, identity in
            if !result.contains(where: { $0.hash == identity.hash }) {
                result.append(identity)
            }
        }
    }

    static func signingIdentity() throws -> SigningIdentity {
        guard let identity = try signingIdentities().first else {
            throw AssistantError("钥匙串中没有有效的 Apple Development 证书。请先在 Xcode > Settings > Accounts 登录 Apple ID。")
        }
        return identity
    }

    static func pairedIPhones() throws -> [DeviceInfo] {
        let temporary = try TemporaryDirectory(prefix: "FlyMeAssistantDevices")
        let jsonURL = temporary.url.appendingPathComponent("devices.json")
        try ProcessRunner.run(
            "/usr/bin/xcrun",
            arguments: ["devicectl", "list", "devices", "--quiet", "--json-output", jsonURL.path]
        )

        let data = try Data(contentsOf: jsonURL)
        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let result = root["result"] as? [String: Any],
            let devices = result["devices"] as? [[String: Any]]
        else {
            throw AssistantError("无法读取 devicectl 返回的设备信息。")
        }

        return devices.compactMap { item in
            guard
                let hardware = item["hardwareProperties"] as? [String: Any],
                let properties = item["deviceProperties"] as? [String: Any],
                let connection = item["connectionProperties"] as? [String: Any],
                hardware["platform"] as? String == "iOS",
                connection["pairingState"] as? String == "paired",
                let capabilities = item["capabilities"] as? [[String: Any]],
                capabilities.contains(where: {
                    $0["featureIdentifier"] as? String == "com.apple.coredevice.feature.connectdevice"
                }),
                let identifier = item["identifier"] as? String,
                let udid = hardware["udid"] as? String,
                let name = properties["name"] as? String
            else { return nil }

            return DeviceInfo(
                coreDeviceIdentifier: identifier,
                udid: udid,
                name: name,
                model: hardware["marketingName"] as? String ?? "iPhone",
                osVersion: properties["osVersionNumber"] as? String ?? "未知"
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

struct AssistantError: LocalizedError {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
}
