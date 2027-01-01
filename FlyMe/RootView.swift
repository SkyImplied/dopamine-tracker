import Charts
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum AppTab: Hashable {
    case today
    case insights
    case history
    case friends
    case settings
}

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
    @Environment(LocalNotificationManager.self) private var notifications
    @AppStorage("haptics") private var haptics = true
    @State private var selectedTab: AppTab = .today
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
                        onOpenHistory: { selectedTab = .history },
                        onCompanionCheckIn: {
                            isCompanionCheckIn = true
                            checkInPresentation = .categories(.now, .now)
                        },
                        isActive: selectedTab == .today && !showingAI
                            && checkInPresentation == nil && successKind == nil && scoreAlert == nil
                    )
                        .tag(AppTab.today)
                        .tabItem { Label("今天", systemImage: "circle.grid.2x2.fill") }

                    InsightsView()
                        .tag(AppTab.insights)
                        .tabItem { Label("趋势", systemImage: "chart.xyaxis.line") }

                    HistoryView(onCheckIn: { date in
                        checkInPresentation = .categories(.past, date)
                    })
                        .tag(AppTab.history)
                        .tabItem { Label("历史", systemImage: "calendar") }

                    FriendsView()
                        .tag(AppTab.friends)
                        .tabItem { Label("好友", systemImage: "person.2") }

                    SettingsView()
                        .tag(AppTab.settings)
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
                .presentationBackground(.ultraThinMaterial)
        }
        .sensoryFeedback(.success, trigger: saveFeedback) { _, _ in haptics }
        .fullScreenCover(isPresented: $showingAI, onDismiss: showPetCheckIn) {
            AIView(onReturnHome: closeAI) { entry in
                pendingPetCheckIn = entry
                pendingPetCheckInFromCompanion = false
            }
        }
        .onChange(of: notifications.pendingDestination, initial: true) { _, destination in
            guard let destination else { return }
            showingAI = false
            switch destination {
            case .today: selectedTab = .today
            case .insights: selectedTab = .insights
            case .history: selectedTab = .history
            }
            notifications.pendingDestination = nil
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
        selectedTab = .today
        showingAI = true
    }

    private func closeAI() {
        selectedTab = .today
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

// MARK: - Today Dashboard

struct DashboardView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(CompanionStore.self) private var companion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onCheckIn: () -> Void
    let onOpenAI: () -> Void
    let onOpenHistory: () -> Void
    let onCompanionCheckIn: () -> Void
    let isActive: Bool
    @AppStorage("displayName") private var displayName = ""
    @AppStorage("discreetMode") private var discreetMode = true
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
            ZStack {
                AuroraBackground(accent: ScoreBand.band(for: store.score).tint)

                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 14) {
                            TimelineView(.everyMinute) { context in
                                PageHeader(title: Self.greeting(at: context.date, name: displayName)) {
                                    todayDateBadge(context.date)
                                }
                            }

                            heroModule

                            PageActions {
                                PageAction(title: "记录", symbol: "plus", prominent: true, action: onCheckIn)
                                PageAction(title: "助手", symbol: "sparkles", prominent: false,
                                           accent: .flyMeMint, action: onOpenAI)
                            }

                            bentoMetricsRow

                            todayActivityModule

                            CompanionCard(
                                onShop: { showingCompanionShop = true },
                                onChat: {
                                    if !composing { companion.askToChat() }
                                },
                                onCheckIn: onCompanionCheckIn
                            )
                        }
                        .padding(.horizontal, FlyMeSpace.lg)
                        .padding(.bottom, 114)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : (reduceMotion ? 0 : 12))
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
            }
            .onChange(of: petVisible) { _, visible in
                if !visible {
                    if !showingCompanionModel { composing = false }
                    if companion.bubble?.action == .chatInvitation { companion.clearBubble() }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.45)) { appeared = true }
            }
            .sheet(isPresented: $showingCompanionShop, onDismiss: companion.refreshBubbleOnReturn) {
                CompanionShopView()
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showingCompanionModel) {
                AISettingsView(initialTab: .companion)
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
        case 5..<12: salutation = "早安"
        case 12..<18: salutation = "午安"
        default: salutation = "晚安"
        }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? salutation : "\(salutation)，\(name)"
    }

    private func todayDateBadge(_ date: Date) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .trailing, spacing: 1) {
                Text(date.formatted(.dateTime.month().day()))
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .fontDesign(.rounded)
                    .foregroundStyle(.primary)
                Text(date.formatted(.dateTime.weekday(.wide)))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(Color.flyMeAccent)
                .frame(width: 3, height: 26)
                .accessibilityHidden(true)
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.flyMeHairline, lineWidth: 0.7)
        }
        .accessibilityElement(children: .combine)
    }

    private var heroModule: some View {
        let score = store.score
        let band = ScoreBand.band(for: score)
        let delta = store.scoreDelta
        let todayCount = store.todayEntries.count
        let recentScores = store.recentSevenDayScores

        return Button {
            showingScoreDetails = true
        } label: {
            GlassCard(tint: band.tint, padding: 18, cornerRadius: FlyMeRadius.hero, elevation: .elevated) {
                HStack(alignment: .center, spacing: 18) {
                    ScoreRingGauge(score: score, tint: band.tint, size: 108, lineWidth: 10)

                    VStack(alignment: .leading, spacing: 11) {
                        HStack(alignment: .center) {
                            Text("自律指数")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }

                        HStack(spacing: 6) {
                            StatusPill(text: band.title, symbol: band.symbol, tint: band.tint)
                            scoreDeltaPill(delta)
                        }

                        HStack(alignment: .bottom, spacing: 10) {
                            Label("\(todayCount)", systemImage: "checkmark.circle.fill")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.secondary)
                                .accessibilityLabel("今日 \(todayCount) 条")

                            Spacer(minLength: 4)

                            scoreSparkline(scores: recentScores, tint: band.tint)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .contentShape(.rect(cornerRadius: FlyMeRadius.hero))
        }
        .buttonStyle(FlyMeCardButtonStyle())
        .accessibilityLabel("自律指数")
        .accessibilityValue("\(score) 分，\(band.title)，较昨日 \(delta > 0 ? "上升 \(delta)" : delta < 0 ? "下降 \(-delta)" : "持平")")
        .accessibilityHint("查看评分明细")
    }

    private func scoreDeltaPill(_ delta: Int) -> some View {
        let text = delta > 0 ? "+\(delta)" : delta < 0 ? "\(delta)" : "0"
        let symbol = delta > 0 ? "arrow.up.right" : delta < 0 ? "arrow.down.right" : "minus"
        let tint: Color = delta > 0 ? .flyMeMint : delta < 0 ? .orange : .secondary
        return StatusPill(text: text, symbol: symbol, tint: tint)
    }

    private func scoreSparkline(scores: [Int], tint: Color) -> some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(scores.enumerated()), id: \.offset) { index, value in
                let normalized = max(0.20, min(1.0, Double(value - 20) / 80.0))
                let isToday = index == scores.count - 1
                Capsule()
                    .fill(isToday ? tint : tint.opacity(0.30))
                    .frame(width: 6, height: 22 * normalized)
            }
        }
        .frame(height: 22, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private var bentoMetricsRow: some View {
        HStack(spacing: FlyMeSpace.md) {
            BentoTile(
                value: "\(store.stableDays)天",
                label: "稳定",
                symbol: "flame.fill",
                tint: .cyan,
                progress: min(1.0, Double(store.stableDays) / 14.0)
            )
            BentoTile(
                value: "\(store.redirectRate)%",
                label: "转移率",
                symbol: "wind",
                tint: .flyMeMint,
                progress: Double(store.redirectRate) / 100.0
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var todayActivityModule: some View {
        let today = store.todayEntries
        if !today.isEmpty {
            GlassCard(padding: 15, cornerRadius: FlyMeRadius.xl) {
                VStack(alignment: .leading, spacing: 10) {
                    ModuleHeader("今日", symbol: "clock.fill", tint: .flyMeAccent) {
                        Button {
                            onOpenHistory()
                        } label: {
                            HStack(spacing: 3) {
                                Text("\(today.count)")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.bold))
                            }
                            .foregroundStyle(Color.flyMeAccent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.flyMeAccent.opacity(0.12), in: .capsule)
                        }
                        .buttonStyle(FlyMeCardButtonStyle())
                        .accessibilityLabel("查看全部今日记录")
                    }

                    VStack(spacing: FlyMeSpace.sm) {
                        ForEach(today.prefix(3)) { entry in
                            let tint = entry.kind.displayTint(discreetMode: discreetMode)
                            HStack(spacing: 10) {
                                ModuleIconBadge(
                                    symbol: entry.kind.displaySymbol(discreetMode: discreetMode),
                                    tint: tint,
                                    size: 30,
                                    cornerRadius: 9
                                )
                                Text(entry.displayTitle(discreetMode: discreetMode))
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Spacer(minLength: 6)
                                Text(entry.date, format: .dateTime.hour().minute())
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Score Breakdown Sheet

struct ScoreExplanationView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("discreetMode") private var discreetMode = true

    var body: some View {
        let breakdown = store.scoreBreakdown
        let currentBand = ScoreBand.band(for: breakdown.score)
        let delta = store.scoreDelta
        let netAdjustment = breakdown.score - ScoreBreakdown.baseScore

        NavigationStack {
            ZStack {
                AuroraBackground(accent: currentBand.tint)

                ScrollView {
                    VStack(spacing: 14) {
                        GlassCard(tint: currentBand.tint, padding: 18, cornerRadius: FlyMeRadius.xl, elevation: .elevated) {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack(alignment: .center, spacing: 18) {
                                    ScoreRingGauge(score: breakdown.score, tint: currentBand.tint, size: 96, lineWidth: 9)
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack(spacing: 6) {
                                            StatusPill(text: currentBand.title, symbol: currentBand.symbol, tint: currentBand.tint)
                                            StatusPill(
                                                text: delta > 0 ? "较昨日 +\(delta)" : delta < 0 ? "较昨日 \(delta)" : "较昨日 持平",
                                                symbol: delta > 0 ? "arrow.up.right" : delta < 0 ? "arrow.down.right" : "minus",
                                                tint: delta > 0 ? .flyMeMint : delta < 0 ? .orange : .secondary
                                            )
                                        }
                                        Text(currentBand.rangeLabel)
                                            .font(.caption.weight(.medium).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                }

                                HStack(spacing: 0) {
                                    formulaStep(title: "基础", value: "\(ScoreBreakdown.baseScore)", tint: .secondary)
                                    Image(systemName: "plus")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.secondary)
                                    formulaStep(
                                        title: "变动",
                                        value: netAdjustment > 0 ? "+\(netAdjustment)" : "\(netAdjustment)",
                                        tint: netAdjustment > 0 ? .flyMeMint : netAdjustment < 0 ? .orange : .secondary
                                    )
                                    Image(systemName: "equal")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.secondary)
                                    formulaStep(title: "当前", value: "\(breakdown.score)", tint: currentBand.tint)
                                }
                                .padding(.vertical, 8)
                                .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }

                        LazyVGrid(columns: [.init(.flexible(), spacing: 12), .init(.flexible(), spacing: 12)], spacing: 12) {
                            BentoTile(
                                value: signed(breakdown.stabilityBonus),
                                label: "连续稳定",
                                symbol: "flame.fill",
                                tint: breakdown.stabilityBonus > 0 ? .cyan : .secondary,
                                compact: true
                            )
                            BentoTile(
                                value: signed(breakdown.redirectionSupport),
                                label: "欲望与转移",
                                symbol: "wind",
                                tint: breakdown.redirectionSupport < 0 ? .orange : breakdown.redirectionSupport > 0 ? .flyMeMint : .secondary,
                                compact: true
                            )
                            BentoTile(
                                value: signed(breakdown.takeoffAdjustment),
                                label: takeoffLabel,
                                symbol: "waveform.path",
                                tint: breakdown.takeoffAdjustment < 0 ? .orange : breakdown.takeoffAdjustment > 0 ? .flyMeMint : .secondary,
                                compact: true
                            )
                            BentoTile(
                                value: signed(-breakdown.explicitContentImpact),
                                label: contentLabel,
                                symbol: "eye.slash",
                                tint: breakdown.explicitContentImpact > 0 ? .orange : .secondary,
                                compact: true
                            )
                        }

                        GlassCard(padding: 16, cornerRadius: 24) {
                            VStack(alignment: .leading, spacing: 12) {
                                ModuleHeader("状态区间", symbol: "dial.medium.fill", tint: currentBand.tint)
                                LazyVGrid(columns: [.init(.flexible(), spacing: 8), .init(.flexible(), spacing: 8)], spacing: 8) {
                                    ForEach(ScoreBand.allCases) { band in
                                        let active = band == currentBand
                                        HStack(spacing: 8) {
                                            Image(systemName: band.symbol)
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(band.tint)
                                                .frame(width: 18)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(band.title)
                                                    .font(.caption.weight(.semibold))
                                                    .lineLimit(1)
                                                Text(band.rangeLabel)
                                                    .font(.caption2.monospacedDigit())
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 9)
                                        .background(
                                            active ? band.tint.opacity(0.18) : Color.flyMeSubtleFill,
                                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        )
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .strokeBorder(active ? band.tint.opacity(0.65) : .clear, lineWidth: 1.2)
                                        }
                                    }
                                }
                            }
                        }

                        GlassCard(padding: 16, cornerRadius: 24) {
                            VStack(alignment: .leading, spacing: 10) {
                                ModuleHeader("计分逻辑说明", symbol: "slider.horizontal.3", tint: .flyMeAccent)
                                VStack(spacing: 8) {
                                    ruleLine("基础与稳定", "起始 \(ScoreBreakdown.baseScore) 分，连续稳定最高 +\(Int(ScoreBreakdown.maxStabilityBonus))（破节奏归零）", symbol: "flame.fill", tint: .cyan)
                                    ruleLine("欲望与转移", "未化解欲望 -2 起；完成转移自动抵消并 +2.8 起（全化解额外 +1）", symbol: "wind", tint: .flyMeMint)
                                    ruleLine("节奏评估", "间隔 ≥\(ScoreBreakdown.takeoffGapHours)h 且 7 天 ≤\(ScoreBreakdown.takeoffLimit) 次加分，过密累进扣分", symbol: "waveform.path", tint: .purple)
                                    ruleLine("诱因与衰减", "诱因单日 -6.5 起且多日累进；近 \(ScoreBreakdown.windowDays) 天指数衰减", symbol: "clock.arrow.circlepath", tint: .orange)
                                }
                            }
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("自律指数")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func formulaStep(title: String, value: String, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .fontDesign(.rounded)
                .foregroundStyle(tint)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func ruleLine(_ title: String, _ detail: String, symbol: String, tint: Color) -> some View {
        HStack(alignment: .center, spacing: 10) {
            ModuleIconBadge(symbol: symbol, tint: tint, size: 28, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.semibold))
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func categoryNames(_ kinds: [CheckInKind]) -> String {
        kinds.map { $0.displayTitle(discreetMode: discreetMode, coded: true) }.joined(separator: "、")
    }

    private var takeoffLabel: String { discreetMode ? "\(categoryNames([.masturbation]))" : "起飞" }
    private var contentLabel: String { categoryNames([.explicitContent]) }

    private func signed(_ value: Double) -> String {
        guard value != 0 else { return "0" }
        return value.formatted(.number.sign(strategy: .always()).precision(.fractionLength(0...1)))
    }
}

// MARK: - Check-in Sheet

private struct CheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("discreetMode") private var discreetMode = true
    @ScaledMetric(relativeTo: .headline) private var categoryHeight = 82.0
    @State private var selectedDate: Date
    @State private var menuHeight: CGFloat?
    let mode: CheckInMode
    let onSelect: (CheckInKind, Date) -> Void

    private static let awarenessKinds: [CheckInKind] = [.urge, .redirected]
    private static let behaviorKinds: [CheckInKind] = [.masturbation, .intimacy, .explicitContent, .nocturnalEmission]

    init(mode: CheckInMode, date: Date, onSelect: @escaping (CheckInKind, Date) -> Void) {
        self.mode = mode
        _selectedDate = State(initialValue: date)
        self.onSelect = onSelect
    }

    var body: some View {
        checkInForm
            .presentationDetents([.height(menuHeight ?? (mode == .now ? 460 : 540))])
    }

    private var checkInForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    Text(mode == .now ? "记录" : "补记")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if discreetMode {
                        StatusPill(text: "低调", symbol: "eye.slash.fill", tint: .purple)
                    }
                    Button("取消记录", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(.regular)
                }

                if mode == .past {
                    DatePicker(
                        "时间",
                        selection: $selectedDate,
                        in: ...Date.now,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.flyMeHairline, lineWidth: 0.7)
                    }
                }

                let columns = Array(repeating: GridItem(.flexible(), spacing: 12),
                                    count: typeSize.isAccessibilitySize ? 1 : 2)

                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(title: "觉察")
                    GlassEffectContainer(spacing: 12) {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(Self.awarenessKinds) { kind in
                                kindButton(kind)
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(title: discreetMode ? "私密" : "行为")
                    GlassEffectContainer(spacing: 12) {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(Self.behaviorKinds) { kind in
                                kindButton(kind)
                            }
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
            VStack(spacing: 7) {
                Image(systemName: kind.displaySymbol(discreetMode: discreetMode))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(height: 26)
                    .accessibilityHidden(true)
                Text(kind.displayTitle(discreetMode: discreetMode, coded: true))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: categoryHeight)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: 20))
        .tint(tint)
    }
}

// MARK: - Insights (Trends)

struct InsightsView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("discreetMode") private var discreetMode = true
    @State private var range: TrendRange = .week
    @State private var selectedMetrics: Set<TrendMetric> = [.masturbation, .intimacy]
    @State private var isScrolled = false

    var body: some View {
        let scorePoints = store.scoreTrendPoints(range: range)
        let summary = store.trendRangeSummary(range: range, scorePoints: scorePoints)
        let totals = store.trendTotals(range: range)
        let selectedTotal = selectedMetrics.reduce(0) { $0 + totals[$1.kind, default: 0] }

        NavigationStack {
            ZStack {
                AuroraBackground(accent: .cyan)

                ScrollView {
                    LazyVStack(spacing: 14) {
                        PageHeader(title: "趋势")

                        Picker("时间范围", selection: $range) {
                            ForEach(TrendRange.allCases) { item in
                                Text(shortRangeTitle(item)).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)

                        HStack(spacing: 10) {
                            BentoTile(
                                value: "\(summary.averageScore)",
                                label: "均分",
                                symbol: "gauge.with.needle",
                                tint: ScoreBand.band(for: summary.averageScore).tint,
                                compact: true
                            )
                            BentoTile(
                                value: "\(summary.totalEntries)",
                                label: "记录",
                                symbol: "square.and.pencil",
                                tint: .flyMeAccent,
                                compact: true
                            )
                            BentoTile(
                                value: summary.hasUrgeOrRedirect ? "\(summary.redirectRate)%" : "—",
                                label: "转移",
                                symbol: "wind",
                                tint: .flyMeMint,
                                compact: true
                            )
                        }
                        .fixedSize(horizontal: false, vertical: true)

                        ScoreTrendCard(
                            points: scorePoints,
                            range: range,
                            currentScore: store.score
                        )

                        RecordTrendCard(
                            points: trendPoints,
                            range: range,
                            totals: totals,
                            selectedTotal: selectedTotal,
                            selectedMetrics: selectedMetrics,
                            discreetMode: discreetMode,
                            onToggleMetric: toggleMetric
                        )

                        DisciplineMapCard()
                    }
                    .padding(.horizontal, FlyMeSpace.lg)
                    .padding(.bottom, 114)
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
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func shortRangeTitle(_ range: TrendRange) -> String {
        switch range {
        case .week: "7天"
        case .month: "30天"
        case .halfYear: "半年"
        case .year: "1年"
        }
    }

    private var trendPoints: [TrendPoint] {
        store.trendPoints(range: range, metrics: selectedMetrics)
    }

    private func toggleMetric(_ metric: TrendMetric) {
        let selected = selectedMetrics.contains(metric)
        withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.14)) {
            if selected {
                guard selectedMetrics.count > 1 else { return }
                selectedMetrics.remove(metric)
            } else {
                selectedMetrics.insert(metric)
            }
        }
    }
}

private struct ScoreTrendCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let points: [ScoreTrendPoint]
    let range: TrendRange
    let currentScore: Int
    @State private var selectedDate: Date?

    private var inspectedPoint: ScoreTrendPoint? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    var body: some View {
        let activeScore = inspectedPoint.map { Int($0.score.rounded()) } ?? currentScore
        let band = ScoreBand.band(for: activeScore)

        GlassCard(tint: .cyan, padding: FlyMeSpace.lg, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 14) {
                ModuleHeader(
                    "自律曲线",
                    subtitle: inspectedPoint.map { formatBucketDate($0.date, range: range) },
                    symbol: "chart.xyaxis.line",
                    tint: .cyan
                ) {
                    StatusPill(text: "\(activeScore)", symbol: band.symbol, tint: band.tint)
                }

                Chart {
                    RuleMark(y: .value("基准", Double(ScoreBreakdown.baseScore)))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(Color.flyMeHairline)

                    ForEach(points) { point in
                        AreaMark(
                            x: .value("日期", point.date),
                            y: .value("得分", point.score)
                        )
                        .foregroundStyle(
                            LinearGradient(colors: [.cyan.opacity(0.24), .indigo.opacity(0.02)], startPoint: .top, endPoint: .bottom)
                        )
                        .interpolationMethod(.catmullRom)

                        LineMark(
                            x: .value("日期", point.date),
                            y: .value("得分", point.score)
                        )
                        .foregroundStyle(
                            LinearGradient(colors: [.cyan, .flyMeMint], startPoint: .leading, endPoint: .trailing)
                        )
                        .lineStyle(StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.catmullRom)

                        PointMark(
                            x: .value("日期", point.date),
                            y: .value("得分", point.score)
                        )
                        .foregroundStyle(.cyan)
                        .symbolSize(range == .year ? 14 : 20)
                    }

                    if let inspectedPoint {
                        RuleMark(x: .value("选中日期", inspectedPoint.date))
                            .lineStyle(StrokeStyle(lineWidth: 1.2))
                            .foregroundStyle(Color.cyan.opacity(0.55))

                        PointMark(
                            x: .value("日期", inspectedPoint.date),
                            y: .value("得分", inspectedPoint.score)
                        )
                        .foregroundStyle(.white)
                        .symbolSize(76)

                        PointMark(
                            x: .value("日期", inspectedPoint.date),
                            y: .value("得分", inspectedPoint.score)
                        )
                        .foregroundStyle(band.tint)
                        .symbolSize(42)
                    }
                }
                .chartYScale(domain: 25...100)
                .chartXSelection(value: $selectedDate)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [40, 60, 80, 100]) {
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 4]))
                            .foregroundStyle(Color.flyMeHairline)
                        AxisValueLabel()
                            .font(.caption2)
                    }
                }
                .chartXAxis {
                    AxisMarks {
                        AxisValueLabel()
                            .font(.caption2)
                    }
                }
                .frame(height: 205)
                .id(range)
                .transition(.opacity)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: range)
            }
        }
        .onChange(of: range) { selectedDate = nil }
    }
}

private struct RecordTrendCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let points: [TrendPoint]
    let range: TrendRange
    let totals: [CheckInKind: Int]
    let selectedTotal: Int
    let selectedMetrics: Set<TrendMetric>
    let discreetMode: Bool
    let onToggleMetric: (TrendMetric) -> Void
    @State private var selectedDate: Date?

    private var inspectedDate: Date? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }?.date
    }

    private var inspectedSummary: String? {
        guard let inspectedDate else { return nil }
        let matching = points.filter { $0.date == inspectedDate }
        let parts = matching.map { "\($0.metric.displayTitle(discreetMode: discreetMode)) \(Int($0.value))" }
        return "\(formatBucketDate(inspectedDate, range: range)) · " + parts.joined(separator: " / ")
    }

    var body: some View {
        GlassCard(padding: FlyMeSpace.lg, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 14) {
                ModuleHeader(
                    "记录趋势",
                    subtitle: inspectedSummary,
                    symbol: "waveform.path.ecg",
                    tint: .flyMeAccent
                ) {
                    StatusPill(text: "\(selectedTotal)", tint: .flyMeAccent)
                }

                LazyVGrid(columns: [.init(.flexible(), spacing: 8), .init(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(TrendMetric.allCases) { metric in
                        FilterChip(
                            title: metric.displayTitle(discreetMode: discreetMode),
                            count: totals[metric.kind, default: 0],
                            tint: metric.displayTint(discreetMode: discreetMode),
                            selected: selectedMetrics.contains(metric),
                            fullWidth: true
                        ) {
                            onToggleMetric(metric)
                        }
                    }
                }

                Chart {
                    ForEach(points) { point in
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
                        .symbolSize(range == .year ? 12 : 20)
                    }

                    if let inspectedDate {
                        RuleMark(x: .value("选中日期", inspectedDate))
                            .lineStyle(StrokeStyle(lineWidth: 1.2))
                            .foregroundStyle(Color.flyMeAccent.opacity(0.5))
                    }
                }
                .chartXSelection(value: $selectedDate)
                .chartYAxis {
                    AxisMarks(position: .leading) {
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 4]))
                            .foregroundStyle(Color.flyMeHairline)
                        AxisValueLabel()
                            .font(.caption2)
                    }
                }
                .chartXAxis {
                    AxisMarks {
                        AxisValueLabel()
                            .font(.caption2)
                    }
                }
                .chartLegend(.hidden)
                .frame(height: 220)
                .id(range)
                .transition(.opacity)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: range)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: selectedMetrics)
            }
        }
        .onChange(of: range) { selectedDate = nil }
    }
}

