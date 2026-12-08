import Foundation

struct WidgetCheckIn: Codable, DatedCheckIn {
    let kind: CheckInKind
    let date: Date
}

struct WidgetData: Codable {
    static let kind = "FlyMeDiscipline"
    static let appGroup = "group.com.skyimplied.FlyMe"

    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("widget-data-v1.json")
    }

    let entries: [WidgetCheckIn]
    let discreetMode: Bool

    init(entries: [some DatedCheckIn], discreetMode: Bool, now: Date = .now, calendar: Calendar = .current) {
        self.discreetMode = discreetMode
        // Keep enough history for scoring and counts, plus the latest older record of each
        // kind for elapsed days.
        let cutoff = calendar.date(byAdding: .day, value: -62, to: calendar.startOfDay(for: now)) ?? .distantPast
        var retainedKinds: Set<CheckInKind> = []
        self.entries = entries.sorted { $0.date > $1.date }.compactMap { entry in
            guard entry.date >= cutoff || retainedKinds.insert(entry.kind).inserted
            else { return nil }
            return WidgetCheckIn(kind: entry.kind, date: entry.date)
        }
    }

    static func read() -> Self? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }
}

enum WidgetPeriod: String, CaseIterable, Sendable {
    case week
    case month

    var title: String {
        switch self {
        case .week: "本周"
        case .month: "本月"
        }
    }

    func start(at date: Date, calendar: Calendar) -> Date {
        switch self {
        case .week:
            var mondayCalendar = calendar
            mondayCalendar.firstWeekday = 2
            return mondayCalendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        case .month:
            return calendar.dateInterval(of: .month, for: date)?.start ?? date
        }
    }
}

struct WidgetMetricValue: Identifiable {
    let kind: CheckInKind
    let count: Int
    let daysSinceLast: Int?

    var id: CheckInKind { kind }

    var lastLabel: String {
        switch daysSinceLast {
        case nil: "暂无记录"
        case 0: "今天"
        case 1: "昨天"
        case let days?: "\(days) 天前"
        }
    }
}

extension WidgetData {
    func metrics(
        for kinds: [CheckInKind],
        period: WidgetPeriod,
        at date: Date,
        calendar: Calendar
    ) -> [WidgetMetricValue] {
        let history = CheckInHistory(entries: entries, calendar: calendar)
        let periodStart = period.start(at: date, calendar: calendar)
        let counts = history.entries(from: periodStart, through: date).reduce(into: [CheckInKind: Int]()) { counts, entry in
            counts[entry.kind, default: 0] += 1
        }
        let first = history.entryBoundary { $0 <= date }
        let today = calendar.startOfDay(for: date)

        return kinds.map { kind in
            let latest = entries[first...].first { $0.kind == kind }
            let days = latest.flatMap {
                calendar.dateComponents([.day], from: calendar.startOfDay(for: $0.date), to: today).day
            }
            return WidgetMetricValue(kind: kind, count: counts[kind, default: 0], daysSinceLast: days)
        }
    }
}
