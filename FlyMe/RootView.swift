import Charts
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum CheckInMode: Equatable {
    case now
    case past
}

private enum CheckInPresentation: Identifiable {
    case categories(CheckInMode, Date)
    case masturbation(CheckInMode, Date)

    var id: Int {
        switch self {
        case .categories: 0
        case .masturbation: 1
        }
    }
}

struct RootView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(CheckInLocationStore.self) private var locationStore
    @Environment(CompanionStore.self) private var companion
    @AppStorage("haptics") private var haptics = true
    @State private var selectedTab = 0
    @State private var showingAI = false
    @State private var isCompanionCheckIn = false
    @State private var checkInPresentation: CheckInPresentation?
    @State private var nextCheckInPresentation: CheckInPresentation?
    @State private var saveFeedback = 0
    @State private var successKind: CheckInKind?
    @State private var scoreAlert: ScoreAlert?
    @State private var pendingScoreAlert: ScoreAlert?
    @State private var pendingPetCheckIn: CheckIn?
    @State private var pendingPetCheckInFromCompanion = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                AuroraBackground()

                TabView(selection: $selectedTab) {
                    DashboardView(
                        onCheckIn: { checkInPresentation = .categories(.now, .now) },
                        onOpenAI: openAI,
                        onCompanionCheckIn: {
                            isCompanionCheckIn = true
                            checkInPresentation = .categories(.now, .now)
                        },
                        isActive: selectedTab == 0 && !showingAI
                            && checkInPresentation == nil && successKind == nil && scoreAlert == nil
                    )
                        .tag(0)
                        .tabItem { Label("今天", systemImage: "circle.grid.2x2.fill") }

                    InsightsView()
                        .tag(1)
                        .tabItem { Label("趋势", systemImage: "chart.xyaxis.line") }

                    HistoryView(onCheckIn: { checkInPresentation = .categories(.past, .now) })
                        .tag(2)
                        .tabItem { Label("历史", systemImage: "calendar") }

                    FriendsView()
                        .tag(4)
                        .tabItem { Label("好友", systemImage: "person.2") }

                    SettingsView()
                        .tag(3)
                        .tabItem { Label("设置", systemImage: "slider.horizontal.3") }
                }
                .tint(.flyMeAccent)
                .tabBarMinimizeBehavior(.never)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.topSafeAreaInset, geometry.safeAreaInsets.top)
        }
        .overlay {
            successOverlay
        }
        .overlay {
            scoreCareOverlay
        }
        .sheet(item: $checkInPresentation, onDismiss: presentNextCheckInSheet) { presentation in
            checkInSheet(presentation)
                .presentationBackground {
                    Color(red: 0.036, green: 0.041, blue: 0.071)
                        .overlay {
                            LinearGradient(
                                colors: [Color(red: 0.09, green: 0.10, blue: 0.17), .clear],
                                startPoint: .topTrailing, endPoint: .bottomLeading
                            )
                        }
                }
        }
        .sensoryFeedback(.success, trigger: saveFeedback) { _, _ in haptics }
        .fullScreenCover(isPresented: $showingAI, onDismiss: showPetCheckIn) {
            AIView(onReturnHome: closeAI) { entry in
                pendingPetCheckIn = entry
                pendingPetCheckInFromCompanion = false
            }
        }
    }

    @ViewBuilder
    private func checkInSheet(_ presentation: CheckInPresentation) -> some View {
        switch presentation {
        case let .categories(mode, date):
            CheckInSheet(mode: mode, date: date) { kind, selectedDate in
                if kind == .masturbation {
                    replaceCheckInSheet(with: .masturbation(mode, selectedDate))
                } else {
                    record(kind, mode: mode, date: selectedDate)
                }
            }
        case let .masturbation(mode, date):
            MasturbationChoiceView {
                replaceCheckInSheet(with: .categories(mode, date))
            } onSelect: { subtype in
                record(.masturbation, mode: mode, date: date, subtype: subtype)
            }
        }
    }

    private func replaceCheckInSheet(with presentation: CheckInPresentation) {
        guard nextCheckInPresentation == nil else { return }
        nextCheckInPresentation = presentation
        checkInPresentation = nil
    }

    private func presentNextCheckInSheet() {
        guard let nextCheckInPresentation else {
            isCompanionCheckIn = false
            return
        }
        self.nextCheckInPresentation = nil
        checkInPresentation = nextCheckInPresentation
    }

    private func record(_ kind: CheckInKind, mode: CheckInMode, date: Date, subtype: MasturbationSubtype? = nil) {
        guard checkInPresentation != nil else { return }
        let entry = CheckIn(kind: kind, date: mode == .now ? .now : date, subtype: subtype)
        let alert = store.add([entry])
        if mode == .now {
            locationStore.capture(for: entry, account: store.activeCloudKey)
            pendingPetCheckIn = entry
            pendingPetCheckInFromCompanion = isCompanionCheckIn
        }
        isCompanionCheckIn = false
        saveFeedback += 1
        presentCheckInSuccess(kind: kind, alert: alert)
        checkInPresentation = nil
    }

    @ViewBuilder
    private var successOverlay: some View {
        if let successKind {
            CheckInSuccessView(kind: successKind) {
                finishSuccess()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .transition(.opacity)
            .zIndex(10)
        }
    }

    @ViewBuilder
    private var scoreCareOverlay: some View {
        if let scoreAlert, successKind == nil {
            ScoreCareView(alert: scoreAlert) {
                withAnimation(.easeOut(duration: 0.22)) {
                    self.scoreAlert = nil
                }
                showPetCheckIn()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .transition(.opacity)
            .zIndex(11)
        }
    }

    private func openAI() {
        selectedTab = 0
        showingAI = true
    }

    private func closeAI() {
        selectedTab = 0
        showingAI = false
    }

    private func finishSuccess() {
        withAnimation(.easeOut(duration: 0.25)) {
            successKind = nil
        }
        guard let pendingScoreAlert else { showPetCheckIn(); return }
        self.pendingScoreAlert = nil
        withAnimation(.easeIn(duration: 0.3).delay(0.15)) {
            scoreAlert = pendingScoreAlert
        }
    }

    private func showPetCheckIn() {
        guard let entry = pendingPetCheckIn else { return }
        pendingPetCheckIn = nil
        let rhythm = store.companionRhythm(since: companion.wallet.firstDay)
        companion.announceCheckIn(entry, withCompanion: pendingPetCheckInFromCompanion,
                                  disruption: rhythm.todayDisruption == entry.date)
    }

    private func presentCheckInSuccess(kind: CheckInKind, alert: ScoreAlert?) {
        pendingScoreAlert = alert
        withAnimation(.easeIn(duration: 0.25)) {
            successKind = kind
        }
    }
}

struct DashboardView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(CompanionStore.self) private var companion
    let onCheckIn: () -> Void
    let onOpenAI: () -> Void
    let onCompanionCheckIn: () -> Void
    let isActive: Bool
    @AppStorage("displayName") private var displayName = ""
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize = 44.0
    @State private var appeared = false
    @State private var isScrolled = false
    @State private var showingScoreDetails = false
    @State private var showingCompanionShop = false
    @State private var showingCompanionModel = false
    @State private var composing = false
    @State private var coolingDown: CheckIn?

    private var petVisible: Bool {
        isActive && !showingCompanionShop && !showingScoreDetails && !showingCompanionModel && coolingDown == nil
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 18) {
                        TimelineView(.everyMinute) { context in
                            PageHeader(title: Self.greeting(at: context.date, name: displayName))
                        }
                        hero
                        PageActions {
                            PageAction(title: "记录此刻", symbol: "plus", prominent: true, action: onCheckIn)
                            PageAction(title: "智能助手", symbol: "sparkles", prominent: true,
                                       accent: Color(red: 0.47, green: 0.83, blue: 0.74), action: onOpenAI)
                        }
                        CompanionCard(
                            onShop: { showingCompanionShop = true },
                            onChat: {
                                if !composing { companion.askToChat() }
                            },
                            onCheckIn: onCompanionCheckIn
                        )
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 110)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 16)
                }
                .scrollIndicators(.hidden)
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentOffset.y + geometry.contentInsets.top > 10
                } action: { _, newValue in
                    isScrolled = newValue
                }
                .overlay(alignment: .top) {
                    TopStatusBarBlur(isVisible: isScrolled)
                }
                .background(.clear)
                .overlay {
                    CompanionPetOverlay(
                        isActive: petVisible,
                        isComposing: composing,
                        onStartChat: { composing = true },
                        onCooldown: { coolingDown = companion.coolDownEntry(in: store.entries) }
                    )
                }
                if petVisible && composing {
                    CompanionInlineComposer(
                        onClose: { composing = false },
                        onSettings: { showingCompanionModel = true }
                    )
                }
            }
            .onChange(of: petVisible) { _, visible in
                if !visible {
                    if !showingCompanionModel { composing = false }
                    if companion.bubble?.action == .chatInvitation { companion.clearBubble() }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                withAnimation(.easeOut(duration: 0.6)) { appeared = true }
            }
            .sheet(isPresented: $showingCompanionShop, onDismiss: companion.refreshBubbleOnReturn) {
                CompanionShopView()
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showingCompanionModel) {
                AISettingsView(companionVoice: companion.voiceSettings)
                    .environment(companion.modelSettings)
            }
            .sheet(item: $coolingDown, onDismiss: companion.refreshBubbleOnReturn) { entry in
                CompanionCooldownView(entry: entry)
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $showingScoreDetails) {
                ScoreExplanationView()
                    .presentationDetents([.large])
                    .presentationBackground(.ultraThinMaterial)
            }
        }
    }

    static func greeting(at date: Date, name: String, calendar: Calendar = .autoupdatingCurrent) -> String {
        let hour = calendar.component(.hour, from: date)
        let salutation: String
        switch hour {
        case 5..<12: salutation = "早上好"
        case 12..<18: salutation = "下午好"
        default: salutation = "晚上好"
        }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? salutation : "\(salutation)，\(name)"
    }

    private var hero: some View {
        let score = store.score
        let band = ScoreBand.band(for: score)
        return GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    showingScoreDetails = true
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("自律指数", systemImage: "gauge.with.needle")
                                .font(.headline)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }

                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline) {
                                scoreValue(score)
                                Spacer(minLength: 8)
                                scoreBandLabel(band)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                scoreValue(score)
                                scoreBandLabel(band)
                            }
                        }

                        Gauge(value: Double(score), in: 0...100) {
                            EmptyView()
                        }
                        .gaugeStyle(.accessoryLinearCapacity)
                        .tint(band.tint)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("自律指数")
                .accessibilityValue("\(score) 分，\(band.title)")
                .accessibilityHint("查看评分明细")

                Divider()
                HStack(alignment: .top) {
                    scoreMetric("稳定节奏", value: "\(store.stableDays) 天")
                    scoreMetric("成功转移率", value: "\(store.redirectRate)%")
                }
            }
        }
    }

    private func scoreValue(_ score: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(score.formatted())
                .font(.system(size: scoreSize, weight: .semibold, design: .rounded).monospacedDigit())
                .contentTransition(.numericText())
            Text("/ 100")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func scoreBandLabel(_ band: ScoreBand) -> some View {
        Label(band.title, systemImage: band.symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(band.tint)
            .fixedSize(horizontal: true, vertical: false)
    }

    private func scoreMetric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.headline.monospacedDigit())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct ScoreExplanationView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("discreetMode") private var discreetMode = true

    var body: some View {
        let breakdown = store.scoreBreakdown
        let currentBand = ScoreBand.band(for: breakdown.score)

        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("评分明细").font(.title3.weight(.semibold))
                            formulaRow("基础分", ScoreBreakdown.baseScore.formatted(), .cyan)
                            formulaRow("成功转移", signed(breakdown.redirectionSupport), .mint)
                            formulaRow(takeoffLabel, signed(breakdown.takeoffAdjustment), breakdown.takeoffAdjustment < 0 ? .orange : .mint)
                            formulaRow(contentLabel, signed(-breakdown.explicitContentImpact), .orange)
                            Divider().opacity(0.18)
                            formulaRow("当前分数", "\(breakdown.score) / 100", .white)
                        }
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 13) {
                            Text("分数区间").font(.title3.weight(.semibold))
                            ForEach(ScoreBand.allCases) { band in
                                HStack(spacing: 10) {
                                    Image(systemName: band.symbol)
                                        .foregroundStyle(band.tint)
                                        .frame(width: 28)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(band.title)
                                            .font(.subheadline.weight(.semibold))
                                        Text(band.rangeLabel)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if band == currentBand {
                                        Text("当前")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(band.tint)
                                    }
                                }
                            }
                        }
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 13) {
                            Text("怎样计分").font(.title3.weight(.semibold))
                            ruleRow("近 \(ScoreBreakdown.windowDays) 天", "越早的记录影响越小。")
                            ruleRow(takeoffLabel, "首次计 0 分。间隔约 \(ScoreBreakdown.takeoffGapHours) 小时以上，且 \(ScoreBreakdown.takeoffWindowDays) 天内不超过 \(ScoreBreakdown.takeoffLimit) 次，可加分。过密则逐步扣分。")
                            ruleRow(contentLabel, "同日重复的影响递减，多天反复记录影响更大。")
                            ruleRow("成功转移", "每日可加分，同日重复加分递减。")
                            ruleRow("只做记录", categoryNames([.urge, .intimacy, .nocturnalEmission]))
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("自律指数")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func formulaRow(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(color)
        }
    }

    private func ruleRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(detail).font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func categoryNames(_ kinds: [CheckInKind]) -> String {
        kinds.map { $0.displayTitle(discreetMode: discreetMode, coded: true) }.joined(separator: "、")
    }

    private var takeoffLabel: String { discreetMode ? "\(categoryNames([.masturbation]))节奏" : "起飞节奏" }
    private var contentLabel: String { categoryNames([.explicitContent]) }

    private func signed(_ value: Double) -> String {
        guard value != 0 else { return "0" }
        return value.formatted(.number.sign(strategy: .always()).precision(.fractionLength(0...1)))
    }
}

