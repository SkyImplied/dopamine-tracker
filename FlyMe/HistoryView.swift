import SwiftUI

struct HistoryView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onCheckIn: () -> Void
    @AppStorage("discreetMode") private var discreetMode = true
    @State private var selectedDate = Date.now
    @State private var visibleDate = Date.now
    @State private var showingRecordManager = false
    @State private var isScrolled = false

    private enum SectionID {
        case calendar
        case records
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    HistoryCalendar(store: store, discreetMode: discreetMode,
                                    visibleDate: $visibleDate, selectedDate: $selectedDate) {
                        go(to: .records, with: scroll)
                    }
                    .id(SectionID.calendar)

                    historyTimeline {
                        go(to: .calendar, with: scroll)
                    }
                    .id(SectionID.records)
                    HistoryOverview(store: store)
                    HistoryDistribution(store: store, discreetMode: discreetMode)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 108)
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
        .sheet(isPresented: $showingRecordManager) {
            RecordManagerView()
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            PageHeader(title: "历史")
            PageActions {
                PageAction(title: "补记", symbol: "plus", prominent: true, action: onCheckIn)
                PageAction(title: "管理记录", symbol: "checklist") { showingRecordManager = true }
            }
        }
    }

    private func historyTimeline(onCalendar: @escaping () -> Void) -> some View {
        let entries = store.entries(on: selectedDate)
        return VStack(alignment: .leading, spacing: 11) {
            Text("当天记录").font(.headline).accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                DatePicker(
                    "跳转日期",
                    selection: Binding(get: { selectedDate }, set: showDate),
                    in: ...Date.now,
                    displayedComponents: .date
                )
                .labelsHidden()
                Spacer(minLength: 3)
                Button("今天") {
                    showDate(.now)
                    onCalendar()
                }
                .buttonStyle(.bordered)
            }

            if entries.isEmpty {
                Text("暂无记录")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 11)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(entries) { entry in
                        timelineRow(entry)
                    }
                }
            }
        }
    }

    private func timelineRow(_ entry: CheckIn) -> some View {
        let tint = entry.kind.displayTint(discreetMode: discreetMode)
        return VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 11) {
                Text(entry.date, format: .dateTime.hour().minute())
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 48, alignment: .leading)
                    .layoutPriority(1)
                Circle().fill(tint).frame(width: 7, height: 7)
                    .padding(.top, 6)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(entry.displayTitle(discreetMode: discreetMode))
                        .font(.callout.weight(.semibold))
                    if !entry.note.isEmpty {
                        Text(entry.note)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 12)
            .contentShape(.rect)
            .accessibilityElement(children: .combine)
            .contextMenu {
                Button("删除记录", systemImage: "trash", role: .destructive) { store.delete(entry) }
            }
            Divider().overlay(.white.opacity(0.06))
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
        GlassCard {
            HStack(spacing: 8) {
                metric(store.entries.count.formatted(), title: "累计记录")
                Divider().frame(height: 32)
                metric(store.recordedDays.formatted(), title: "记录天数")
                Divider().frame(height: 32)
                metric("\(store.redirectRate)%", title: "转移率")
            }
        }
    }

    private func metric(_ value: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.title2.weight(.medium).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct HistoryDistribution: View {
    let store: CheckInStore
    let discreetMode: Bool
    @State private var expanded = false

    var body: some View {
        let items = distributionItems
        if !items.isEmpty {
            let maximum = items.map(\.count).max() ?? 1
            GlassCard {
                DisclosureGroup("记录类型分布", isExpanded: $expanded) {
                    VStack(spacing: 12) {
                        ForEach(items) { item in
                            VStack(alignment: .leading, spacing: 5) {
                                LabeledContent(item.title, value: item.count.formatted())
                                ProgressView(value: Double(item.count), total: Double(maximum))
                                    .tint(item.color)
                                    .accessibilityHidden(true)
                            }
                            .font(.subheadline)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.top, 10)
                }
                .font(.headline)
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
            visible.append(HistoryDistributionItem(id: "private", title: "私密记录", count: privateCount, color: .purple))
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
    @State private var confirmingDeletion = false

    var body: some View {
        NavigationStack {
            Group {
                if store.entries.isEmpty {
                    ContentUnavailableView(
                        "暂无历史记录",
                        systemImage: "tray"
                    )
                } else {
                    List {
                        Section {
                            ForEach(store.entries) { entry in
                                Button {
                                    toggle(entry.id)
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: selectedIDs.contains(entry.id) ? "checkmark.circle.fill" : "circle")
                                            .font(.title3)
                                            .foregroundStyle(selectedIDs.contains(entry.id) ? entry.kind.tint : .secondary)

                                        Image(systemName: displaySymbol(for: entry))
                                            .foregroundStyle(displayTint(for: entry))
                                            .frame(width: 30)

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(displayTitle(for: entry))
                                                .font(.subheadline.weight(.medium))
                                            Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }

                                        Spacer()
                                    }
                                    .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                            }
                        } header: {
                            Text("共 \(store.entries.count) 条记录")
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("管理历史记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(allSelected ? "取消全选" : "全选") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedIDs = allSelected ? [] : Set(store.entries.map(\.id))
                        }
                    }
                    .disabled(store.entries.isEmpty)
                }
                ToolbarItem(placement: .bottomBar) {
                    Button(role: .destructive) {
                        confirmingDeletion = true
                    } label: {
                        Label(
                            selectedIDs.isEmpty ? "选择要删除的记录" : "删除已选 \(selectedIDs.count) 条记录",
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
                Text("此操作无法撤销。")
            }
        }
    }

    private var allSelected: Bool {
        !store.entries.isEmpty && selectedIDs.count == store.entries.count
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

