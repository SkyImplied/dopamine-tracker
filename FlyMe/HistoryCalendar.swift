import SwiftUI

struct HistoryCalendar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    let store: CheckInStore
    let discreetMode: Bool
    @Binding var visibleDate: Date
    @Binding var selectedDate: Date
    let onOpenDay: () -> Void
    @State private var range: CalendarRange = .month
    @State private var kind: CheckInKind?
    @State private var pageDirection = 0.0
    @ScaledMetric(relativeTo: .subheadline) private var dayHeight = 46.0

    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]
    private let dayColumns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)
    private let monthColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    private var pageAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.16) : .smooth(duration: 0.33)
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: pageDirection * 22, y: pageDirection == 0 ? 9 : 0)),
            removal: .opacity.combined(with: .offset(x: -pageDirection * 14))
        )
    }

    private var showsAssisted: Bool { !discreetMode && (kind == nil || kind == .masturbation) }

    var body: some View {
        let calendar = calendar
        let start = range.start(containing: visibleDate, calendar: calendar)
        let end = calendar.date(byAdding: .month, value: range.monthCount, to: start) ?? start
        let period = PeriodTotals(entries: store.entries(from: start, until: end), calendar: calendar)
        let count = kind.map { period.kinds[$0, default: 0] } ?? period.count
        let activeDays = period.days.values.count { $0.count(for: kind) > 0 }

        GlassCard(padding: 16, cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 14) {
                periodNavigation(start: start, calendar: calendar, days: activeDays, count: count)

                Picker("云图范围", selection: Binding(get: { range }, set: {
                    pageDirection = 0
                    range = $0
                })) {
                    ForEach(CalendarRange.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel("云图范围")

                metricFilterStrip(period.kinds, total: period.count)

                Divider().overlay(Color.flyMeHairline)

                ZStack(alignment: .top) {
                    calendarPage(start: start, days: period.days, calendar: calendar)
                        .id(PageID(start: start, range: range))
                        .transition(pageTransition)
                }
                .clipped()
                .animation(pageAnimation, value: PageID(start: start, range: range))
            }
        }
    }

    private func metricFilterStrip(_ counts: [CheckInKind: Int], total: Int) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                FilterChip(
                    title: "全部",
                    count: total,
                    tint: .flyMeAccent,
                    selected: kind == nil
                ) {
                    selectMetric(nil)
                }

                ForEach(CheckInKind.allCases) { metric in
                    let selected = kind == metric
                    FilterChip(
                        title: metric.displayTitle(discreetMode: discreetMode, coded: true),
                        count: counts[metric, default: 0],
                        tint: metricTint(metric),
                        selected: selected
                    ) {
                        selectMetric(selected ? nil : metric)
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private func selectMetric(_ metric: CheckInKind?) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.20)) {
            kind = metric
        }
    }

    private func periodNavigation(start: Date, calendar: Calendar, days: Int, count: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(range.title(for: start, calendar: calendar))
                    .font(.title3.weight(.bold).monospacedDigit())
                    .fontDesign(.rounded)
                    .contentTransition(reduceMotion ? .opacity : .numericText())
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 8) {
                    Text("\(days)天 · \(count)次")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                    if showsAssisted {
                        HStack(spacing: 4) {
                            Circle().fill(.pink).frame(width: 5, height: 5)
                            Text("协助")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Spacer(minLength: 4)
            HStack(spacing: 8) {
                periodButton(-1, start: start, calendar: calendar)
                periodButton(1, start: start, calendar: calendar)
                    .disabled(start >= range.start(containing: .now, calendar: calendar))
            }
        }
        .animation(pageAnimation, value: start)
    }

    private func periodButton(_ step: Int, start: Date, calendar: Calendar) -> some View {
        Button {
            if let next = calendar.date(byAdding: .month, value: step * range.monthCount, to: start) {
                pageDirection = Double(step)
                visibleDate = next
            }
        } label: {
            Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                .font(.caption.weight(.bold))
                .frame(width: 18, height: 18)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.small)
        .accessibilityLabel(step < 0 ? range.previousLabel : range.nextLabel)
    }

    @ViewBuilder
    private func calendarPage(start: Date, days: [Date: DayTotal], calendar: Calendar) -> some View {
        if range == .month {
            monthGrid(start, days: days, calendar: calendar)
        } else {
            let months = (0..<range.monthCount).compactMap {
                calendar.date(byAdding: .month, value: $0, to: start)
            }
            LazyVGrid(columns: monthColumns, spacing: 8) {
                ForEach(months, id: \.self) { month in
                    monthPreview(month, days: days, calendar: calendar)
                }
            }
        }
    }

    private func monthGrid(_ month: Date, days: [Date: DayTotal], calendar: Calendar) -> some View {
        let dates = datesInMonth(month, calendar: calendar)
        let today = calendar.startOfDay(for: .now)
        let selectedDay = calendar.startOfDay(for: selectedDate)

        return LazyVGrid(columns: dayColumns, spacing: 5) {
            ForEach(weekdays, id: \.self) { weekday in
                Text(weekday)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)
                    .accessibilityHidden(true)
            }
            ForEach(dates.indices, id: \.self) { index in
                if let date = dates[index] {
                    dayButton(date, total: days[date, default: DayTotal()], today: today,
                              selected: date == selectedDay, calendar: calendar)
                } else {
                    Color.clear.frame(height: dayHeight).accessibilityHidden(true)
                }
            }
        }
    }

    private func dayButton(
        _ date: Date, total: DayTotal, today: Date, selected: Bool, calendar: Calendar
    ) -> some View {
        let count = total.count(for: kind)
        let hasActivity = count > 0
        let isToday = date == today
        let isDark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.20)) {
                selectedDate = date
            }
            if count > 0 {
                onOpenDay()
            }
        } label: {
            VStack(spacing: 3) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.subheadline.weight(hasActivity || selected || isToday ? .bold : .medium).monospacedDigit())
                    .foregroundStyle(
                        hasActivity
                            ? Color.white
                            : (isToday ? Color.flyMeAccent : Color.primary)
                    )
                    .shadow(color: hasActivity ? .black.opacity(0.24) : .clear, radius: 1.5, y: 0.5)
                    .frame(height: 18)

                if hasActivity {
                    Text("\(count)")
                        .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.92))
                        .shadow(color: .black.opacity(0.20), radius: 1, y: 0.5)
                        .frame(height: 11)
                } else {
                    Color.clear.frame(height: 11)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: dayHeight)
            .background {
                dayCellBackground(total: total, count: count, selected: selected, shape: shape)
            }
            .overlay {
                if selected {
                    shape.strokeBorder(
                        hasActivity ? Color.white.opacity(isDark ? 0.95 : 0.92) : Color.flyMeAccent.opacity(0.95),
                        lineWidth: 2.0
                    )
                    .shadow(color: hasActivity ? .black.opacity(0.22) : .clear, radius: 2)
                    .allowsHitTesting(false)
                } else if isToday {
                    shape.strokeBorder(
                        hasActivity ? Color.white.opacity(0.55) : Color.flyMeAccent.opacity(0.60),
                        lineWidth: 1.2
                    )
                    .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topTrailing) {
                if showsAssisted && total.assisted > 0 {
                    Circle()
                        .fill(.pink)
                        .overlay {
                            Circle().stroke(.white, lineWidth: 1)
                        }
                        .frame(width: 6, height: 6)
                        .padding(4)
                }
            }
            .opacity(date > today ? 0.30 : 1)
            .contentShape(shape)
        }
        .buttonStyle(FlyMeCardButtonStyle())
        .disabled(date > today)
        .accessibilityLabel(date.formatted(.dateTime.year().month().day().weekday(.wide)))
        .accessibilityValue(accessibilityCounts(total.kinds, assisted: total.assisted))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func dayCellBackground(
        total: DayTotal, count: Int, selected: Bool, shape: RoundedRectangle
    ) -> some View {
        let isDark = colorScheme == .dark
        if count == 0 {
            shape.fill(
                selected
                    ? Color.flyMeAccent.opacity(isDark ? 0.22 : 0.14)
                    : Color.flyMeSubtleFill.opacity(isDark ? 0.55 : 0.72)
            )
        } else if let kind {
            let tint = metricTint(kind)
            let strength = blockIntensity(for: count)
            shape.fill(
                LinearGradient(
                    colors: [
                        tint.opacity(min(1, strength + 0.08)),
                        tint.opacity(strength)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        } else {
            let activeMetrics = CheckInKind.allCases.filter { total.kinds[$0, default: 0] > 0 }
            let strength = blockIntensity(for: count)
            if activeMetrics.count <= 1, let sole = activeMetrics.first {
                let tint = metricTint(sole)
                shape.fill(
                    LinearGradient(
                        colors: [
                            tint.opacity(min(1, strength + 0.08)),
                            tint.opacity(strength)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            } else {
                ZStack {
                    HStack(spacing: 0) {
                        ForEach(activeMetrics) { metric in
                            Rectangle().fill(metricTint(metric).opacity(0.88))
                        }
                    }
                    LinearGradient(
                        colors: [.black.opacity(0.08), .black.opacity(0.20)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .clipShape(shape)
            }
        }
    }

    private func blockIntensity(for count: Int) -> Double {
        let isDark = colorScheme == .dark
        switch count {
        case 1: return isDark ? 0.68 : 0.78
        case 2: return isDark ? 0.82 : 0.88
        default: return isDark ? 0.94 : 0.96
        }
    }

    private func monthPreview(_ month: Date, days: [Date: DayTotal], calendar: Calendar) -> some View {
        let totals = datesInMonth(month, calendar: calendar).map { $0.map { days[$0, default: DayTotal()] } }
        let combined = totals.compactMap { $0 }.reduce(into: DayTotal()) { combined, day in
            combined.assisted += day.assisted
            combined.count += day.count
            for (metric, count) in day.kinds { combined.kinds[metric, default: 0] += count }
        }
        let count = combined.count(for: kind)
        let number = calendar.component(.month, from: month)
        let future = month > .now

        return Button {
            pageDirection = 0
            if !calendar.isDate(selectedDate, equalTo: month, toGranularity: .month) {
                selectedDate = calendar.isDate(.now, equalTo: month, toGranularity: .month) ? .now : month
            }
            visibleDate = month
            range = .month
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 3) {
                    Text("\(number)月")
                        .font(.caption.weight(.semibold))
                    Spacer(minLength: 0)
                    Text("\(count)")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                miniCalendar(totals)
            }
            .padding(9)
            .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.flyMeHairline.opacity(0.65), lineWidth: 0.6)
            }
            .contentShape(.rect)
            .opacity(future ? 0.34 : 1)
        }
        .buttonStyle(FlyMeCardButtonStyle())
        .disabled(future)
        .accessibilityLabel("\(number)月")
        .accessibilityValue(accessibilityCounts(combined.kinds, assisted: combined.assisted))
        .accessibilityHint("查看单月")
    }

    private func miniCalendar(_ days: [DayTotal?]) -> some View {
        VStack(spacing: 2) {
            ForEach(0..<6) { week in
                HStack(spacing: 2) {
                    ForEach(0..<7) { weekday in
                        let index = week * 7 + weekday
                        miniDay(days.indices.contains(index) ? days[index] : nil)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func miniDay(_ total: DayTotal?) -> some View {
        Group {
            if let total, kind == nil && total.count > 0 {
                let metrics = CheckInKind.allCases.filter { total.kinds[$0, default: 0] > 0 }
                HStack(spacing: 0) {
                    ForEach(metrics) { metric in
                        Rectangle().fill(metricTint(metric).opacity(0.92))
                    }
                }
            } else {
                Rectangle().fill(total.map { heatColor($0.count(for: kind)) } ?? .clear)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 6)
        .clipShape(.rect(cornerRadius: 1.5))
        .overlay {
            if showsAssisted && (total?.assisted ?? 0) > 0 {
                Circle().fill(.pink).frame(width: 3, height: 3)
            }
        }
    }

    private func accessibilityCounts(_ counts: [CheckInKind: Int], assisted: Int) -> String {
        let visible = CheckInKind.allCases.filter { kind == nil || kind == $0 }
        let parts = visible.compactMap { metric -> String? in
            guard let count = counts[metric], count > 0 else { return nil }
            return "\(metric.displayTitle(discreetMode: discreetMode, coded: true)) \(count) 次"
        }
        var value = parts.isEmpty ? "0 次" : parts.joined(separator: "，")
        if showsAssisted && assisted > 0 { value += "，含他人协助 \(assisted) 次" }
        return value
    }

    private func metricTint(_ metric: CheckInKind) -> Color {
        guard discreetMode else { return metric.tint }
        switch metric {
        case .intimacy: return .teal
        case .explicitContent: return .blue
        case .nocturnalEmission: return .gray
        default: return metric.displayTint(discreetMode: true)
        }
    }

    private func heatColor(_ count: Int) -> Color {
        let tint = kind.map(metricTint) ?? .cyan
        switch count {
        case 0: return Color.flyMeSubtleFill
        case 1: return tint.opacity(0.54)
        case 2: return tint.opacity(0.76)
        default: return tint.opacity(0.95)
        }
    }

    private func datesInMonth(_ month: Date, calendar: Calendar) -> [Date?] {
        // Calendar weekday values start on Sunday. Lay out the grid Monday first.
        let leading = (calendar.component(.weekday, from: month) + 5) % 7
        let count = calendar.range(of: .day, in: .month, for: month)?.count ?? 0
        let dates = (0..<count).map { offset in
            calendar.date(byAdding: .day, value: offset, to: month).map { calendar.startOfDay(for: $0) }
        }
        return Array(repeating: nil, count: leading) + dates
    }
}

private struct PageID: Hashable {
    let start: Date
    let range: CalendarRange
}

private struct DayTotal {
    var count = 0
    var assisted = 0
    var kinds: [CheckInKind: Int] = [:]

    func count(for kind: CheckInKind?) -> Int {
        kind.map { kinds[$0, default: 0] } ?? count
    }
}

private struct PeriodTotals {
    private(set) var count = 0
    private(set) var kinds: [CheckInKind: Int] = [:]
    private(set) var days: [Date: DayTotal] = [:]

    init(entries: ArraySlice<CheckIn>, calendar: Calendar) {
        for entry in entries {
            count += 1
            kinds[entry.kind, default: 0] += 1
            let date = calendar.startOfDay(for: entry.date)
            var day = days[date, default: DayTotal()]
            day.count += 1
            day.kinds[entry.kind, default: 0] += 1
            if entry.kind == .masturbation && entry.subtype == .assisted { day.assisted += 1 }
            days[date] = day
        }
    }
}

private enum CalendarRange: String, CaseIterable, Identifiable {
    case month = "月"
    case halfYear = "半年"
    case year = "年"

    var id: Self { self }

    var monthCount: Int {
        switch self {
        case .month: 1
        case .halfYear: 6
        case .year: 12
        }
    }

    var previousLabel: String {
        switch self {
        case .month: "上个月"
        case .halfYear: "上一个半年"
        case .year: "上一年"
        }
    }

    var nextLabel: String {
        switch self {
        case .month: "下个月"
        case .halfYear: "下一个半年"
        case .year: "下一年"
        }
    }

    func start(containing date: Date, calendar: Calendar) -> Date {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let firstMonth = ((month - 1) / monthCount) * monthCount + 1
        return calendar.date(from: DateComponents(year: year, month: firstMonth, day: 1)) ?? date
    }

    func title(for start: Date, calendar: Calendar) -> String {
        let year = calendar.component(.year, from: start)
        let month = calendar.component(.month, from: start)
        switch self {
        case .month: return "\(year)年\(month)月"
        case .halfYear: return "\(year)年\(month == 1 ? "上半年" : "下半年")"
        case .year: return "\(year)年"
        }
    }
}