private func formatBucketDate(_ date: Date, range: TrendRange) -> String {
    switch range {
    case .week, .month:
        return date.formatted(.dateTime.month().day())
    case .halfYear:
        return "\(date.formatted(.dateTime.month().day())) 所在周"
    case .year:
        return date.formatted(.dateTime.year().month())
    }
}

// MARK: - Settings

struct SettingsView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(AISettings.self) private var aiSettings
    @Environment(CompanionStore.self) private var companion
    @AppStorage("displayName") private var displayName = ""
    @AppStorage("appAppearance") private var appAppearance = AppAppearance.system.rawValue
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
            ZStack {
                AuroraBackground(accent: .indigo)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        PageHeader(title: "设置")

                        SectionLabel(title: "账号")

                        CloudAccountSettingsLink()

                        GlassCard(padding: 14, cornerRadius: FlyMeRadius.lg) {
                            HStack(alignment: .center, spacing: 12) {
                                ModuleIconBadge(symbol: "person.fill", tint: .flyMeAccent, size: 34, cornerRadius: 11)
                                Text("昵称")
                                    .font(.subheadline.weight(.semibold))
                                TextField("昵称", text: $displayName, prompt: Text("未设置"))
                                    .textContentType(.nickname)
                                    .multilineTextAlignment(.trailing)
                                    .submitLabel(.done)
                                    .onSubmit {
                                        displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
                                    }
                            }
                        }

                        SectionLabel(title: "智能")

                        NavigationLink {
                            AISettingsContent(initialTab: .assistant)
                        } label: {
                            GlassCard(tint: .flyMeMint, padding: 14, cornerRadius: FlyMeRadius.lg) {
                                HStack(alignment: .center, spacing: 12) {
                                    ModuleIconBadge(symbol: "sparkles", tint: .flyMeMint, size: 34, cornerRadius: 11)
                                    Text("AI 模型")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    StatusPill(text: aiStatusText, tint: aiStatusTint)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(FlyMeCardButtonStyle())

                        SectionLabel(title: "体验")

                        NotificationSettingsLink()

                        GlassCard(padding: 15, cornerRadius: FlyMeRadius.xl) {
                            VStack(alignment: .leading, spacing: 12) {
                                ModuleHeader("外观", symbol: "circle.lefthalf.filled", tint: .flyMeAccent)
                                Picker("外观", selection: $appAppearance) {
                                    ForEach(AppAppearance.allCases) { mode in
                                        Text(mode.title).tag(mode.rawValue)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                        }

                        GlassCard(padding: 14, cornerRadius: FlyMeRadius.xl) {
                            VStack(spacing: 0) {
                                settingToggle("低调显示", symbol: "eye.slash.fill", tint: .purple, value: $discreetMode)
                                Divider().overlay(Color.flyMeHairline)
                                settingToggle("触感反馈", symbol: "hand.tap.fill", tint: .flyMeAccent, value: $haptics)
                                Divider().overlay(Color.flyMeHairline)
                                settingToggle("记录音效", symbol: "speaker.wave.2.fill", tint: .flyMeMint, value: $soundEffects)
                            }
                        }

                        SectionLabel(title: "数据")

                        GlassCard(tint: .cyan, padding: 15, cornerRadius: FlyMeRadius.xl) {
                            VStack(alignment: .leading, spacing: 12) {
                                ModuleHeader("备份", symbol: "externaldrive.fill", tint: .cyan) {
                                    StatusPill(text: "\(store.entries.count)", tint: .cyan)
                                }

                                PageActions {
                                    PageAction(title: "导出", symbol: "arrow.up.doc", prominent: false, accent: .cyan) {
                                        exportingBackup = true
                                    }
                                    .disabled(importInProgress)

                                    PageAction(title: "导入", symbol: "arrow.down.doc", prominent: false, accent: .cyan) {
                                        importingBackup = true
                                    }
                                    .disabled(importInProgress)
                                }

                                if let backupMessage {
                                    StatusPill(text: backupMessage, symbol: "info.circle", tint: .cyan)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, FlyMeSpace.lg)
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
            }
            .navigationTitle("设置")
            .toolbar(.hidden, for: .navigationBar)
            .fileExporter(
                isPresented: $exportingBackup,
                document: store.backupDocument(),
                contentType: .json,
                defaultFilename: "清醒记录备份"
            ) { result in
                backupMessage = result.isSuccess ? "已保存备份" : "保存失败"
            }
        }
        .sheet(isPresented: $importingBackup) {
            BackupFilePicker { result in
                importingBackup = false
                if let result { importBackup(result) }
            }
        }
    }

    private var aiStatusText: String {
        switch (aiSettings.hasAPIKey, companion.modelSettings.hasAPIKey) {
        case (true, true): "已配置"
        case (true, false): "助手"
        case (false, true): "陪伴"
        case (false, false): "未配置"
        }
    }

    private var aiStatusTint: Color {
        switch (aiSettings.hasAPIKey, companion.modelSettings.hasAPIKey) {
        case (true, true): .flyMeMint
        case (true, false), (false, true): .cyan
        case (false, false): .secondary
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
        backupMessage = "导入中…"
        Task { @MainActor in
            defer { importInProgress = false }
            do {
                let backup = try await CheckInImportResult.readCopy(from: url)
                guard destinationAccount == store.activeCloudKey else {
                    backupMessage = "账号已切换，请重选"
                    return
                }
                let added = store.restoreBackup(backup.entries)
                let summary = added > 0 ? "导入 \(added) 条" : "无新增"
                backupMessage = backup.skipped > 0
                    ? "\(summary) · 跳过 \(backup.skipped)"
                    : summary
            } catch {
                backupMessage = (error as? CheckInImportError)?.errorDescription
                    ?? CheckInImportError.unreadableFile.errorDescription
            }
        }
    }

    private func settingToggle(
        _ title: String,
        subtitle: String? = nil,
        symbol: String,
        tint: Color,
        value: Binding<Bool>
    ) -> some View {
        Toggle(isOn: value) {
            HStack(spacing: 12) {
                ModuleIconBadge(symbol: symbol, tint: tint, size: 32, cornerRadius: 10)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .toggleStyle(.switch)
        .tint(.flyMeAccent)
        .frame(minHeight: 54)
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
