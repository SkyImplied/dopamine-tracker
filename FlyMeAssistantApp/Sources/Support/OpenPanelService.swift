import AppKit
import UniformTypeIdentifiers

@MainActor
enum OpenPanelService {
    static func chooseInput(kind: AssistantInputKind) -> URL? {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.resolvesAliases = true
        panel.treatsFilePackagesAsDirectories = false

        switch kind {
        case .ipa:
            panel.title = "选择需要签名的 IPA"
            panel.prompt = "选择 IPA"
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowedContentTypes = [UTType(filenameExtension: "ipa") ?? .data]
        case .source:
            panel.title = "选择包含 Xcode 工程的源代码文件夹"
            panel.prompt = "选择文件夹"
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowedContentTypes = [.folder]
        }

        return panel.runModal() == .OK ? panel.url : nil
    }
}
