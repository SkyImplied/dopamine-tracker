import Foundation

final class TemporaryDirectory {
    let url: URL
    private let removeOnDeinit: Bool

    init(prefix: String, removeOnDeinit: Bool = true) throws {
        let base = FileManager.default.temporaryDirectory
        url = base.appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        self.removeOnDeinit = removeOnDeinit
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        guard removeOnDeinit else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
