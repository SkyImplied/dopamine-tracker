import SwiftUI

struct HistoryView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onCheckIn: (Date) -> Void
    @AppStorage("discreetMode") private var discreetMode = true
    @State private var selectedDate = Date.now
    @State private var visibleDate = Date.now
    @State private var showingRecordManager = false
    @State private var isScrolled = false

    private enum SectionID {
        case calendar
        case records
    }

    private var isSelectedToday: Bool {
        Calendar.autoupdatingCurrent.isDateInToday(selectedDate)
    }

    var body: some View {
        ZStack {
            AuroraBackground(accent: .purple)

            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        PageHeader(title: "历史") {
                            HStack(spacing: 8) {
                                HeaderCapsuleButton(title: "补记", symbol: "plus", tint: .flyMeAccent) {
                                    onCheckIn(min(selectedDate, .now))
                                }
                                HeaderCapsuleButton(title: "管理", symbol: "checklist") {
                                    showingRecordManager = true
                                }
                            }
                        }

                        HistoryOverview(store: store)

                        HistoryCalendar(
                            store: store,
                            discreetMode: discreetMode,
                            visibleDate: $visibleDate,
                            selectedDate: $selectedDate
                        ) {
                            go(to: .records, with: scroll)
                        }
                        .id(SectionID.calendar)

                        dayTimelineCard {
                            go(to: .calendar, with: scroll)
                        }
                        .id(SectionID.records)

                        HistoryDistribution(store: store, discreetMode: discreetMode)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 114)
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .onScrollGeometryChange(for: Bool.self) {
                    $0.contentOffset.y + $0.contentInsets.top > 10
                } action: { _, newValue in
                    isScrolled = newValue
                }
                .overlay(alignment: .top) {
                    TopStatusBarBlur(isVisible: isScrolled)
                }
            }
        }
        .sheet(isPresented: $showingRecordManager) {
            RecordManagerView()
        }
    }

    private func dayTimelineCard(onCalendar: @escaping () -> Void) -> some View {
        let entries = Array(store.entries(on: selectedDate))
        return GlassCard(padding: FlyMeSpace.lg, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 14) {
                ModuleHeader(
                    isSelectedToday ? "今日记录" : "当日记录",
                    subtitle: selectedDate.formatted(.dateTime.month().day().weekday(.wide)),
                    symbol: "list.bullet.rectangle.portrait.fill",
                    tint: .flyMeAccent
                ) {
                    StatusPill(text: "\(entries.count) 条", tint: .flyMeAccent)
                }

                HStack(alignment: .center, spacing: 8) {
                    DatePicker(
                        "日期",
                        selection: Binding(get: { selectedDate }, set: showDate),
                        in: ...Date.now,
                        displayedComponents: .date
                    )
                    .labelsHidden()

                    Spacer(minLength: 4)

                    if !isSelectedToday {
                        Button("回到今天") {
                            showDate(.now)
                            onCalendar()
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                    }

                    Button {
                        onCheckIn(min(selectedDate, .now))
                    } label: {
                        Label("补记", systemImage: "plus")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .tint(.flyMeAccent)
                }

                Divider().overlay(Color.flyMeHairline)

                if entries.isEmpty {
                    HStack(spacing: 12) {
                        ModuleIconBadge(symbol: "calendar.badge.plus", tint: .secondary, size: 34, cornerRadius: 11)
                        Text("暂无记录")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            timelineRow(
                                entry,
                                isFirst: index == 0,
                                isLast: index == entries.count - 1
                            )
                        }
                    }
                }
            }
        }
    }

    private func timelineRow(_ entry: CheckIn, isFirst: Bool, isLast: Bool) -> some View {
        let tint = entry.kind.displayTint(discreetMode: discreetMode)
        return HStack(alignment: .center, spacing: 10) {
            Text(entry.date, format: .dateTime.hour().minute())
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 42, alignment: .trailing)

            ZStack {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(isFirst ? .clear : Color.flyMeHairline)
                        .frame(width: 1.5)
                    Rectangle()
                        .fill(isLast ? .clear : Color.flyMeHairline)
                        .frame(width: 1.5)
                }
                Circle()
                    .fill(tint.opacity(0.22))
                    .frame(width: 16, height: 16)
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
            }
            .frame(width: 18)
            .accessibilityHidden(true)

            HStack(spacing: 10) {
                ModuleIconBadge(
                    symbol: entry.kind.displaySymbol(discreetMode: discreetMode),
                    tint: tint,
                    size: 32,
                    cornerRadius: 10
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.displayTitle(discreetMode: discreetMode))
                        .font(.subheadline.weight(.semibold))
                    if !entry.note.isEmpty {
                        Text(entry.note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.vertical, 5)
        }
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .contextMenu {
            Button("删除记录", systemImage: "trash", role: .destructive) { store.delete(entry) }
        }
    }

    private func showDate(_ date: Date) {
        selectedDate = date
        visibleDate = date
    }

    private func go(to section: SectionID, with scroll: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.34)) {
            scroll.scrollTo(section, anchor: .top)
        }
    }
}

