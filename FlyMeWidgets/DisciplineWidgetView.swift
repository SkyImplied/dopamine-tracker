import SwiftUI
import WidgetKit

struct DisciplineWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: DisciplineEntry

    private var accent: Color {
        colorScheme == .dark ? Color(red: 0.70, green: 0.78, blue: 1) : Color(red: 0.23, green: 0.33, blue: 0.69)
    }

    var body: some View {
        Group {
            if let score = entry.score {
                content(score)
                    .privacySensitive()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ScoreHeading()
                    Text("打开清醒以同步")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(red: 0.12, green: 0.15, blue: 0.25), Color(red: 0.07, green: 0.09, blue: 0.15)]
                    : [Color(red: 0.90, green: 0.93, blue: 1), Color(red: 0.97, green: 0.98, blue: 1)],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )
        }
    }

    @ViewBuilder
    private func content(_ score: Int) -> some View {
        if entry.metrics.isEmpty {
            scoreOnly(score)
        } else {
            switch family {
            case .systemSmall:
                if let metric = entry.metrics.first {
                    compact(score, metric: metric)
                }
            case .systemMedium:
                HStack(spacing: 14) {
                    scoreSummary(score, size: 38)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Divider()
                    metricList(limit: 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            default:
                VStack(alignment: .leading, spacing: 13) {
                    HStack {
                        scoreSummary(score, size: 54)
                        Spacer(minLength: 12)
                        ScoreRing(score: score, accent: accent, width: 7)
                            .frame(width: 76, height: 76)
                    }
                    Divider()
                    metricList(limit: 3)
                }
                .frame(maxHeight: .infinity)
            }
        }
    }

    private func compact(_ score: Int, metric: WidgetMetricValue) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ScoreHeading()
            HStack {
                scoreNumber(score, size: 34)
                Spacer(minLength: 5)
                ScoreRing(score: score, accent: accent, width: 3)
                    .frame(width: 26, height: 26)
            }
            .accessibilityLabel("自律指数")
            Divider()
                .padding(.vertical, 2)
            metricTitle(metric)
                .font(.caption.weight(.semibold))
            Text("\(entry.period.title) \(metric.count) 次 · \(metric.lastLabel)")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func scoreOnly(_ score: Int) -> some View {
        let ringSize: CGFloat = family == .systemSmall ? 42 : family == .systemMedium ? 68 : 156
        let numberSize: CGFloat = family == .systemSmall ? 38 : family == .systemMedium ? 50 : 68

        return ViewThatFits {
            HStack(spacing: family == .systemSmall ? 8 : 24) {
                scoreSummary(score, size: numberSize)
                ScoreRing(score: score, accent: accent, width: ringSize / 11)
                    .frame(width: ringSize, height: ringSize)
            }
            scoreSummary(score, size: numberSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func scoreSummary(_ score: Int, size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ScoreHeading()
            scoreNumber(score, size: size)
            Text(ScoreBand.band(for: score).title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }

    private func scoreNumber(_ score: Int, size: CGFloat) -> some View {
        Text("\(score)")
            .font(.system(size: size, weight: .semibold, design: .rounded).monospacedDigit())
            .foregroundStyle(accent)
            .widgetAccentable()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityValue("\(score) 分，满分 100")
    }

    private func metricList(limit: Int) -> some View {
        VStack(alignment: .leading, spacing: limit == 2 ? 5 : 9) {
            Text("\(entry.period.title)记录")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(entry.metrics.prefix(limit)) { metric in
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        metricTitle(metric)
                            .font(.subheadline.weight(.semibold))
                        Text(metric.daysSinceLast == nil ? metric.lastLabel : "上次 · \(metric.lastLabel)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    Spacer(minLength: 2)
                    Text("\(metric.count) 次")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(minHeight: limit == 3 ? 40 : nil)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func metricTitle(_ metric: WidgetMetricValue) -> some View {
        Label {
            Text(metric.kind.displayTitle(discreetMode: entry.discreetMode, coded: true))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        } icon: {
            Image(systemName: metric.kind.displaySymbol(discreetMode: entry.discreetMode))
                .foregroundStyle(accent)
                .widgetAccentable()
        }
        .labelStyle(.titleAndIcon)
    }
}

private struct ScoreHeading: View {
    var body: some View {
        Text("自律指数")
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct ScoreRing: View {
    let score: Int
    let accent: Color
    let width: CGFloat

    var body: some View {
        ZStack {
            Circle().strokeBorder(.primary.opacity(0.10), lineWidth: width)
            Circle()
                .inset(by: width / 2)
                .trim(from: 0, to: Double(score) / 100)
                .stroke(accent, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .widgetAccentable()
        }
        .accessibilityHidden(true)
    }
}

#Preview("小号", as: .systemSmall) {
    FlyMeWidget()
} timeline: {
    DisciplineEntry.preview
}

#Preview("中号", as: .systemMedium) {
    FlyMeWidget()
} timeline: {
    DisciplineEntry.preview
}

#Preview("大号", as: .systemLarge) {
    FlyMeWidget()
} timeline: {
    DisciplineEntry.preview
}
