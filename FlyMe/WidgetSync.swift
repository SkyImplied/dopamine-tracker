import Foundation
import WidgetKit

enum WidgetSync {
    static func publish(entries: [CheckIn]) {
        guard let url = WidgetData.fileURL else { return }

        let discreetMode = UserDefaults.standard.object(forKey: "discreetMode") as? Bool ?? true
        let snapshot = WidgetData(entries: entries, discreetMode: discreetMode)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        do {
            let data = try encoder.encode(snapshot)
            guard (try? Data(contentsOf: url)) != data else { return }
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetData.kind)
        } catch {
            // The previous complete snapshot stays available if the write fails.
        }
    }
}