private struct CheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("discreetMode") private var discreetMode = true
    @ScaledMetric(relativeTo: .headline) private var categoryHeight = 96.0
    @ScaledMetric(relativeTo: .title2) private var categoryIconSize = 44.0
    @State private var selectedDate: Date
    @State private var menuHeight: CGFloat?
    let mode: CheckInMode
    let onSelect: (CheckInKind, Date) -> Void

    init(mode: CheckInMode, date: Date, onSelect: @escaping (CheckInKind, Date) -> Void) {
        self.mode = mode
        _selectedDate = State(initialValue: date)
        self.onSelect = onSelect
    }

    var body: some View {
        checkInForm
            .presentationDetents([.height(menuHeight ?? (mode == .now ? 420 : 500))])
    }

    private var checkInForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    Text(mode == .now ? "记录" : "补记")
                        .font(.largeTitle.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("取消记录", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(.large)
                }

                if mode == .past {
                    DatePicker(
                        "记录时间",
                        selection: $selectedDate,
                        in: ...Date.now,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .font(.subheadline.weight(.medium))
                    .padding(14)
                    .background(.thinMaterial, in: .rect(cornerRadius: 18))
                }

                GlassEffectContainer(spacing: 8) {
                    let columns = Array(repeating: GridItem(.flexible(), spacing: 12),
                                        count: typeSize.isAccessibilitySize ? 1 : 2)
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(CheckInKind.allCases) { kind in
                            kindButton(kind)
                        }
                    }
                }
            }
            .padding(20)
            .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded(.up) } action: { newHeight in
                if newHeight > 0 { menuHeight = newHeight }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func kindButton(_ kind: CheckInKind) -> some View {
        let tint = kind.displayTint(discreetMode: discreetMode)
        return Button {
            onSelect(kind, selectedDate)
        } label: {
            VStack(spacing: 8) {
                Image(systemName: kind.displaySymbol(discreetMode: discreetMode))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: categoryIconSize, height: categoryIconSize)
                    .accessibilityHidden(true)
                Text(kind.displayTitle(discreetMode: discreetMode, coded: true))
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: categoryHeight)
            .glassEffect(.clear.interactive(), in: .rect(cornerRadius: 22))
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
    }
}

