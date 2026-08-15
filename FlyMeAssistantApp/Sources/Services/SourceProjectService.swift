import Foundation

enum SourceProjectService {
    static func resolve(in selectedFolder: URL) throws -> SourceProject {
        let fileManager = FileManager.default
        let rootCandidates = try fileManager.contentsOfDirectory(
            at: selectedFolder,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )

        var workspaces = rootCandidates.filter { $0.pathExtension == "xcworkspace" }
        var projects = rootCandidates.filter { $0.pathExtension == "xcodeproj" }

        if workspaces.isEmpty && projects.isEmpty {
            let enumerator = fileManager.enumerator(
                at: selectedFolder,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
            while let candidate = enumerator?.nextObject() as? URL {
                let depth = candidate.pathComponents.count - selectedFolder.pathComponents.count
                if depth > 2 {
                    enumerator?.skipDescendants()
                    continue
                }
                if candidate.pathExtension == "xcworkspace",
                   !candidate.path.contains(".xcodeproj/project.xcworkspace") {
                    workspaces.append(candidate)
                    enumerator?.skipDescendants()
                } else if candidate.pathExtension == "xcodeproj" {
                    projects.append(candidate)
                    enumerator?.skipDescendants()
                }
            }
        }

        let candidate: URL
        let kind: SourceProject.Kind
        if let workspace = workspaces.sorted(by: pathSort).first {
            candidate = workspace
            kind = .workspace
        } else if let project = projects.sorted(by: pathSort).first {
            candidate = project
            kind = .project
        } else {
            throw AssistantError("所选文件夹中没有找到 .xcworkspace 或 .xcodeproj。")
        }

        let arguments: [String]
        switch kind {
        case .workspace:
            arguments = ["-workspace", candidate.path, "-list", "-json"]
        case .project:
            arguments = ["-project", candidate.path, "-list", "-json"]
        }
        let output = try ProcessRunner.run("/usr/bin/xcodebuild", arguments: arguments).output
        let schemes = try schemesFromXcodeList(output)
        guard !schemes.isEmpty else {
            throw AssistantError("工程没有可用的共享 Scheme。请先在 Xcode 中将 App Scheme 设为 Shared。")
        }
        return SourceProject(url: candidate, kind: kind, schemes: schemes)
    }

    static func xcodeArguments(for project: SourceProject) -> [String] {
        switch project.kind {
        case .project: ["-project", project.url.path]
        case .workspace: ["-workspace", project.url.path]
        }
    }

    private static func pathSort(_ lhs: URL, _ rhs: URL) -> Bool {
        lhs.path.localizedStandardCompare(rhs.path) == .orderedAscending
    }

    private static func schemesFromXcodeList(_ output: String) throws -> [String] {
        let jsonText: String
        if output.first == "{" {
            jsonText = output
        } else if let start = output.range(of: "\n{", options: .backwards) {
            jsonText = String(output[start.lowerBound...].dropFirst())
        } else {
            throw AssistantError("Xcode 没有返回可解析的工程信息。")
        }

        guard let end = jsonText.lastIndex(of: "}"),
              let data = String(jsonText[...end]).data(using: .utf8),
              let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AssistantError("无法解析 Xcode 工程信息。")
        }

        for key in ["workspace", "project"] {
            if let item = root[key] as? [String: Any],
               let schemes = item["schemes"] as? [String] {
                return schemes.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            }
        }
        return []
    }
}