private struct HistoryOverview: View {
    let store: CheckInStore

    var body: some View {
        HStack(spacing: 10) {
            BentoTile(value: store.entries.count.formatted(), label: "累计", symbol: "tray.full.fill", tint: .flyMeAccent, compact: true)
            BentoTile(value: store.recordedDays.formatted(), label: "天数", symbol: "calendar", tint: .cyan, compact: true)
            BentoTile(value: "\(store.redirectRate)%", label: "转移", symbol: "wind", tint: .flyMeMint, compact: true)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct HistoryDistribution: View {
    let store: CheckInStore
    let discreetMode: Bool

    var body: some View {
        let items = distributionItems
        if !items.isEmpty {
            let total = max(1, items.reduce(0) { $0 + $1.count })
            GlassCard(padding: 16, cornerRadius: 24) {
                VStack(alignment: .leading, spacing: 14) {
                    ModuleHeader("分布", symbol: "chart.bar.fill", tint: .purple) {
                        StatusPill(text: "\(total)", tint: .purple)
                    }

                    GeometryReader { geo in
                        let gap: CGFloat = 3
                        let available = max(0, geo.size.width - CGFloat(max(0, items.count - 1)) * gap)
                        HStack(spacing: gap) {
                            ForEach(items) { item in
                                let fraction = Double(item.count) / Double(total)
                                Capsule()
                                    .fill(item.color)
                                    .frame(width: max(6, available * fraction))
                            }
                        }
                    }
                    .frame(height: 9)
                    .accessibilityHidden(true)

                    LazyVGrid(columns: [.init(.flexible(), spacing: 8), .init(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(items) { item in
                            let percent = Int((Double(item.count) / Double(total) * 100).rounded())
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(item.color)
                                    .frame(width: 8, height: 8)
                                Text(item.title)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Spacer(minLength: 4)
                                Text("\(item.count)")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                Text("\(percent)%")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 9)
                            .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    private var distributionItems: [HistoryDistributionItem] {
        var visible: [HistoryDistributionItem] = []
        var privateCount = 0
        for (kind, count) in store.kindCounts {
            if discreetMode && kind.isSensitive {
                privateCount += count
            } else {
                visible.append(HistoryDistributionItem(id: kind.rawValue, title: kind.title,
                                                       count: count, color: kind.tint))
            }
        }
        if privateCount > 0 {
            visible.append(HistoryDistributionItem(id: "private", title: "私密", count: privateCount, color: .purple))
        }
        return visible
    }
}

private struct HistoryDistributionItem: Identifiable {
    let id: String
    let title: String
    let count: Int
    let color: Color
}

private struct RecordManagerView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("discreetMode") private var discreetMode = true
    @State private var selectedIDs: Set<UUID> = []
    @State private var filterKind: CheckInKind?
    @State private var confirmingDeletion = false

    private var visibleEntries: [CheckIn] {
        guard let filterKind else { return store.entries }
        return store.entries.filter { $0.kind == filterKind }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()

                if store.entries.isEmpty {
                    ContentUnavailableView("暂无记录", systemImage: "tray", description: Text("开始记录后可在这里批量筛选与管理"))
                } else {
                    VStack(spacing: 0) {
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                FilterChip(
                                    title: "全部",
                                    count: store.entries.count,
                                    tint: .flyMeAccent,
                                    selected: filterKind == nil
                                ) {
                                    filterKind = nil
                                }
                                ForEach(CheckInKind.allCases) { kind in
                                    let count = store.entries.count { $0.kind == kind }
                                    if count > 0 {
                                        FilterChip(
                                            title: kind.displayTitle(discreetMode: discreetMode, coded: true),
                                            count: count,
                                            tint: kind.displayTint(discreetMode: discreetMode),
                                            selected: filterKind == kind
                                        ) {
                                            filterKind = filterKind == kind ? nil : kind
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                        }
                        .scrollIndicators(.hidden)

                        List {
                            Section {
                                ForEach(visibleEntries) { entry in
                                    Button {
                                        toggle(entry.id)
                                    } label: {
                                        HStack(spacing: 12) {
                                            Image(systemName: selectedIDs.contains(entry.id) ? "checkmark.circle.fill" : "circle")
                                                .font(.title3)
                                                .foregroundStyle(selectedIDs.contains(entry.id) ? displayTint(for: entry) : .secondary)

                                            ModuleIconBadge(
                                                symbol: displaySymbol(for: entry),
                                                tint: displayTint(for: entry),
                                                size: 32,
                                                cornerRadius: 10
                                            )

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(displayTitle(for: entry))
                                                    .font(.subheadline.weight(.semibold))
                                                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                                                    .font(.caption2.monospacedDigit())
                                                    .foregroundStyle(.secondary)
                                            }

                                            Spacer()
                                        }
                                        .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain)
                                    .listRowBackground(Color.flyMeSurface)
                                }
                            } header: {
                                Text(selectedIDs.isEmpty ? "共 \(visibleEntries.count) 条" : "已选 \(selectedIDs.count) / \(visibleEntries.count) 条")
                            }
                        }
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .navigationTitle("管理记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(allSelected ? "取消全选" : "全选当前") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            let visibleIDs = Set(visibleEntries.map(\.id))
                            if allSelected {
                                selectedIDs.subtract(visibleIDs)
                            } else {
                                selectedIDs.formUnion(visibleIDs)
                            }
                        }
                    }
                    .disabled(visibleEntries.isEmpty)
                }
                ToolbarItem(placement: .bottomBar) {
                    Button(role: .destructive) {
                        confirmingDeletion = true
                    } label: {
                        Label(
                            selectedIDs.isEmpty ? "选择要删除的记录" : "删除已选 \(selectedIDs.count) 条",
                            systemImage: "trash.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.red)
                    .disabled(selectedIDs.isEmpty)
                }
            }
            .alert("删除已选记录？", isPresented: $confirmingDeletion) {
                Button("取消", role: .cancel) {}
                Button("删除 \(selectedIDs.count) 条", role: .destructive) {
                    store.delete(ids: selectedIDs)
                    selectedIDs.removeAll()
                }
            } message: {
                Text("删除后无法撤销，请确认操作。")
            }
        }
    }

    private var allSelected: Bool {
        !visibleEntries.isEmpty && visibleEntries.allSatisfy { selectedIDs.contains($0.id) }
    }

    private func toggle(_ id: UUID) {
        withAnimation(.easeInOut(duration: 0.18)) {
            if selectedIDs.contains(id) {
                selectedIDs.remove(id)
            } else {
                selectedIDs.insert(id)
            }
        }
    }

    private func displayTitle(for entry: CheckIn) -> String {
        entry.displayTitle(discreetMode: discreetMode)
    }

    private func displaySymbol(for entry: CheckIn) -> String {
        entry.kind.displaySymbol(discreetMode: discreetMode)
    }

    private func displayTint(for entry: CheckIn) -> Color {
        entry.kind.displayTint(discreetMode: discreetMode)
    }
}