struct InsightsView: View {
    @Environment(CheckInStore.self) private var store
    @AppStorage("discreetMode") private var discreetMode = true
    @State private var range: TrendRange = .week
    @State private var selectedMetrics: Set<TrendMetric> = [.masturbation, .intimacy]
    @State private var isScrolled = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 18) {
                    PageHeader(title: "趋势")

                    DisciplineMapCard()

                    Picker("时间范围", selection: $range) {
                        ForEach(TrendRange.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    GlassCard {
                        VStack(alignment: .leading, spacing: 20) {
                            Text("记录次数")
                                .font(.title3.weight(.semibold))
                            LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 9) {
                                let totals = store.trendTotals(range: range)
                                ForEach(TrendMetric.allCases) { metric in
                                    metricToggle(metric, count: totals[metric.kind, default: 0])
                                }
                            }

                            TrendChartView(points: trendPoints, range: range, discreetMode: discreetMode)
                                .id(range)
                                .transition(.opacity.combined(with: .scale(scale: 0.98)))
                                .animation(.spring(duration: 0.65, bounce: 0.14), value: range)
                                .animation(.spring(duration: 0.55, bounce: 0.12), value: selectedMetrics)

                        }
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("自律指数")
                                .font(.title3.weight(.semibold))
                            ScoreTrendChartView(points: scoreTrendPoints, range: range)
                                .id(range)
                                .transition(.opacity.combined(with: .scale(scale: 0.98)))
                                .animation(.spring(duration: 0.65, bounce: 0.14), value: range)
                        }
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("本周洞察").font(.title3.weight(.semibold))
                            insightRow("稳定节奏", "\(store.stableDays) 天", "sparkles", .cyan)
                            insightRow("冲动转移率", "\(store.redirectRate)%", "wind", .mint)
                            insightRow("本周记录", "\(store.weeklyCount) 次", "square.and.pencil", .purple)
                        }
                    }

                }
                .padding(16)
                .padding(.bottom, 110)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > 10
            } action: { _, newValue in
                isScrolled = newValue
            }
            .overlay(alignment: .top) {
                TopStatusBarBlur(isVisible: isScrolled)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var trendPoints: [TrendPoint] {
        store.trendPoints(range: range, metrics: selectedMetrics)
    }

    private var scoreTrendPoints: [ScoreTrendPoint] {
        store.scoreTrendPoints(range: range)
    }

    private func metricToggle(_ metric: TrendMetric, count: Int) -> some View {
        let selected = selectedMetrics.contains(metric)
        return Button {
            withAnimation(.spring(duration: 0.5, bounce: 0.18)) {
                if selected {
                    guard selectedMetrics.count > 1 else { return }
                    selectedMetrics.remove(metric)
                } else {
                    selectedMetrics.insert(metric)
                }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: selected ? "checkmark.circle.fill" : metric.displaySymbol(discreetMode: discreetMode))
                    .foregroundStyle(metric.displayTint(discreetMode: discreetMode))
                    .contentTransition(.symbolEffect(.replace))
                Text(metric.displayTitle(discreetMode: discreetMode))
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Text(count.formatted())
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 48)
            .background(metric.displayTint(discreetMode: discreetMode).opacity(selected ? 0.14 : 0.035), in: .rect(cornerRadius: 15))
            .overlay {
                RoundedRectangle(cornerRadius: 15)
                    .stroke(metric.displayTint(discreetMode: discreetMode).opacity(selected ? 0.45 : 0.08), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(selected ? "取消显示" : "显示")\(metric.displayTitle(discreetMode: discreetMode))趋势")
        .accessibilityValue("\(count) 次")
    }

    private func insightRow(_ title: String, _ value: String, _ symbol: String, _ color: Color) -> some View {
        HStack {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.14), in: .circle)
            Text(title)
            Spacer()
            Text(value).font(.headline.monospacedDigit())
        }
        .padding(.vertical, 4)
    }
}

