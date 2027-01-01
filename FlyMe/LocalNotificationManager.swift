import Foundation
import Observation
import UIKit
import UserNotifications

enum NotificationTone: String, CaseIterable, Identifiable {
    case concise
    case companion

    var id: Self { self }

    var title: String {
        switch self {
        case .concise: "简洁数据"
        case .companion: "伙伴口吻"
        }
    }
}

enum NotificationPrivacyMode: String, CaseIterable, Identifiable {
    case followApp
    case discreet
    case direct

    var id: Self { self }

    var title: String {
        switch self {
        case .followApp: "跟随低调"
        case .discreet: "低调"
        case .direct: "直白"
        }
    }

    func isDiscreet(appDiscreetMode: Bool) -> Bool {
        switch self {
        case .followApp: appDiscreetMode
        case .discreet: true
        case .direct: false
        }
    }
}

enum GuardScheduleMode: String, CaseIterable, Identifiable {
    case smart
    case fixed

    var id: Self { self }

    var title: String {
        switch self {
        case .smart: "智能时段"
        case .fixed: "固定时间"
        }
    }
}

enum NotificationDestination: String, Equatable {
    case today
    case insights
    case history
}

struct NotificationPreviewContent: Equatable {
    let title: String
    let body: String
    let badgeTime: String
}

struct NotificationSyncContext {
    let entries: [CheckIn]
    let appDiscreetMode: Bool
    let companionName: String
    let companionCharacter: CompanionCharacter
    let canClaimEveningGreeting: Bool
    let isAdjusting: Bool
}

@MainActor
@Observable
final class LocalNotificationManager {
    enum Category {
        static let urgeFollowUp = "flyme.category.urgeFollowUp"
        static let eveningGuard = "flyme.category.eveningGuard"
    }

    enum Action {
        static let markRedirected = "flyme.action.markRedirected"
        static let openToday = "flyme.action.openToday"
    }

    private enum Key {
        static let prefix = "flyme.local."
        static let testIdentifier = "flyme.test.preview"
        static let enabled = "notifications.enabled"
        static let tone = "notifications.tone"
        static let privacy = "notifications.privacy"
        static let dailyEnabled = "notifications.daily.enabled"
        static let dailyMinutes = "notifications.daily.minutes"
        static let guardEnabled = "notifications.guard.enabled"
        static let guardMode = "notifications.guard.mode"
        static let guardMinutes = "notifications.guard.minutes"
        static let milestoneEnabled = "notifications.milestone.enabled"
        static let milestoneMinutes = "notifications.milestone.minutes"
        static let morningEnabled = "notifications.morning.enabled"
        static let morningMinutes = "notifications.morning.minutes"
        static let weeklyEnabled = "notifications.weekly.enabled"
        static let weeklyMinutes = "notifications.weekly.minutes"
        static let urgeFollowUpEnabled = "notifications.dynamic.urge.enabled"
        static let urgeFollowUpDelay = "notifications.dynamic.urge.delayMinutes"
        static let takeoffFollowUpEnabled = "notifications.dynamic.takeoff.enabled"
    }

    private let center: UNUserNotificationCenter
    private let defaults: UserDefaults
    private let calendar = Calendar.autoupdatingCurrent
    @ObservationIgnored private var delegateBridge: DelegateBridge?
    @ObservationIgnored private var syncTask: Task<Void, Never>?

    var onQuickRedirect: (() -> Void)?
    var pendingDestination: NotificationDestination?
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    var isEnabled: Bool { didSet { defaults.set(isEnabled, forKey: Key.enabled) } }
    var tone: NotificationTone { didSet { defaults.set(tone.rawValue, forKey: Key.tone) } }
    var privacyMode: NotificationPrivacyMode { didSet { defaults.set(privacyMode.rawValue, forKey: Key.privacy) } }

    var dailyReportEnabled: Bool { didSet { defaults.set(dailyReportEnabled, forKey: Key.dailyEnabled) } }
    var dailyReportMinutes: Int { didSet { defaults.set(dailyReportMinutes, forKey: Key.dailyMinutes) } }

    var eveningGuardEnabled: Bool { didSet { defaults.set(eveningGuardEnabled, forKey: Key.guardEnabled) } }
    var eveningGuardMode: GuardScheduleMode { didSet { defaults.set(eveningGuardMode.rawValue, forKey: Key.guardMode) } }
    var eveningGuardMinutes: Int { didSet { defaults.set(eveningGuardMinutes, forKey: Key.guardMinutes) } }

    var milestoneEnabled: Bool { didSet { defaults.set(milestoneEnabled, forKey: Key.milestoneEnabled) } }
    var milestoneMinutes: Int { didSet { defaults.set(milestoneMinutes, forKey: Key.milestoneMinutes) } }

    var morningGreetingEnabled: Bool { didSet { defaults.set(morningGreetingEnabled, forKey: Key.morningEnabled) } }
    var morningGreetingMinutes: Int { didSet { defaults.set(morningGreetingMinutes, forKey: Key.morningMinutes) } }

    var weeklyReportEnabled: Bool { didSet { defaults.set(weeklyReportEnabled, forKey: Key.weeklyEnabled) } }
    var weeklyReportMinutes: Int { didSet { defaults.set(weeklyReportMinutes, forKey: Key.weeklyMinutes) } }

    var urgeFollowUpEnabled: Bool { didSet { defaults.set(urgeFollowUpEnabled, forKey: Key.urgeFollowUpEnabled) } }
    var urgeFollowUpDelayMinutes: Int { didSet { defaults.set(urgeFollowUpDelayMinutes, forKey: Key.urgeFollowUpDelay) } }

