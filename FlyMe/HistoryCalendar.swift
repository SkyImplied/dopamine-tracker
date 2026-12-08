import SwiftUI

struct HistoryCalendar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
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
    private let dayColumns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
    private let monthColumns = [GridItem(.adaptive(minimum: 90, maximum: 190), spacing: 8)]

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    private var metricColumns: [GridItem] {
        [GridItem(.adaptive(minimum: dynamicType.isAccessibilitySize ? 150 : 94), spacing: 8)]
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

        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("时光云图")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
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

                periodNavigation(start: start, calendar: calendar, days: activeDays, count: count)
                metricFilters(period.kinds)
                Divider()

                ZStack(alignment: .top) {
                    calendarPage(start: start, days: period.days, calendar: calendar)
                        .id(PageID(start: start, range: range))
                        .transition(pageTransition)
                }
                .clipped()
                .animation(pageAnimation, value: PageID(start: start, range: range))

                if range == .month && calendar.isDate(selectedDate, equalTo: start, toGranularity: .month) {
                    Button(action: onOpenDay) {
                        HStack {
                            Text("当天记录")
                            Spacer()
                            Text("\(store.entries(on: selectedDate).count) 条")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                        }
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private func metricFilters(_ counts: [CheckInKind: Int]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                if showsAssisted {
                    HStack(spacing: 6) {
                        Circle().fill(.pink).frame(width: 6, height: 6).accessibilityHidden(true)
                        Text("他人协助").font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button {
                    selectMetric(nil)
                } label: {
                    Label("全部指标", systemImage: kind == nil ? "checkmark.circle.fill" : "circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(kind == nil ? Color.flyMeAccent : Color.secondary)
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("显示所有指标")
                .accessibilityAddTraits(kind == nil ? .isSelected : [])
            }

            LazyVGrid(columns: metricColumns, spacing: 6) {
                ForEach(CheckInKind.allCases) { metric in
                    metricButton(metric, count: counts[metric, default: 0])
                }
            }
        }
    }

    private func metricButton(_ metric: CheckInKind, count: Int) -> some View {
        let selected = kind == metric
        let tint = metricTint(metric)
        let title = metric.displayTitle(discreetMode: discreetMode, coded: true)

        return Button {
            selectMetric(selected ? nil : metric)
        } label: {
            HStack(spacing: 5) {
                Circle().fill(tint)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 1)
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            .font(.caption2.weight(.semibold))
            .frame(minHeight: 32)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle)
        .controlSize(.small)
        .tint(selected ? tint : .secondary)
        .foregroundStyle(.primary)
        .accessibilityLabel(title)
        .accessibilityValue("\(count) 次")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func selectMetric(_ metric: CheckInKind?) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.20)) {
            kind = metric
        }
    }

    private func periodNavigation(start: Date, calendar: Calendar, days: Int, count: Int) -> some View {
        HStack(alignment: .center, spacing: 7) {
            VStack(alignment: .leading, spacing: 4) {
                Text(range.title(for: start, calendar: calendar))
                    .font(.title2.weight(.semibold).monospacedDigit())
                    .contentTransition(reduceMotion ? .opacity : .numericText())
                    .accessibilityAddTraits(.isHeader)
                Text("\(days) 天 · \(count) 次")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 2)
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
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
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

        return LazyVGrid(columns: dayColumns, spacing: 2) {
            ForEach(weekdays, id: \.self) { weekday in
                Text(weekday)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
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
        return Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.20)) {
                selectedDate = date
            }
        } label: {
            VStack(spacing: 2) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.subheadline.weight(selected || date == today ? .semibold : .regular).monospacedDigit())
                if count > 0 {
                    Text("\(count)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                }
            }
            .foregroundStyle(date == today ? Color.flyMeAccent : Color.primary)
            .padding(.bottom, kind == nil && count > 0 ? 4 : 0)
            .frame(maxWidth: .infinity)
            .frame(height: dayHeight)
            .background {
                RoundedRectangle(cornerRadius: 10)
                    .fill(monthDayColor(count))
            }
            .overlay {
                if selected || date == today {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.flyMeAccent.opacity(selected ? 0.94 : 0.52), lineWidth: 1.4)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .bottom) {
                if kind == nil && count > 0 {
                    HStack(spacing: 2) {
                        ForEach(CheckInKind.allCases) { metric in
                            Circle()
                                .fill(total.kinds[metric, default: 0] > 0 ? metricTint(metric) : .clear)
                                .frame(width: 3, height: 3)
                        }
                    }
                    .padding(.bottom, 4)
                }
            }
            .overlay(alignment: .topTrailing) {
                if showsAssisted && total.assisted > 0 {
                    Circle().fill(.pink).frame(width: 5, height: 5).padding(4)
                }
            }
            .opacity(date > today ? 0.40 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(date > today)
        .accessibilityLabel(date.formatted(.dateTime.year().month().day().weekday(.wide)))
        .accessibilityValue(accessibilityCounts(total.kinds, assisted: total.assisted))
        .accessibilityAddTraits(selected ? .isSelected : [])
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
                    Text("\(number)月").font(.caption.weight(.semibold))
                    Spacer(minLength: 0)
                    Text("\(count)").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                miniCalendar(totals)
            }
            .padding(8)
            .contentShape(.rect)
            .opacity(future ? 0.36 : 1)
        }
        .buttonStyle(.borderless)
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
                        Rectangle().fill(metricTint(metric).opacity(0.78))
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
        case 0: return .white.opacity(0.06)
        case 1: return tint.opacity(0.23)
        case 2: return tint.opacity(0.40)
        default: return tint.opacity(0.61)
        }
    }

    private func monthDayColor(_ count: Int) -> Color {
        guard count > 0 else { return .clear }
        return kind.map { metricTint($0).opacity(min(0.25, 0.07 * Double(count))) } ?? .white.opacity(0.065)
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