private struct TrendChartView: View {
    let points: [TrendPoint]
    let range: TrendRange
    let discreetMode: Bool

    var body: some View {
        Chart(points) { point in
            LineMark(
                x: .value("日期", point.date),
                y: .value("次数", point.value),
                series: .value("指标", point.metric.displayTitle(discreetMode: discreetMode))
            )
            .foregroundStyle(point.metric.displayTint(discreetMode: discreetMode))
            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            .interpolationMethod(.catmullRom)

            PointMark(
                x: .value("日期", point.date),
                y: .value("次数", point.value)
            )
            .foregroundStyle(point.metric.displayTint(discreetMode: discreetMode))
            .symbolSize(range == .year ? 12 : 24)
        }
        .chartYAxis {
            AxisMarks(position: .leading) {
                AxisGridLine().foregroundStyle(.white.opacity(0.08))
                AxisValueLabel()
            }
        }
        .chartLegend(.hidden)
        .frame(height: 250)
    }
}

private struct ScoreTrendChartView: View {
    let points: [ScoreTrendPoint]
    let range: TrendRange

    var body: some View {
        Chart(points) { point in
            AreaMark(
                x: .value("日期", point.date),
                y: .value("得分", point.score)
            )
            .foregroundStyle(
                LinearGradient(colors: [.cyan.opacity(0.28), .purple.opacity(0.02)], startPoint: .top, endPoint: .bottom)
            )

            LineMark(
                x: .value("日期", point.date),
                y: .value("得分", point.score)
            )
            .foregroundStyle(.cyan)
            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            .interpolationMethod(.catmullRom)

            PointMark(
                x: .value("日期", point.date),
                y: .value("得分", point.score)
            )
            .foregroundStyle(.white)
            .symbolSize(range == .year ? 14 : 26)
        }
        .chartYScale(domain: 25...100)
        .chartYAxis {
            AxisMarks(values: [40, 60, 80, 100]) {
                AxisGridLine().foregroundStyle(.white.opacity(0.08))
                AxisValueLabel()
            }
        }
        .frame(height: 230)
    }
}