    var takeoffFollowUpEnabled: Bool { didSet { defaults.set(takeoffFollowUpEnabled, forKey: Key.takeoffFollowUpEnabled) } }

    init(
        center: UNUserNotificationCenter = .current(),
        defaults: UserDefaults = .standard
    ) {
        self.center = center
        self.defaults = defaults

        isEnabled = defaults.bool(forKey: Key.enabled)
        tone = NotificationTone(rawValue: defaults.string(forKey: Key.tone) ?? "") ?? .concise
        privacyMode = NotificationPrivacyMode(rawValue: defaults.string(forKey: Key.privacy) ?? "") ?? .followApp

        dailyReportEnabled = defaults.object(forKey: Key.dailyEnabled) as? Bool ?? true
        dailyReportMinutes = defaults.object(forKey: Key.dailyMinutes) as? Int ?? (22 * 60)

        eveningGuardEnabled = defaults.object(forKey: Key.guardEnabled) as? Bool ?? false
        eveningGuardMode = GuardScheduleMode(rawValue: defaults.string(forKey: Key.guardMode) ?? "") ?? .smart
        eveningGuardMinutes = defaults.object(forKey: Key.guardMinutes) as? Int ?? (23 * 60)

        milestoneEnabled = defaults.object(forKey: Key.milestoneEnabled) as? Bool ?? true
        milestoneMinutes = defaults.object(forKey: Key.milestoneMinutes) as? Int ?? (9 * 60)

        morningGreetingEnabled = defaults.object(forKey: Key.morningEnabled) as? Bool ?? false
        morningGreetingMinutes = defaults.object(forKey: Key.morningMinutes) as? Int ?? (8 * 60)

        weeklyReportEnabled = defaults.object(forKey: Key.weeklyEnabled) as? Bool ?? false
        weeklyReportMinutes = defaults.object(forKey: Key.weeklyMinutes) as? Int ?? (21 * 60)

        urgeFollowUpEnabled = defaults.object(forKey: Key.urgeFollowUpEnabled) as? Bool ?? true
        urgeFollowUpDelayMinutes = defaults.object(forKey: Key.urgeFollowUpDelay) as? Int ?? 15

        takeoffFollowUpEnabled = defaults.object(forKey: Key.takeoffFollowUpEnabled) as? Bool ?? true

        configureCenter()
    }

    var isAuthorized: Bool {
        authorizationStatus == .authorized || authorizationStatus == .provisional || authorizationStatus == .ephemeral
    }

    var isEffectivelyActive: Bool {
        isEnabled && isAuthorized
    }

    var settingsStatusText: String {
        if authorizationStatus == .denied { return "无权限" }
        guard isEnabled else { return "已关闭" }
        return isAuthorized ? "已开启" : "待授权"
    }

    var settingsSignature: String {
        [
            "\(isEnabled)", tone.rawValue, privacyMode.rawValue,
            "\(dailyReportEnabled)-\(dailyReportMinutes)",
            "\(eveningGuardEnabled)-\(eveningGuardMode.rawValue)-\(eveningGuardMinutes)",
            "\(milestoneEnabled)-\(milestoneMinutes)",
            "\(morningGreetingEnabled)-\(morningGreetingMinutes)",
            "\(weeklyReportEnabled)-\(weeklyReportMinutes)",
            "\(urgeFollowUpEnabled)-\(urgeFollowUpDelayMinutes)",
            "\(takeoffFollowUpEnabled)",
        ].joined(separator: "|")
    }

    private func configureCenter() {
        let bridge = DelegateBridge { [weak self] actionID, destination in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if actionID == Action.markRedirected {
                    self.pendingDestination = .today
                    self.onQuickRedirect?()
                } else if let destination {
                    self.pendingDestination = destination
                }
            }
        }
        delegateBridge = bridge
        center.delegate = bridge

