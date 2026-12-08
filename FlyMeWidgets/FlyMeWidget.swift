import SwiftUI
import WidgetKit

struct DisciplineEntry: TimelineEntry {
    let date: Date
    let score: Int?
    let period: WidgetPeriod
    let metrics: [WidgetMetricValue]
    let discreetMode: Bool

    static let preview = Self(
        date: .now,
        score: 88,
        period: .week,
        metrics: [
            WidgetMetricValue(kind: .redirected, count: 3, daysSinceLast: 0),
            WidgetMetricValue(kind: .urge, count: 2, daysSinceLast: 2),
            WidgetMetricValue(kind: .explicitContent, count: 0, daysSinceLast: 12)
        ],
        discreetMode: true
    )
}

struct DisciplineProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DisciplineEntry { .preview }

    func snapshot(for configuration: WidgetSettings, in context: Context) async -> DisciplineEntry {
        if context.isPreview { return .preview }
        return entry(at: .now, data: WidgetData.read(), configuration: configuration, family: context.family)
    }

    func timeline(for configuration: WidgetSettings, in context: Context) async -> Timeline<DisciplineEntry> {
        let now = Date.now
        let data = WidgetData.read()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        // Supply midnight entries in advance so calendar counts and elapsed days can roll over
        // while the app is closed. Refresh sooner if a future-dated import comes into range.
        let midnights = (1...3).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let firstFutureRecord = data?.entries.last { $0.date > now }?.date
        let dates = [now] + midnights.filter { midnight in
            firstFutureRecord.map { midnight < $0 } ?? true
        }
        let reload = min(midnights.last ?? now.addingTimeInterval(3600), firstFutureRecord ?? .distantFuture)
        let entries = dates.map {
            entry(at: $0, data: data, configuration: configuration, family: context.family, calendar: calendar)
        }
        return Timeline(entries: entries, policy: .after(reload))
    }

    private func entry(
        at date: Date,
        data: WidgetData?,
        configuration: WidgetSettings,
        family: WidgetFamily,
        calendar: Calendar = .current
    ) -> DisciplineEntry {
        let limit = family == .systemSmall ? 1 : family == .systemMedium ? 2 : 3
        return DisciplineEntry(
            date: date,
            score: data.map { CheckInHistory(entries: $0.entries, calendar: calendar).score(at: date) },
            period: configuration.period,
            metrics: data?.metrics(
                for: configuration.kinds(limit: limit),
                period: configuration.period,
                at: date,
                calendar: calendar
            ) ?? [],
            discreetMode: configuration.visibility.isDiscreet(appSetting: data?.discreetMode ?? true)
        )
    }
}

@main
struct FlyMeWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetData.kind, intent: WidgetSettings.self, provider: DisciplineProvider()) {
            DisciplineWidgetView(entry: $0)
        }
        .configurationDisplayName("自律概览")
        .description("在主屏幕查看自律指数、本周或本月记录次数，以及距上次记录的天数。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