struct SettingsView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(CompanionStore.self) private var companion
    @State private var showingCompanionSettings = false
    @AppStorage("displayName") private var displayName = ""
    @AppStorage("discreetMode") private var discreetMode = true
    @AppStorage("haptics") private var haptics = true
    @AppStorage("soundEffects") private var soundEffects = true
    @State private var exportingBackup = false
    @State private var importingBackup = false
    @State private var importInProgress = false
    @State private var backupMessage: String?
    @State private var isScrolled = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    PageHeader(title: "设置")

                    CloudAccountSettingsLink()

                    Button {
                        showingCompanionSettings = true
                    } label: {
                        GlassCard {
                            HStack {
                                settingLabel("虚拟人物大模型", symbol: "bubble.left.and.text.bubble.right")
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    GlassCard {
                        LabeledContent {
                            TextField("用户名", text: $displayName, prompt: Text("未设置"))
                                .textContentType(.nickname)
                                .multilineTextAlignment(.trailing)
                                .submitLabel(.done)
                                .onSubmit {
                                    displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
                                }
                        } label: {
                            settingLabel("用户名", symbol: "person.crop.circle")
                        }
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 14) {
                            settingLabel("手动备份与导入", symbol: "doc.on.doc")
                                .font(.headline)

                            PageActions {
                                PageAction(title: "备份记录", symbol: "arrow.up.doc") { exportingBackup = true }
                                    .disabled(importInProgress)
                                PageAction(title: "导入记录", symbol: "arrow.down.doc") { importingBackup = true }
                                    .disabled(importInProgress)
                            }

                            if let backupMessage {
                                Text(backupMessage)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    GlassCard {
                        VStack(spacing: 0) {
                            settingToggle("低调显示", symbol: "eye.slash", value: $discreetMode)
                            Divider()
                            settingToggle("触感反馈", symbol: "hand.tap", value: $haptics)
                            Divider()
                            settingToggle("记录音效", symbol: "speaker.wave.2", value: $soundEffects)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 108)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > 10
            } action: { _, newValue in
                isScrolled = newValue
            }
            .overlay(alignment: .top) {
                TopStatusBarBlur(isVisible: isScrolled)
            }
            .navigationTitle("设置")
            .toolbar(.hidden, for: .navigationBar)
            .fileExporter(
                isPresented: $exportingBackup,
                document: store.backupDocument(),
                contentType: .json,
                defaultFilename: "清醒记录备份"
            ) { result in
                backupMessage = result.isSuccess ? "备份已保存" : "未能保存备份"
            }
        }
        .sheet(isPresented: $showingCompanionSettings) {
            AISettingsView(companionVoice: companion.voiceSettings)
                .environment(companion.modelSettings)
        }
        .sheet(isPresented: $importingBackup) {
            BackupFilePicker { result in
                importingBackup = false
                if let result { importBackup(result) }
            }
        }
    }

    private func importBackup(_ result: Result<URL, CheckInImportError>) {
        guard !importInProgress else { return }
        guard case .success(let url) = result else {
            backupMessage = CheckInImportError.unreadableFile.errorDescription
            return
        }

        let destinationAccount = store.activeCloudKey
        importInProgress = true
        backupMessage = "正在导入…"
        Task { @MainActor in
            defer { importInProgress = false }
            do {
                let backup = try await CheckInImportResult.readCopy(from: url)
                guard destinationAccount == store.activeCloudKey else {
                    backupMessage = "账号已切换，请重新选择备份文件。"
                    return
                }
                let added = store.restoreBackup(backup.entries)
                let summary = added > 0 ? "已导入 \(added) 条记录" : "没有新增记录"
                backupMessage = backup.skipped > 0
                    ? "\(summary)，跳过 \(backup.skipped) 条无法识别的记录"
                    : summary
            } catch {
                backupMessage = (error as? CheckInImportError)?.errorDescription
                    ?? CheckInImportError.unreadableFile.errorDescription
            }
        }
    }

    private func settingLabel(_ title: String, symbol: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
                .frame(width: 24, alignment: .center)
        }
    }

    private func settingToggle(_ title: String, symbol: String, value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            settingLabel(title, symbol: symbol)
        }
        .toggleStyle(.switch)
        .tint(.flyMeAccent)
        .frame(minHeight: 48)
    }
}

private struct BackupFilePicker: UIViewControllerRepresentable {
    let onCompletion: (Result<URL, CheckInImportError>?) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        // Some file providers report .json backups as generic data.
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onCompletion: onCompletion)
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onCompletion: (Result<URL, CheckInImportError>?) -> Void

        init(onCompletion: @escaping (Result<URL, CheckInImportError>?) -> Void) {
            self.onCompletion = onCompletion
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else {
                onCompletion(.failure(.unreadableFile))
                return
            }
            onCompletion(.success(url))
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onCompletion(nil)
        }
    }
}

private extension Result {
    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }
}