        let markRedirected = UNNotificationAction(
            identifier: Action.markRedirected,
            title: "已稳住 · 记为成功转移",
            options: [.foreground]
        )
        let openToday = UNNotificationAction(
            identifier: Action.openToday,
            title: "打开清醒",
            options: [.foreground]
        )
        let urgeCategory = UNNotificationCategory(
            identifier: Category.urgeFollowUp,
            actions: [markRedirected, openToday],
            intentIdentifiers: []
        )
        let guardCategory = UNNotificationCategory(
            identifier: Category.eveningGuard,
            actions: [markRedirected, openToday],
            intentIdentifiers: []
        )
        center.setNotificationCategories([urgeCategory, guardCategory])
    }

    func refreshAuthorizationStatus() async {
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    @discardableResult
    func requestAuthorization(context: NotificationSyncContext) async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorizationStatus()
            if granted {
                isEnabled = true
                sync(context: context)
            }
            return granted
        } catch {
            await refreshAuthorizationStatus()
            return false
        }
    }

    func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    func sync(context: NotificationSyncContext, now: Date = .now) {
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            guard let self else { return }
            await self.performSync(context: context, now: now)
        }
    }

    func sendTestNotification(context: NotificationSyncContext) async -> Bool {
        await refreshAuthorizationStatus()
        if authorizationStatus == .notDetermined {
            let granted = await requestAuthorization(context: context)
            guard granted else { return false }
        }
        guard isAuthorized else { return false }

        let preview = previewDailyReport(context: context)
        let content = UNMutableNotificationContent()
        content.title = preview.title
        content.body = preview.body
        content.sound = .default
        content.userInfo = ["destination": NotificationDestination.today.rawValue]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let request = UNNotificationRequest(identifier: Key.testIdentifier, content: content, trigger: trigger)
        center.removePendingNotificationRequests(withIdentifiers: [Key.testIdentifier])
        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }

    func smartGuardMinutes(for entries: [CheckIn], now: Date = .now) -> Int? {
        inferredPeakGuardMinutes(from: entries, now: now)
    }

    func formatMinutes(_ totalMinutes: Int) -> String {
        let normalized = ((totalMinutes % 1440) + 1440) % 1440
        let hour = normalized / 60
        let minute = normalized % 60
        return String(format: "%02d:%02d", hour, minute)
    }

    func dateFromMinutes(_ totalMinutes: Int, on day: Date = .now) -> Date {
        let normalized = ((totalMinutes % 1440) + 1440) % 1440
        let start = calendar.startOfDay(for: day)
        return calendar.date(byAdding: .minute, value: normalized, to: start) ?? day
    }

    func minutesFromDate(_ date: Date) -> Int {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    // MARK: - Live Previews

    func previewDailyReport(context: NotificationSyncContext, now: Date = .now) -> NotificationPreviewContent {
        let discreet = privacyMode.isDiscreet(appDiscreetMode: context.appDiscreetMode)
        let history = CheckInHistory(entries: context.entries, calendar: calendar)
        let (title, body) = buildDailyReportCopy(
            history: history,
            at: now,
            discreet: discreet,
            companionName: context.companionName,
            companionCharacter: context.companionCharacter,
            includeEveningGift: isInEveningGiftWindow(dailyReportMinutes) && context.canClaimEveningGreeting
        )
        return NotificationPreviewContent(title: title, body: body, badgeTime: formatMinutes(dailyReportMinutes))
    }

    func previewUrgeFollowUp(context: NotificationSyncContext) -> NotificationPreviewContent {
        let discreet = privacyMode.isDiscreet(appDiscreetMode: context.appDiscreetMode)
        let (title, body) = buildUrgeFollowUpCopy(
            delayMinutes: urgeFollowUpDelayMinutes,
            unresolvedCountToday: 1,
            discreet: discreet,
            companionName: context.companionName,
            companionCharacter: context.companionCharacter
        )
        return NotificationPreviewContent(title: title, body: body, badgeTime: "\(urgeFollowUpDelayMinutes)分钟后")
    }

    // MARK: - Scheduling Core

    private func performSync(context: NotificationSyncContext, now: Date) async {
        await refreshAuthorizationStatus()
        let pending = await center.pendingNotificationRequests()
        let managedIDs = pending.map(\.identifier).filter { $0.hasPrefix(Key.prefix) }
        if !managedIDs.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: managedIDs)
        }
        guard isEnabled, isAuthorized, !Task.isCancelled else { return }

        let requests = buildScheduledRequests(context: context, now: now)
        for request in requests.prefix(58) {
            if Task.isCancelled { return }
            try? await center.add(request)
        }
    }

    private func buildScheduledRequests(context: NotificationSyncContext, now: Date) -> [UNNotificationRequest] {
        var requests: [UNNotificationRequest] = []
        let discreet = privacyMode.isDiscreet(appDiscreetMode: context.appDiscreetMode)
        let history = CheckInHistory(entries: context.entries, calendar: calendar)

        // 1. Dynamic follow-ups (highest priority)
        if urgeFollowUpEnabled,
           let urgeRequest = buildUrgeFollowUpRequest(context: context, history: history, discreet: discreet, now: now) {
            requests.append(urgeRequest)
        }
        if takeoffFollowUpEnabled {
            if let careRequest = buildPostTakeoffCareRequest(context: context, history: history, discreet: discreet, now: now) {
                requests.append(careRequest)
            }
            if let recoveryRequest = buildTakeoff48hRecoveryRequest(context: context, discreet: discreet, now: now) {
                requests.append(recoveryRequest)
            }
        }

        // 2. Daily discipline reports (next 10 days, accurately precomputed)
        if dailyReportEnabled {
            requests.append(contentsOf: buildDailyReportRequests(context: context, history: history, discreet: discreet, now: now))
        }

        // 3. Evening / smart peak-hour guard (next 7 days)
        if eveningGuardEnabled {
            requests.append(contentsOf: buildEveningGuardRequests(context: context, history: history, discreet: discreet, now: now))
        }

        // 4. Milestones (3, 7, 14, 30 days within next 30 days)
        if milestoneEnabled {
            requests.append(contentsOf: buildMilestoneRequests(context: context, history: history, discreet: discreet, now: now))
        }

        // 5. Companion morning greeting (daily repeating)
        if morningGreetingEnabled {
            requests.append(buildMorningGreetingRequest(context: context))
        }

        // 6. Weekly summary (next 2 Sundays)
        if weeklyReportEnabled {
            requests.append(contentsOf: buildWeeklyReportRequests(context: context, history: history, discreet: discreet, now: now))
        }

        return requests
    }

    // MARK: - Daily Report

    private func buildDailyReportRequests(
        context: NotificationSyncContext,
        history: CheckInHistory<CheckIn>,
        discreet: Bool,
        now: Date
    ) -> [UNNotificationRequest] {
        let todayStart = calendar.startOfDay(for: now)
        var result: [UNNotificationRequest] = []

        for offset in 0..<10 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: todayStart) else { continue }
            let fireDate = dateFromMinutes(dailyReportMinutes, on: day)
            guard fireDate.timeIntervalSince(now) > 30 else { continue }

            let includeGift = isInEveningGiftWindow(dailyReportMinutes)
                && (offset > 0 || context.canClaimEveningGreeting)
            let (title, body) = buildDailyReportCopy(
                history: history,
                at: fireDate,
                discreet: discreet,
                companionName: context.companionName,
                companionCharacter: context.companionCharacter,
                includeEveningGift: includeGift
            )
            let request = makeCalendarRequest(
                identifier: "\(Key.prefix)daily.\(dayStamp(fireDate))",
                title: title,
                body: body,
                fireDate: fireDate,
                destination: .today
            )
            result.append(request)
        }
        return result
    }

    private func buildDailyReportCopy(
        history: CheckInHistory<CheckIn>,
        at date: Date,
        discreet: Bool,
        companionName: String,
        companionCharacter: CompanionCharacter,
        includeEveningGift: Bool
    ) -> (String, String) {
        let score = history.score(at: date)
        let band = ScoreBand.band(for: score)
        let delta = score - history.yesterdayScore(at: date)
        let stableDays = history.stableDays(at: date)
        let daysSinceTakeoff = daysSinceLastTakeoff(in: history.entries, at: date)
        let weekTakeoffs = countTakeoffsInCurrentWeek(history: history, at: date)
        let todayInterval = calendar.dateInterval(of: .day, for: date)
        let dayEntries = todayInterval.map { history.entries(from: $0.start, through: date) } ?? []
        let todayRedirects = dayEntries.count { $0.kind == .redirected }
        let todayTakeoffs = dayEntries.count { $0.kind == .masturbation }

        let deltaText: String = switch delta {
        case 1...: "（+\(delta)）"
        case ..<0: "（\(delta)）"
        default: ""
        }

        switch tone {
        case .concise:
            let title = "今日自律分 \(score)\(deltaText) · \(band.title)"
            var parts: [String] = []
            if discreet {
                if todayTakeoffs > 0 {
                    parts.append("今日有波动，早点休息调整节奏")
                } else if let days = daysSinceTakeoff, days > 0 {
                    parts.append("已平稳保持 \(days) 天")
                } else if stableDays > 0 {
                    parts.append("已连续平稳 \(stableDays) 天")
                }
            } else {
                if todayTakeoffs > 0 {
                    parts.append("今日自慰 \(todayTakeoffs) 次，本周累计 \(weekTakeoffs) 次")
                } else if let days = daysSinceTakeoff, days > 0 {
                    parts.append("已 \(days) 天未自慰，本周 \(weekTakeoffs) 次")
                } else {
                    parts.append("本周自慰 \(weekTakeoffs) 次")
                }
            }
            if todayRedirects > 0 {
                parts.append("成功转移 \(todayRedirects) 次")
            }
            if includeEveningGift {
                parts.append("晚安礼物可领取")
            }
            let body = parts.isEmpty ? "记录已更新，今晚早点休息。" : parts.joined(separator: "，") + "。"
            return (title, body)

        case .companion:
            let title = "\(companionName)的晚间小结"
            let streakPhrase: String
            if discreet {
                if todayTakeoffs > 0 {
                    streakPhrase = "今天节奏有点起伏，早点休息就好"
                } else if let days = daysSinceTakeoff, days > 0 {
                    streakPhrase = "已经稳稳保持 \(days) 天啦"
                } else {
                    streakPhrase = "今天也在好好照顾自己"
                }
            } else {
                if todayTakeoffs > 0 {
                    streakPhrase = "今天记了 \(todayTakeoffs) 次自慰，别给自己太大压力，早点休息"
                } else if let days = daysSinceTakeoff, days > 0 {
                    streakPhrase = "已经 \(days) 天没自慰了，本周共 \(weekTakeoffs) 次"
                } else {
                    streakPhrase = "本周自慰 \(weekTakeoffs) 次，节奏很稳"
                }
            }
            var tail = ""
            if todayRedirects > 0 {
                tail += "，还成功转移了 \(todayRedirects) 次"
            }
            if includeEveningGift {
                tail += companionCharacter == .momo ? "，顺便来领晚安点数吧" : "，给你留了晚安礼物记得来领哦"
            }
            let body = "今日自律分 \(score)（\(band.title)），\(streakPhrase)\(tail)。"
            return (title, body)
        }
    }

    // MARK: - Evening / Peak-Hour Guard

    private func buildEveningGuardRequests(
        context: NotificationSyncContext,
        history: CheckInHistory<CheckIn>,
        discreet: Bool,
        now: Date
    ) -> [UNNotificationRequest] {
        let targetMinutes: Int
        if eveningGuardMode == .smart, let inferred = inferredPeakGuardMinutes(from: context.entries, now: now) {
            targetMinutes = inferred
        } else {
            targetMinutes = eveningGuardMinutes
        }

        let todayStart = calendar.startOfDay(for: now)
        var result: [UNNotificationRequest] = []

        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: todayStart) else { continue }
            let fireDate = dateFromMinutes(targetMinutes, on: day)
            guard fireDate.timeIntervalSince(now) > 30 else { continue }

            let nearLimit = countRolling7DayTakeoffs(entries: context.entries, at: fireDate) >= (ScoreBreakdown.takeoffLimit - 1)
            let score = history.score(at: fireDate)
            let band = ScoreBand.band(for: score)
            let hasTodayUrge = offset == 0 && context.entries.contains {
                $0.kind == .urge && calendar.isDate($0.date, inSameDayAs: now)
            }

            let (title, body) = buildEveningGuardCopy(
                nearWeeklyLimit: nearLimit,
                needsCare: hasTodayUrge || band == .adjusting || band == .caring,
                discreet: discreet,
                companionName: context.companionName,
                companionCharacter: context.companionCharacter
            )
            let request = makeCalendarRequest(
                identifier: "\(Key.prefix)guard.\(dayStamp(fireDate))",
                title: title,
                body: body,
                fireDate: fireDate,
                destination: .today,
                categoryIdentifier: Category.eveningGuard
            )
            result.append(request)
        }
        return result
    }

    private func buildEveningGuardCopy(
        nearWeeklyLimit: Bool,
        needsCare: Bool,
        discreet: Bool,
        companionName: String,
        companionCharacter: CompanionCharacter
    ) -> (String, String) {
        switch tone {
        case .concise:
            let title = nearWeeklyLimit ? "节奏提醒" : "睡前稳态提醒"
            if nearWeeklyLimit {
                let body = discreet
                    ? "近 7 天频率已接近上限，今晚留出间隔更能稳住自律分。"
                    : "近 7 天已自慰 2 次，今晚留足间隔能避免触发频次扣分。"
                return (title, body)
            }
            if needsCare {
                let body = discreet
                    ? "今天有些波动，先把手机放远一点，早点休息。"
                    : "今天有过冲动或波动，今晚远离刺激内容，早点入睡。"
                return (title, body)
            }
            let body = discreet
                ? "进入晚间高发时段，放下屏幕、保持专注，早点休息。"
                : "进入晚间高发时段，远离看黄与冲动诱因，早点休息。"
            return (title, body)

        case .companion:
            let title = "\(companionName)提醒你"
            if nearWeeklyLimit {
                let body = discreet
                    ? "这周节奏有点紧啦，今晚先歇一歇，给自律分留点空间。"
                    : "近 7 天已经自慰 2 次啦，今晚先忍住一下，稳住我们的分数。"
                return (title, body)
            }
            if needsCare {
                let body = companionCharacter == .momo
                    ? "今天有点波动，先把手机扔一边，陪我早点休息吧。"
                    : "今天辛苦啦，晚上容易分心，先把手机放远一点早点睡吧。"
                return (title, body)
            }
            let body = companionCharacter == .momo
                ? "到容易分心的时间了，别刷手机啦，稳住今晚！"
                : "夜深容易起念头，先放下屏幕喝口水，早点休息哦。"
            return (title, body)
        }
    }

    // MARK: - Milestones

    private func buildMilestoneRequests(
        context: NotificationSyncContext,
        history: CheckInHistory<CheckIn>,
        discreet: Bool,
        now: Date
    ) -> [UNNotificationRequest] {
        guard !context.entries.isEmpty else { return [] }
        let anchorDate = lastTakeoffOrDisruptionAnchor(entries: context.entries, history: history, at: now)
        guard let anchorDate else { return [] }

        let anchorDay = calendar.startOfDay(for: anchorDate)
        let milestones = [3, 7, 14, 30]
        var result: [UNNotificationRequest] = []

        for days in milestones {
            guard let targetDay = calendar.date(byAdding: .day, value: days, to: anchorDay) else { continue }
            let fireDate = dateFromMinutes(milestoneMinutes, on: targetDay)
            let interval = fireDate.timeIntervalSince(now)
            guard interval > 60, interval <= 30 * 24 * 60 * 60 else { continue }

            let (title, body) = buildMilestoneCopy(
                days: days,
                discreet: discreet,
                companionName: context.companionName
            )
            result.append(makeCalendarRequest(
                identifier: "\(Key.prefix)milestone.\(days)",
                title: title,
                body: body,
                fireDate: fireDate,
                destination: .today
            ))
        }
        return result
    }

    private func buildMilestoneCopy(days: Int, discreet: Bool, companionName: String) -> (String, String) {
        let unlockHint = days == 3 ? "，伙伴商店已解锁「特制爱心便当」" : ""
        switch tone {
        case .concise:
            let title = discreet ? "连续平稳满 \(days) 天" : "连续 \(days) 天未自慰"
            let body = "新的节律节点已达成\(unlockHint)，继续保持。"
            return (title, body)

        case .companion:
            let title = "\(companionName)：满 \(days) 天啦！"
            let phrase = discreet ? "连续平稳保持 \(days) 天" : "已经 \(days) 天没有自慰"
            let body = "太棒了，你已经\(phrase)\(unlockHint)！"
            return (title, body)
        }
    }

    // MARK: - Companion Morning Greeting

    private func buildMorningGreetingRequest(context: NotificationSyncContext) -> UNNotificationRequest {
        let normalized = ((morningGreetingMinutes % 1440) + 1440) % 1440
        var components = DateComponents()
        components.hour = normalized / 60
        components.minute = normalized % 60

        let title: String
        let body: String
        switch tone {
        case .concise:
            title = "早安问候"
            body = "新的一天开始了，可在首页领取今日早安专注点数。"
        case .companion:
            title = "\(context.companionName)：早安"
            body = context.companionCharacter == .momo
                ? "早呀！今天也别让手机牵着走，先来领个早安点数吧。"
                : "早呀，给你留了一份今天的问候礼物，记得来领哦。"
        }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["destination": NotificationDestination.today.rawValue]

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        return UNNotificationRequest(identifier: "\(Key.prefix)morning", content: content, trigger: trigger)
    }

    // MARK: - Weekly Summary

    private func buildWeeklyReportRequests(
        context: NotificationSyncContext,
        history: CheckInHistory<CheckIn>,
        discreet: Bool,
        now: Date
    ) -> [UNNotificationRequest] {
        var result: [UNNotificationRequest] = []
        let todayStart = calendar.startOfDay(for: now)
        let weekday = calendar.component(.weekday, from: todayStart) // 1 = Sunday
        let daysUntilSunday = (1 - weekday + 7) % 7

        for weekOffset in 0..<2 {
            let addDays = daysUntilSunday + weekOffset * 7
            guard let sunday = calendar.date(byAdding: .day, value: addDays, to: todayStart) else { continue }
            let fireDate = dateFromMinutes(weeklyReportMinutes, on: sunday)
            guard fireDate.timeIntervalSince(now) > 60 else { continue }

            let summary = weeklySummaryStats(history: history, weekEndingAt: fireDate)
            let (title, body) = buildWeeklyReportCopy(
                avgScore: summary.avgScore,
                thisWeekTakeoffs: summary.thisWeekTakeoffs,
                lastWeekTakeoffs: summary.lastWeekTakeoffs,
                redirects: summary.redirects,
                discreet: discreet,
                companionName: context.companionName
            )
            result.append(makeCalendarRequest(
                identifier: "\(Key.prefix)weekly.\(dayStamp(fireDate))",
                title: title,
                body: body,
                fireDate: fireDate,
                destination: .insights
            ))
        }
        return result
    }

    private func buildWeeklyReportCopy(
        avgScore: Int,
        thisWeekTakeoffs: Int,
        lastWeekTakeoffs: Int,
        redirects: Int,
        discreet: Bool,
        companionName: String
    ) -> (String, String) {
        let diff = thisWeekTakeoffs - lastWeekTakeoffs
        let compareText: String
        if diff < 0 {
            compareText = "较上周少 \(-diff) 次"
        } else if diff > 0 {
            compareText = "较上周多 \(diff) 次"
        } else {
            compareText = "与上周持平"
        }

        switch tone {
        case .concise:
            let title = "本周自律周报 · 均分 \(avgScore)"
            let body = discreet
                ? "本周成功转移 \(redirects) 次，点击查看 7 天趋势变化。"
                : "本周自慰 \(thisWeekTakeoffs) 次（\(compareText)），成功转移 \(redirects) 次。"
            return (title, body)

        case .companion:
            let title = "\(companionName)的周日复盘"
            let body = discreet
                ? "这周平均自律分 \(avgScore)，成功转移了 \(redirects) 次，点进来一起看看趋势吧。"
                : "这周均分 \(avgScore)，自慰 \(thisWeekTakeoffs) 次（\(compareText)），成功转移 \(redirects) 次。"
            return (title, body)
        }
    }

    // MARK: - Dynamic Event Notifications

    private func buildUrgeFollowUpRequest(
        context: NotificationSyncContext,
        history: CheckInHistory<CheckIn>,
        discreet: Bool,
        now: Date
    ) -> UNNotificationRequest? {
        let delaySeconds = TimeInterval(max(5, urgeFollowUpDelayMinutes) * 60)
        // Only react to recent real-time urges (ignore historical backfills).
        guard let latestUrge = context.entries.first(where: {
            $0.kind == .urge
                && $0.date <= now.addingTimeInterval(60)
                && now.timeIntervalSince($0.date) <= delaySeconds
        }) else {
            return nil
        }

        // Cancel follow-up if the user already resolved or slipped after that urge.
        let resolvedAfterUrge = context.entries.contains {
            $0.date > latestUrge.date
                && ($0.kind == .redirected || $0.kind == .masturbation || $0.kind == .explicitContent)
        }
        guard !resolvedAfterUrge else { return nil }

        let fireDate = max(now.addingTimeInterval(5), latestUrge.date.addingTimeInterval(delaySeconds))
        let todayRange = calendar.dateInterval(of: .day, for: now)
        let todayEntries = todayRange.map { history.entries(from: $0.start, through: now) } ?? []
        let urgesToday = todayEntries.count { $0.kind == .urge }
        let redirectsToday = todayEntries.count { $0.kind == .redirected }
        let unresolvedToday = max(1, urgesToday - redirectsToday)

        let (title, body) = buildUrgeFollowUpCopy(
            delayMinutes: urgeFollowUpDelayMinutes,
            unresolvedCountToday: unresolvedToday,
            discreet: discreet,
            companionName: context.companionName,
            companionCharacter: context.companionCharacter
        )

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = Category.urgeFollowUp
        content.userInfo = ["destination": NotificationDestination.today.rawValue]

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(5, fireDate.timeIntervalSince(now)),
            repeats: false
        )
        return UNNotificationRequest(identifier: "\(Key.prefix)dynamic.urgeFollowUp", content: content, trigger: trigger)
    }

    private func buildUrgeFollowUpCopy(
        delayMinutes: Int,
        unresolvedCountToday: Int,
        discreet: Bool,
        companionName: String,
        companionCharacter: CompanionCharacter
    ) -> (String, String) {
        let isFrequent = unresolvedCountToday >= 2
        switch tone {
        case .concise:
            let title = isFrequent ? "冲动降温提醒" : "欲望回访"
            if isFrequent {
                let body = "今天已多次出现波动，先离开屏幕洗把脸或慢呼吸 1 分钟，稳住后可一键记为「成功转移」。"
                return (title, body)
            }
            let body = discreet
                ? "\(delayMinutes) 分钟过去了，刚才的波动稳住了吗？长按可直接记为「成功转移」。"
                : "\(delayMinutes) 分钟过去了，冲动退下去了吗？稳住了就一键记为「成功转移」加分。"
            return (title, body)

        case .companion:
            let title = isFrequent ? "\(companionName)：先缓一缓" : "\(companionName)来问候啦"
            if isFrequent {
                let body = companionCharacter == .momo
                    ? "今天念头反复来咯，先起身喝杯水离开屏幕 5 分钟，稳住了回来告诉我！"
                    : "今天波动有点频繁，陪我慢慢呼吸一分钟吧，稳住后点一下「成功转移」哦。"
                return (title, body)
            }
            let body = companionCharacter == .momo
                ? "\(delayMinutes) 分钟过去啦，刚才稳住了吗？点一下记为「成功转移」顺手拿 +30 点数！"
                : "刚才那阵念头退下去了吗？如果已经稳住啦，点一下记为「成功转移」还能存 +30 专注点数哦。"
            return (title, body)
        }
    }

    private func buildPostTakeoffCareRequest(
        context: NotificationSyncContext,
        history: CheckInHistory<CheckIn>,
        discreet: Bool,
        now: Date
    ) -> UNNotificationRequest? {
        let careDelay: TimeInterval = 30 * 60
        // Only trigger for real-time records made within the last 30 minutes.
        guard let latestTakeoff = context.entries.first(where: {
            $0.kind == .masturbation
                && $0.date <= now.addingTimeInterval(60)
                && now.timeIntervalSince($0.date) <= careDelay
        }) else {
            return nil
        }

        let gapWindow = TimeInterval(ScoreBreakdown.takeoffGapHours * 3600)
        let hadRecentPrevious = context.entries.contains {
            $0.id != latestTakeoff.id
                && $0.kind == .masturbation
                && $0.date <= latestTakeoff.date
                && latestTakeoff.date.timeIntervalSince($0.date) < gapWindow
        }
        let rolling7Count = countRolling7DayTakeoffs(entries: context.entries, at: latestTakeoff.date)
        let band = ScoreBand.band(for: history.score(at: now))
        let needsGentleCare = hadRecentPrevious
            || rolling7Count > ScoreBreakdown.takeoffLimit
            || band == .adjusting
            || band == .caring

        guard needsGentleCare else { return nil }

        let fireDate = max(now.addingTimeInterval(10), latestTakeoff.date.addingTimeInterval(careDelay))
        let adjustedFireDate = deferIfQuietHours(fireDate)

        let title: String
        let body: String
        switch tone {
        case .concise:
            title = "节律恢复提示"
            body = discreet
                ? "近期节奏较密集，接下来 48 小时留足休息间隔，自律分很快会回升。"
                : "近期自慰较密集，接下来 48 小时给身体留出恢复间隔，避免连续下滑。"
        case .companion:
            title = "\(context.companionName)的轻声提醒"
            if context.isAdjusting {
                body = "不用自责，先喝口水休息一下。接下来两天放慢节奏，也可以来找我吃块马卡龙重新开始。"
            } else {
                body = discreet
                    ? "刚才节奏有点紧，先歇一歇吧，接下来 48 小时我们一起把状态拉回来。"
                    : "这段时间有点频繁啦，先好好休息，接下来 48 小时稳一稳节奏很快就能恢复。"
            }
        }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["destination": NotificationDestination.today.rawValue]

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(10, adjustedFireDate.timeIntervalSince(now)),
            repeats: false
        )
        return UNNotificationRequest(identifier: "\(Key.prefix)dynamic.takeoffCare", content: content, trigger: trigger)
    }

    private func buildTakeoff48hRecoveryRequest(
        context: NotificationSyncContext,
        discreet: Bool,
        now: Date
    ) -> UNNotificationRequest? {
        guard let latestTakeoff = context.entries.first(where: {
            $0.kind == .masturbation && $0.date <= now
        }) else {
            return nil
        }

        let recoveryDate = latestTakeoff.date.addingTimeInterval(TimeInterval(ScoreBreakdown.takeoffGapHours * 3600))
        guard recoveryDate > now else { return nil }

        let adjustedFireDate = deferIfQuietHours(recoveryDate)
        let title: String
        let body: String
        switch tone {
        case .concise:
            title = "48 小时恢复期达成"
            body = discreet
                ? "距离上次波动已满 48 小时，节奏重新回到平稳区间。"
                : "距离上次自慰已满 48 小时，已走出密集期，节奏恢复平稳。"
        case .companion:
            title = "\(context.companionName)：节奏稳回来啦"
            body = discreet
                ? "已经平稳度过 48 小时恢复期了，状态正在慢慢回升哦。"
                : "距离上次自慰已经满 48 小时啦，身体和节奏都缓过来了，继续加油！"
        }

        return makeCalendarRequest(
            identifier: "\(Key.prefix)dynamic.recovery48h",
            title: title,
            body: body,
            fireDate: adjustedFireDate,
            destination: .today
        )
    }

    // MARK: - Helpers

    private func makeCalendarRequest(
        identifier: String,
        title: String,
        body: String,
        fireDate: Date,
        destination: NotificationDestination,
        categoryIdentifier: String? = nil
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["destination": destination.rawValue]
        if let categoryIdentifier {
            content.categoryIdentifier = categoryIdentifier
        }

        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }

    private func deferIfQuietHours(_ date: Date) -> Date {
        let minutes = minutesFromDate(date)
        // Quiet hours: 00:00 ..< 07:30 -> defer to 08:30 the same morning.
        if minutes < 7 * 60 + 30 {
            return dateFromMinutes(8 * 60 + 30, on: date)
        }
        return date
    }

    private func isInEveningGiftWindow(_ minutes: Int) -> Bool {
        minutes >= 22 * 60 && minutes < 24 * 60
    }

    private func dayStamp(_ date: Date) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    private func daysSinceLastTakeoff(in entries: [CheckIn], at date: Date) -> Int? {
        guard let latest = entries.first(where: { $0.kind == .masturbation && $0.date <= date }) else { return nil }
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: latest.date),
            to: calendar.startOfDay(for: date)
        ).day
    }

    private func countTakeoffsInCurrentWeek(history: CheckInHistory<CheckIn>, at date: Date) -> Int {
        var mondayCalendar = calendar
        mondayCalendar.firstWeekday = 2
        let weekStart = mondayCalendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        return history.entries(from: weekStart, through: date).count { $0.kind == .masturbation }
    }

    private func countRolling7DayTakeoffs(entries: [CheckIn], at date: Date) -> Int {
        let start = date.addingTimeInterval(-TimeInterval(ScoreBreakdown.takeoffWindowDays * 24 * 3600))
        return entries.count { $0.kind == .masturbation && $0.date >= start && $0.date <= date }
    }

    private func lastTakeoffOrDisruptionAnchor(
        entries: [CheckIn],
        history: CheckInHistory<CheckIn>,
        at now: Date
    ) -> Date? {
        if let lastTakeoff = entries.first(where: { $0.kind == .masturbation && $0.date <= now })?.date {
            return lastTakeoff
        }
        if let start = calendar.date(byAdding: .day, value: -59, to: calendar.startOfDay(for: now)),
           let disruption = history.lastRhythmDisruption(from: start, through: now) {
            return disruption
        }
        return entries.last(where: { $0.date <= now })?.date
    }

    private func inferredPeakGuardMinutes(from entries: [CheckIn], now: Date) -> Int? {
        let cutoff = now.addingTimeInterval(-30 * 24 * 3600)
        let relevant = entries.filter {
            $0.date >= cutoff && $0.date <= now
                && ($0.kind == .masturbation || $0.kind == .urge || $0.kind == .explicitContent)
        }
        guard relevant.count >= 3 else { return nil }

        var buckets: [Int: [Int]] = [:]
        for entry in relevant {
            let mins = minutesFromDate(entry.date)
            let hour = mins / 60
            buckets[hour, default: []].append(mins)
        }

        // Pick the most frequent hour; on ties, prefer evening/late-night hours.
        let best = buckets.max { lhs, rhs in
            if lhs.value.count != rhs.value.count {
                return lhs.value.count < rhs.value.count
            }
            return nightPriority(lhs.key) < nightPriority(rhs.key)
        }
        guard let minutesList = best?.value, !minutesList.isEmpty else { return nil }
        let avgMinutes = minutesList.reduce(0, +) / minutesList.count
        return ((avgMinutes - 15) + 1440) % 1440
    }

    private func nightPriority(_ hour: Int) -> Int {
        switch hour {
        case 21...23: 30 + hour
        case 0...2: 20 + (2 - hour)
        default: hour
        }
    }

    private func weeklySummaryStats(
        history: CheckInHistory<CheckIn>,
        weekEndingAt date: Date
    ) -> (avgScore: Int, thisWeekTakeoffs: Int, lastWeekTakeoffs: Int, redirects: Int) {
        let endDay = calendar.startOfDay(for: date)
        guard let weekStart = calendar.date(byAdding: .day, value: -6, to: endDay),
              let prevWeekStart = calendar.date(byAdding: .day, value: -13, to: endDay) else {
            return (history.score(at: date), 0, 0, 0)
        }

        var scoreSum = 0
        for offset in 0..<7 {
            let sampleDay = calendar.date(byAdding: .day, value: offset, to: weekStart) ?? date
            let sampleDate = offset == 6
                ? date
                : (calendar.date(byAdding: .hour, value: 22, to: sampleDay) ?? sampleDay)
            scoreSum += history.score(at: sampleDate)
        }
        let avgScore = Int((Double(scoreSum) / 7.0).rounded())

        let thisWeek = history.entries(from: weekStart, through: date)
        let lastWeek = history.entries(from: prevWeekStart, until: weekStart)

        return (
            avgScore: avgScore,
            thisWeekTakeoffs: thisWeek.count { $0.kind == .masturbation },
            lastWeekTakeoffs: lastWeek.count { $0.kind == .masturbation },
            redirects: thisWeek.count { $0.kind == .redirected }
        )
    }

    // MARK: - Delegate Bridge

    private final class DelegateBridge: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
        let onResponse: @Sendable (String, NotificationDestination?) -> Void

        init(onResponse: @escaping @Sendable (String, NotificationDestination?) -> Void) {
            self.onResponse = onResponse
        }

        func userNotificationCenter(
            _ center: UNUserNotificationCenter,
            willPresent notification: UNNotification
        ) async -> UNNotificationPresentationOptions {
            [.banner, .sound, .list]
        }

        func userNotificationCenter(
            _ center: UNUserNotificationCenter,
            didReceive response: UNNotificationResponse
        ) async {
            let raw = response.notification.request.content.userInfo["destination"] as? String
            let destination = raw.flatMap(NotificationDestination.init(rawValue:))
            onResponse(response.actionIdentifier, destination)
        }
    }
}
