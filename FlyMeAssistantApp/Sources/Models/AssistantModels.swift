import Foundation

enum AssistantInputKind: String, CaseIterable, Identifiable {
    case ipa
    case source

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ipa: "IPA 文件"
        case .source: "源代码文件夹"
        }
    }

    var systemImage: String {
        switch self {
        case .ipa: "shippingbox.fill"
        case .source: "folder.fill.badge.gearshape"
        }
    }
}

enum InstallComposition: String, CaseIterable, Identifiable {
    case phoneOnly
    case phoneAndWatch

    var id: String { rawValue }

    var title: String {
        switch self {
        case .phoneOnly: "仅 iPhone"
        case .phoneAndWatch: "iPhone + Watch"
        }
    }

    var detail: String {
        switch self {
        case .phoneOnly: "移除 Watch App 后重新签名"
        case .phoneAndWatch: "保留并签名完整的 Watch App"
        }
    }

    var systemImage: String {
        switch self {
        case .phoneOnly: "iphone.gen3"
        case .phoneAndWatch: "applewatch.and.arrow.forward"
        }
    }
}

struct DeviceInfo: Identifiable, Hashable {
    let coreDeviceIdentifier: String
    let udid: String
    let name: String
    let model: String
    let osVersion: String

    var id: String { coreDeviceIdentifier }
    var subtitle: String { "\(model) · iOS \(osVersion)" }
}

struct SigningIdentity: Hashable {
    let hash: String
    let displayName: String

    var teamIdentifier: String? {
        guard let opening = displayName.lastIndex(of: "("),
              let closing = displayName.lastIndex(of: ")"),
              opening < closing else { return nil }
        let value = displayName[displayName.index(after: opening)..<closing]
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    var accountName: String {
        var value = displayName
            .replacingOccurrences(of: "Apple Development:", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let teamIdentifier {
            value = value
                .replacingOccurrences(of: "(\(teamIdentifier))", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return value
    }
}

struct SourceProject: Hashable {
    enum Kind: String {
        case project
        case workspace
    }

    let url: URL
    let kind: Kind
    let schemes: [String]

    var displayName: String { url.lastPathComponent }
}

enum OperationPhase: Equatable {
    case idle
    case inspecting
    case ready
    case building
    case signing
    case installing
    case success(String)
    case failed(String)

    var title: String {
        switch self {
        case .idle: "等待选择"
        case .inspecting: "正在检查"
        case .ready: "准备就绪"
        case .building: "正在构建"
        case .signing: "正在签名"
        case .installing: "正在安装"
        case .success: "安装成功"
        case .failed: "操作失败"
        }
    }

    var isWorking: Bool {
        switch self {
        case .inspecting, .building, .signing, .installing: true
        default: false
        }
    }

    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    var isFailure: Bool {
        if case .failed = self { return true }
        return false
    }
}

struct InstallationRequest {
    let inputKind: AssistantInputKind
    let inputURL: URL
    let composition: InstallComposition
    let device: DeviceInfo
    let identity: SigningIdentity
    let sourceProject: SourceProject?
    let scheme: String?
}
