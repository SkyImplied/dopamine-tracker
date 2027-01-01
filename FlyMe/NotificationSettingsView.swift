import SwiftUI

struct NotificationSettingsLink: View {
    @Environment(LocalNotificationManager.self) private var notifications

    var body: some View {
        NavigationLink {
            NotificationSettingsView()
        } label: {
            GlassCard(tint: statusTint, padding: 14, cornerRadius: FlyMeRadius.lg) {
                HStack(alignment: .center, spacing: 12) {
                    ModuleIconBadge(symbol: "bell.badge.fill", tint: statusTint, size: 34, cornerRadius: 11)
                    Text("通知提醒")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    StatusPill(text: notifications.settingsStatusText, tint: statusTint)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(FlyMeCardButtonStyle())
    }

    private var statusTint: Color {
        if notifications.authorizationStatus == .denied { return .orange }
        return notifications.isEffectivelyActive ? .flyMeAccent : .secondary
    }
}

struct NotificationSettingsView: View {
    private enum PreviewKind: String, CaseIterable, Identifiable {
        case daily = "晚报"
        case urge = "回访"

        var id: Self { self }
    }

    @Environment(LocalNotificationManager.self) private var notifications
    @Environment(CheckInStore.self) private var store
    @Environment(CompanionStore.self) private var companion
    @AppStorage("discreetMode") private var discreetMode = true
    @State private var previewKind: PreviewKind = .daily
    @State private var testFeedback: String?
    @State private var sendingTest = false

    private let delayOptions = [10, 15, 20, 30]

    var body: some View {
        @Bindable var notifications = notifications

        ZStack {
            AuroraBackground(accent: .flyMeAccent)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    masterCard
                    previewCard

                    if notifications.isEnabled {
                        styleCard
                        SectionLabel(title: "准点")
                        scheduledCard
                        SectionLabel(title: "动态")
                        dynamicCard
                        testCard
                    }
                }
                .padding(.horizontal, FlyMeSpace.lg)
                .padding(.top, 12)
                .padding(.bottom, 60)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("通知提醒")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task {
            await notifications.refreshAuthorizationStatus()
        }
        .onChange(of: notifications.settingsSignature) {
            notifications.sync(context: syncContext)
        }
    }

    // MARK: - Cards

    private var masterCard: some View {
        GlassCard(tint: notifications.isEffectivelyActive ? .flyMeAccent : nil, padding: 14, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: masterBinding) {
                    HStack(spacing: 12) {
                        ModuleIconBadge(
                            symbol: "bell.badge.fill",
                            tint: notifications.isEffectivelyActive ? .flyMeAccent : .secondary,
                            size: 34,
                            cornerRadius: 11
                        )
                        Text("本地通知")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .toggleStyle(.switch)
                .tint(.flyMeAccent)

                if notifications.authorizationStatus == .denied {
                    Divider().overlay(Color.flyMeHairline)
                    HStack(spacing: 10) {
                        StatusPill(text: "系统通知未开启", symbol: "exclamationmark.triangle.fill", tint: .orange)
                        Spacer()
                        Button("前往设置") {
                            notifications.openSystemSettings()
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.flyMeAccent)
                    }
                }
            }
        }
    }

    private var previewCard: some View {
        let preview = previewKind == .daily
            ? notifications.previewDailyReport(context: syncContext)
            : notifications.previewUrgeFollowUp(context: syncContext)

        return GlassCard(padding: 14, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("预览")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("预览", selection: $previewKind) {
                        ForEach(PreviewKind.allCases) { kind in
                            Text(kind.rawValue).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 116)
                }

                HStack(alignment: .top, spacing: 11) {
                    ModuleIconBadge(symbol: "sparkles", tint: .flyMeAccent, size: 34, cornerRadius: 10)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(preview.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            Text(preview.badgeTime)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Text(preview.body)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: FlyMeRadius.md, style: .continuous))
            }
        }
    }

    private var styleCard: some View {
        @Bindable var notifications = notifications

        return GlassCard(padding: 15, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    ModuleHeader("口吻", symbol: "quote.bubble.fill", tint: .flyMeAccent)
                    Picker("口吻", selection: $notifications.tone) {
                        ForEach(NotificationTone.allCases) { tone in
                            Text(tone.title).tag(tone)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Divider().overlay(Color.flyMeHairline)

                VStack(alignment: .leading, spacing: 8) {
                    ModuleHeader("敏感词", symbol: "eye.slash.fill", tint: .purple)
                    Picker("敏感词", selection: $notifications.privacyMode) {
                        ForEach(NotificationPrivacyMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
        }
    }

    private var scheduledCard: some View {
        @Bindable var notifications = notifications

        return GlassCard(padding: 14, cornerRadius: FlyMeRadius.xl) {
            VStack(spacing: 0) {
                // 1. Daily discipline report
                toggleRow("每晚自律日报", symbol: "moon.stars.fill", tint: .flyMeAccent, isOn: $notifications.dailyReportEnabled)
                if notifications.dailyReportEnabled {
                    timeRow("推送时间", minutes: $notifications.dailyReportMinutes)
                }

                Divider().overlay(Color.flyMeHairline)

                // 2. Evening / peak-hour guard
                toggleRow("高发时段防护", symbol: "shield.lefthalf.filled", tint: .orange, isOn: $notifications.eveningGuardEnabled)
                if notifications.eveningGuardEnabled {
                    VStack(spacing: 10) {
                        Picker("防护方式", selection: $notifications.eveningGuardMode) {
                            ForEach(GuardScheduleMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)

                        if notifications.eveningGuardMode == .smart {
                            HStack {
                                Text("预计时段")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                StatusPill(text: smartGuardLabel, tint: .orange)
                            }
                        } else {
                            timeRow("提醒时间", minutes: $notifications.eveningGuardMinutes)
                        }
                    }
                    .padding(.bottom, 12)
                }

                Divider().overlay(Color.flyMeHairline)

                // 3. Milestones
                toggleRow("节点里程碑", symbol: "flag.fill", tint: .flyMeMint, isOn: $notifications.milestoneEnabled)
                if notifications.milestoneEnabled {
                    timeRow("达标日时间", minutes: $notifications.milestoneMinutes)
                }

                Divider().overlay(Color.flyMeHairline)

                // 4. Companion morning greeting
                toggleRow("伙伴早安问候", symbol: "sun.max.fill", tint: .yellow, isOn: $notifications.morningGreetingEnabled)
                if notifications.morningGreetingEnabled {
                    timeRow("问候时间", minutes: $notifications.morningGreetingMinutes)
                }

                Divider().overlay(Color.flyMeHairline)

                // 5. Weekly summary
                toggleRow("每周自律周报", symbol: "chart.xyaxis.line", tint: .cyan, isOn: $notifications.weeklyReportEnabled)
                if notifications.weeklyReportEnabled {
                    timeRow("每周日", minutes: $notifications.weeklyReportMinutes)
                }
            }
        }
    }

    private var dynamicCard: some View {
        @Bindable var notifications = notifications
        let effectiveDiscreet = notifications.privacyMode.isDiscreet(appDiscreetMode: discreetMode)

        return GlassCard(padding: 14, cornerRadius: FlyMeRadius.xl) {
            VStack(spacing: 0) {
                toggleRow("欲望来袭回访", symbol: "waveform.path.ecg", tint: .orange, isOn: $notifications.urgeFollowUpEnabled)
                if notifications.urgeFollowUpEnabled {
                    VStack(alignment: .leading, spacing: 8) {
                        Picker("回访延迟", selection: $notifications.urgeFollowUpDelayMinutes) {
                            ForEach(delayOptions, id: \.self) { mins in
                                Text("\(mins) 分钟").tag(mins)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.bottom, 12)
                }

                Divider().overlay(Color.flyMeHairline)

                toggleRow(
                    effectiveDiscreet ? "波动后恢复关怀" : "自慰后恢复关怀",
                    symbol: "heart.text.square.fill",
                    tint: .flyMePink,
                    subtitle: "密集安抚 · 48h 恢复",
                    isOn: $notifications.takeoffFollowUpEnabled
                )
            }
        }
    }

    private var testCard: some View {
        GlassCard(padding: 14, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 10) {
                PageAction(title: sendingTest ? "发送中…" : "发送测试通知", symbol: "paperplane.fill", prominent: false, accent: .flyMeAccent) {
                    Task {
                        sendingTest = true
                        let ok = await notifications.sendTestNotification(context: syncContext)
                        sendingTest = false
                        testFeedback = ok ? "5 秒后送达" : "未获得通知权限"
                    }
                }
                .disabled(sendingTest)

                if let testFeedback {
                    StatusPill(text: testFeedback, symbol: "bell.fill", tint: .flyMeAccent)
                }
            }
        }
    }

    // MARK: - Subviews & Bindings

    private func toggleRow(
        _ title: String,
        symbol: String,
        tint: Color,
        subtitle: String? = nil,
        isOn: Binding<Bool>
    ) -> some View {
        Toggle(isOn: isOn) {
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
        .frame(minHeight: 52)
    }

    private func timeRow(_ label: String, minutes: Binding<Int>) -> some View {
        HStack {
            Text(label)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            DatePicker(
                label,
                selection: Binding(
                    get: { notifications.dateFromMinutes(minutes.wrappedValue) },
                    set: { minutes.wrappedValue = notifications.minutesFromDate($0) }
                ),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
        }
        .padding(.bottom, 10)
    }

    private var masterBinding: Binding<Bool> {
        Binding(
            get: { notifications.isEnabled && notifications.authorizationStatus != .denied },
            set: { newValue in
                if newValue {
                    Task {
                        await notifications.refreshAuthorizationStatus()
                        switch notifications.authorizationStatus {
                        case .notDetermined:
                            await notifications.requestAuthorization(context: syncContext)
                        case .denied:
                            notifications.isEnabled = false
                            notifications.openSystemSettings()
                        default:
                            notifications.isEnabled = true
                            notifications.sync(context: syncContext)
                        }
                    }
                } else {
                    notifications.isEnabled = false
                    notifications.sync(context: syncContext)
                }
            }
        )
    }

    private var smartGuardLabel: String {
        if let inferred = notifications.smartGuardMinutes(for: store.entries) {
            return "约 \(notifications.formatMinutes(inferred))"
        }
        return "默认 \(notifications.formatMinutes(notifications.eveningGuardMinutes))"
    }

    private var syncContext: NotificationSyncContext {
        let rhythm = store.companionRhythm(since: companion.wallet.firstDay)
        return NotificationSyncContext(
            entries: store.entries,
            appDiscreetMode: discreetMode,
            companionName: companion.name,
            companionCharacter: companion.activeCharacter,
            canClaimEveningGreeting: companion.wallet.canClaimGreeting(.evening, at: .now),
            isAdjusting: companion.wallet.isAdjusting(rhythm)
        )
    }
}
