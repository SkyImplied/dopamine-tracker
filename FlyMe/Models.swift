import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct CheckIn: Codable, Equatable, Identifiable, Sendable, DatedCheckIn {
    let id: UUID
    let kind: CheckInKind
    let date: Date
    let note: String
    let subtype: MasturbationSubtype?

    init(
        id: UUID = UUID(),
        kind: CheckInKind,
        date: Date = .now,
        note: String = "",
        subtype: MasturbationSubtype? = nil
    ) {
        self.id = id
        self.kind = kind
        self.date = date
        self.note = note
        self.subtype = kind == .masturbation ? subtype : nil
    }

    func displayTitle(discreetMode: Bool) -> String {
        guard kind == .masturbation, !discreetMode else {
            return kind.displayTitle(discreetMode: discreetMode)
        }
        return "\(kind.title) · \((subtype ?? .solo).title)"
    }
}

struct FriendTakeoffValue: Equatable, Sendable {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 60 * 60)!
        return calendar
    }

    let monthStart: Date
    let count: Int
    let lastTakeoffAt: Date?
}

enum TrendRange: String, CaseIterable, Identifiable {
    case week = "近一周"
    case month = "近一个月"
    case halfYear = "近半年"
    case year = "近 1 年"

    var id: Self { self }

    var bucketCount: Int {
        switch self {
        case .week: 7
        case .month: 30
        case .halfYear: 26
        case .year: 12
        }
    }

    var bucketComponent: Calendar.Component {
        switch self {
        case .week, .month: .day
        case .halfYear: .weekOfYear
        case .year: .month
        }
    }

}

enum TrendMetric: String, CaseIterable, Identifiable {
    case urge
    case redirected
    case masturbation
    case intimacy
    case explicitContent
    case nocturnalEmission

    var id: Self { self }

    var title: String {
        switch self {
        case .urge: CheckInKind.urge.title
        case .redirected: CheckInKind.redirected.title
        case .masturbation: CheckInKind.masturbation.title
        case .intimacy: CheckInKind.intimacy.title
        case .explicitContent: CheckInKind.explicitContent.title
        case .nocturnalEmission: CheckInKind.nocturnalEmission.title
        }
    }

    var symbol: String {
        switch self {
        case .urge: CheckInKind.urge.symbol
        case .redirected: CheckInKind.redirected.symbol
        case .masturbation: CheckInKind.masturbation.symbol
        case .intimacy: CheckInKind.intimacy.symbol
        case .explicitContent: CheckInKind.explicitContent.symbol
        case .nocturnalEmission: CheckInKind.nocturnalEmission.symbol
        }
    }

    var tint: Color {
        switch self {
        case .urge: CheckInKind.urge.tint
        case .redirected: CheckInKind.redirected.tint
        case .masturbation: CheckInKind.masturbation.tint
        case .intimacy: CheckInKind.intimacy.tint
        case .explicitContent: CheckInKind.explicitContent.tint
        case .nocturnalEmission: CheckInKind.nocturnalEmission.tint
        }
    }

    var kind: CheckInKind {
        switch self {
        case .urge: .urge
        case .redirected: .redirected
        case .masturbation: .masturbation
        case .intimacy: .intimacy
        case .explicitContent: .explicitContent
        case .nocturnalEmission: .nocturnalEmission
        }
    }

    func displayTitle(discreetMode: Bool, coded: Bool = true) -> String {
        kind.displayTitle(discreetMode: discreetMode, coded: coded)
    }

    func displaySymbol(discreetMode: Bool) -> String {
        kind.displaySymbol(discreetMode: discreetMode)
    }

    func displayTint(discreetMode: Bool) -> Color {
        kind.displayTint(discreetMode: discreetMode)
    }
}

struct TrendPoint: Identifiable {
    let metric: TrendMetric
    let date: Date
    let value: Double
    var id: String { "\(metric.rawValue)-\(date.timeIntervalSinceReferenceDate)" }
}

struct ScoreTrendPoint: Identifiable {
    let date: Date
    let score: Double
    var id: Date { date }
}

struct TrendRangeSummary: Equatable {
    let averageScore: Int
    let totalEntries: Int
    let redirectRate: Int
    let hasUrgeOrRedirect: Bool
}

struct ScoreAlert: Identifiable {
    let id = UUID()
    let currentScore: Int

    var band: ScoreBand { .band(for: currentScore) }
}

enum CloudCheckInChange: Codable, Equatable, Sendable {
    case save(CheckIn)
    case delete
}

private struct CloudCheckInState: Codable, Equatable {
    var entries: [CheckIn] = []
    var pending: [UUID: CloudCheckInChange] = [:]
    var deletedIDs: Set<UUID> = []
    var lastSyncDate: Date? = nil
}

extension CheckIn {
    func mergingImport(_ imported: CheckIn) -> CheckIn {
        if imported.date > date { return imported }
        if imported.date == date, kind == .masturbation, imported.kind == .masturbation,
           subtype == nil, let newSubtype = imported.subtype {
            return CheckIn(id: id, kind: kind, date: date, note: note, subtype: newSubtype)
        }
        return self
    }
}

@Observable
final class CheckInStore {
    private(set) var entries: [CheckIn] = [] {
        didSet {
            refreshScore()
            onEntriesChange?(entries)
        }
    }
    private(set) var localEntries: [CheckIn] = []
    private(set) var activeCloudKey: String?
    private var cloudState = CloudCheckInState()
    private let key = "private.checkins.v1"
    private let defaults: UserDefaults
    @ObservationIgnored private let onEntriesChange: (([CheckIn]) -> Void)?
    @ObservationIgnored private let onEntriesAdded: (([CheckIn]) -> Void)?
    @ObservationIgnored private let onEntriesDeleted: ((Set<UUID>, String?) -> Void)?
    private let calendar = Calendar.autoupdatingCurrent
    private var scoreReferenceDate = Date.now

    private var history: CheckInHistory<CheckIn> {
        CheckInHistory(entries: entries, calendar: calendar)
    }

    init(
        defaults: UserDefaults = .standard,
        onEntriesChange: (([CheckIn]) -> Void)? = nil,
        onEntriesDeleted: ((Set<UUID>, String?) -> Void)? = nil,
        onEntriesAdded: (([CheckIn]) -> Void)? = nil
    ) {
        self.defaults = defaults
        self.onEntriesChange = onEntriesChange
        self.onEntriesDeleted = onEntriesDeleted
        self.onEntriesAdded = onEntriesAdded
        localEntries = readLocalEntries()
        entries = localEntries
    }

    var pendingCloudChanges: [UUID: CloudCheckInChange] { cloudState.pending }
    var lastCloudSyncDate: Date? { cloudState.lastSyncDate }

    func useCloudAccount(_ cloudKey: String?) {
        guard activeCloudKey != cloudKey else { return }
        activeCloudKey = cloudKey
        if let cloudKey {
            cloudState = readCloudState(cloudKey) ?? CloudCheckInState()
            entries = cloudState.entries
            writeCloudState(cloudState, key: cloudKey)
        } else {
            cloudState = CloudCheckInState()
            entries = localEntries
        }
    }

    func applyCloudRecords(_ records: [UUID: CloudCheckInChange], accountKey: String) {
        guard activeCloudKey == accountKey else { return }
        var updated = cloudState
        var merged: [UUID: CheckIn] = [:]
        for (id, record) in records {
            switch record {
            case .delete:
                updated.deletedIDs.insert(id)
                updated.pending.removeValue(forKey: id)
            case .save(let entry):
                if case .save(let pending) = updated.pending[id], entry.mergingImport(pending) == entry {
                    updated.pending.removeValue(forKey: id)
                }
                merged[id] = entry
            }
        }
        for (id, change) in updated.pending {
            if case .save(let entry) = change {
                merged[id] = entry
            }
        }
        updated.entries = merged.values.filter { !updated.deletedIDs.contains($0.id) }
            .sorted(by: Self.newestFirst)
        if updated.pending.isEmpty { updated.lastSyncDate = .now }
        guard updated != cloudState else { return }
        let deleted = updated.deletedIDs.subtracting(cloudState.deletedIDs)
        cloudState = updated
        if entries != updated.entries { entries = updated.entries }
        writeCloudState(updated, key: accountKey)
        if !deleted.isEmpty { onEntriesDeleted?(deleted, accountKey) }
    }

    @discardableResult
    func add(
        _ kind: CheckInKind,
        date: Date = .now,
        note: String = "",
        subtype: MasturbationSubtype? = nil
    ) -> ScoreAlert? {
        add([CheckIn(kind: kind, date: date, note: note, subtype: subtype)])
    }

    @discardableResult
    func add(_ newEntries: [CheckIn]) -> ScoreAlert? {
        guard let first = newEntries.first else { return nil }
        let now = Date.now
        let includesCurrentSetback = newEntries.contains {
            ($0.kind == .masturbation || $0.kind == .explicitContent)
                && $0.date <= now && calendar.isDate($0.date, inSameDayAs: now)
        }
        let previousBand = includesCurrentSetback ? ScoreBand.band(for: history.score(at: now)) : nil

        withAnimation(.spring(duration: 0.5, bounce: 0.22)) {
            if newEntries.count == 1 {
                entries.insert(first, at: entryBoundary { $0 <= first.date })
            } else {
                entries = (entries + newEntries).sorted(by: Self.newestFirst)
            }
        }
        save(changed: newEntries)
        onEntriesAdded?(newEntries)

        guard let previousBand, previousBand != .caring else { return nil }
        let currentScore = history.score(at: now)
        guard ScoreBand.band(for: currentScore) == .caring else { return nil }
        return ScoreAlert(currentScore: currentScore)
    }

    func addFromCompanion(_ entry: CheckIn, accountKey: String?) {
        if accountKey == activeCloudKey {
            guard !cloudState.deletedIDs.contains(entry.id),
                  !entries.contains(where: { $0.id == entry.id }) else { return }
            entries.insert(entry, at: entryBoundary { $0 < entry.date })
            save(changed: [entry])
        } else if let accountKey {
            guard accountKey.count == 64, accountKey.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
                  var saved = readCloudState(accountKey), !saved.deletedIDs.contains(entry.id),
                  !saved.entries.contains(where: { $0.id == entry.id }) else { return }
            saved.entries.append(entry)
            saved.entries.sort(by: Self.newestFirst)
            saved.pending[entry.id] = .save(entry)
            writeCloudState(saved, key: accountKey)
        } else {
            guard !localEntries.contains(where: { $0.id == entry.id }) else { return }
            writeLocalEntries((localEntries + [entry]).sorted(by: Self.newestFirst))
        }
    }

    func delete(_ entry: CheckIn) {
        guard entries.contains(where: { $0.id == entry.id }) else { return }
        entries.removeAll { $0.id == entry.id }
        save(deleted: [entry.id])
    }

    func delete(ids: Set<UUID>) {
        let removed = Set(entries.lazy.map(\.id)).intersection(ids)
        guard !removed.isEmpty else { return }
        withAnimation(.spring(duration: 0.4, bounce: 0.12)) {
            entries.removeAll { removed.contains($0.id) }
        }
        save(deleted: removed)
    }

    func backupDocument() -> CheckInBackupDocument {
        CheckInBackupDocument(entries: entries)
    }

    @discardableResult
    func restoreBackup(_ restored: [CheckIn]) -> Int {
        var merged = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { newest, _ in newest })
        var added = 0
        var changed: [UUID: CheckIn] = [:]

        for entry in restored where !cloudState.deletedIDs.contains(entry.id) {
            let replacement: CheckIn
            if let current = merged[entry.id] {
                replacement = current.mergingImport(entry)
                guard replacement != current else { continue }
            } else {
                added += 1
                replacement = entry
            }
            merged[entry.id] = replacement
            changed[entry.id] = replacement
        }
        if !changed.isEmpty {
            entries = merged.values.sorted(by: Self.newestFirst)
            save(changed: Array(changed.values))
        }
        return added
    }

    var todayEntries: [CheckIn] {
        Array(entries(on: .now))
    }

    func entries(on date: Date) -> ArraySlice<CheckIn> {
        guard let day = calendar.dateInterval(of: .day, for: date) else { return [] }
        return entries(from: day.start, until: day.end)
    }

    func entries(from start: Date, until end: Date) -> ArraySlice<CheckIn> {
        history.entries(from: start, until: end)
    }

    private func entryBoundary(where belongsToSuffix: (Date) -> Bool) -> Int {
        history.entryBoundary(where: belongsToSuffix)
    }

    var recentEntries: [CheckIn] {
        Array(entries.prefix(12))
    }

    func refreshScore() {
        scoreReferenceDate = .now
    }

    var nextFutureCheckInDate: Date? {
        let firstCurrent = entryBoundary { $0 <= scoreReferenceDate }
        return firstCurrent > 0 ? entries[firstCurrent - 1].date : nil
    }

    var scoreBreakdown: ScoreBreakdown {
        history.scoreBreakdown(at: scoreReferenceDate)
    }

    var score: Int { scoreBreakdown.score }

    var yesterdayScore: Int {
        history.yesterdayScore(at: scoreReferenceDate)
    }

    var scoreDelta: Int {
        score - yesterdayScore
    }

    var recentSevenDayScores: [Int] {
        let now = scoreReferenceDate
        let today = calendar.startOfDay(for: now)
        return (0..<7).reversed().map { offset in
            if offset == 0 { return score }
            guard let start = calendar.date(byAdding: .day, value: -offset, to: today),
                  let next = calendar.date(byAdding: .day, value: 1, to: start) else { return ScoreBreakdown.baseScore }
            let dayEnd = Date(timeIntervalSinceReferenceDate: next.timeIntervalSinceReferenceDate.nextDown)
            return history.score(at: min(dayEnd, now))
        }
    }

    func scoreForFriends() -> FriendScoreValue {
        let lastCheckIn = entries.first { $0.date <= scoreReferenceDate }.map {
            Date(timeIntervalSince1970: $0.date.timeIntervalSince1970.rounded(.down))
        }
        return FriendScoreValue(points: score, lastCheckInAt: lastCheckIn)
    }

    var takeoffLeaderboardMonth: DateInterval {
        FriendTakeoffValue.calendar.dateInterval(of: .month, for: scoreReferenceDate)!
    }

    func takeoffsForFriends() -> FriendTakeoffValue {
        let month = takeoffLeaderboardMonth
        let thisMonth = history.entries(from: month.start, through: scoreReferenceDate)
        let count = thisMonth.count { $0.kind == .masturbation }
        let lastTakeoff = entries.first { $0.kind == .masturbation && $0.date <= scoreReferenceDate }.map {
            Date(timeIntervalSince1970: ($0.date.timeIntervalSince1970 / 60).rounded(.down) * 60)
        }
        return FriendTakeoffValue(monthStart: month.start, count: count, lastTakeoffAt: lastTakeoff)
    }

    func companionRhythm(since firstDay: Date, at now: Date = .now) -> CompanionRhythm {
        let calendar = CompanionWallet.calendar
        let today = calendar.startOfDay(for: now)
        let previousEnd = Date(timeIntervalSinceReferenceDate: today.timeIntervalSinceReferenceDate.nextDown)
        let history = CheckInHistory(entries: entries, calendar: calendar)
        let earliestRecord = entries.last?.date ?? firstDay
        let streakStart = min(firstDay, calendar.startOfDay(for: earliestRecord))
        let lastDisruption = history.lastRhythmDisruption(from: streakStart, through: previousEnd)
        let firstClearDay = lastDisruption.flatMap {
            calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: $0))
        } ?? streakStart
        let clearDays = max(0, calendar.dateComponents([.day], from: firstClearDay, to: today).day ?? 0)
        return CompanionRhythm(
            completedDays: clearDays,
            todayDisruption: history.lastRhythmDisruption(from: today, through: now)
        )
    }

    var stableDays: Int {
        history.stableDays(at: scoreReferenceDate)
    }

    var redirectRate: Int {
        let urges = entries.filter { $0.kind == .urge }.count
        let redirects = entries.filter { $0.kind == .redirected }.count
        guard urges + redirects > 0 else { return 0 }
        return Int((Double(redirects) / Double(urges + redirects) * 100).rounded())
    }

    var weeklyCount: Int {
        let today = calendar.startOfDay(for: .now)
        guard let start = calendar.date(byAdding: .day, value: -6, to: today),
              let end = calendar.date(byAdding: .day, value: 1, to: today) else { return 0 }
        return entries(from: start, until: end).count
    }

    func trendPoints(range: TrendRange, metrics: Set<TrendMetric>) -> [TrendPoint] {
        let today = calendar.startOfDay(for: .now)
        let metrics = TrendMetric.allCases.filter { metrics.contains($0) }
        return (0..<range.bucketCount).reversed().flatMap { offset -> [TrendPoint] in
            guard let start = calendar.date(byAdding: range.bucketComponent, value: -offset, to: today),
                  let end = calendar.date(byAdding: range.bucketComponent, value: 1, to: start) else { return [] }
            let counts = countsByKind(in: entries(from: start, until: end))
            return metrics.map { metric in
                TrendPoint(metric: metric, date: start, value: Double(counts[metric.kind, default: 0]))
            }
        }
    }

    func scoreTrendPoints(range: TrendRange) -> [ScoreTrendPoint] {
        let now = scoreReferenceDate
        let today = calendar.startOfDay(for: now)
        return (0..<range.bucketCount).reversed().compactMap { offset in
            guard let start = calendar.date(byAdding: range.bucketComponent, value: -offset, to: today),
                  let end = calendar.date(byAdding: range.bucketComponent, value: 1, to: start) else { return nil }
            return ScoreTrendPoint(date: start, score: averageDailyScore(from: start, until: end, asOf: now))
        }
    }

    func trendTotals(range: TrendRange) -> [CheckInKind: Int] {
        guard let start = calendar.date(
            byAdding: range.bucketComponent,
            value: -(range.bucketCount - 1),
            to: calendar.startOfDay(for: .now)
        ) else { return [:] }
        return countsByKind(in: entries.prefix(entryBoundary { $0 < start }))
    }

    func trendRangeSummary(range: TrendRange, scorePoints: [ScoreTrendPoint]? = nil) -> TrendRangeSummary {
        let totals = trendTotals(range: range)
        let totalEntries = totals.values.reduce(0, +)
        let urges = totals[.urge, default: 0]
        let redirects = totals[.redirected, default: 0]
        let hasUrgeOrRedirect = urges + redirects > 0
        let rate = hasUrgeOrRedirect ? Int((Double(redirects) / Double(urges + redirects) * 100).rounded()) : 0
        let points = scorePoints ?? scoreTrendPoints(range: range)
        let avg = points.isEmpty ? score : Int((points.reduce(0) { $0 + $1.score } / Double(points.count)).rounded())
        return TrendRangeSummary(
            averageScore: avg,
            totalEntries: totalEntries,
            redirectRate: rate,
            hasUrgeOrRedirect: hasUrgeOrRedirect
        )
    }

    var kindCounts: [(kind: CheckInKind, count: Int)] {
        let counts = countsByKind(in: entries[...])
        return CheckInKind.allCases.map { kind in
            (kind, counts[kind, default: 0])
        }
        .filter { $0.count > 0 }
        .sorted { $0.count > $1.count }
    }

    private func countsByKind(in entries: ArraySlice<CheckIn>) -> [CheckInKind: Int] {
        entries.reduce(into: [:]) { counts, entry in
            counts[entry.kind, default: 0] += 1
        }
    }

    var recordedDays: Int {
        Set(entries.map { calendar.startOfDay(for: $0.date) }).count
    }

    var groupedEntries: [(date: Date, entries: [CheckIn])] {
        let groups = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.date) }
        return groups
            .map { (date: $0.key, entries: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.date > $1.date }
    }

    func aiTrendContext(includeDetailedCategories: Bool, discreetMode: Bool = false) -> String {
        let now = scoreReferenceDate
        let currentScore = score
        let previousWeekStart = history.scoreWindowStart(at: now)
        let recent = history.entries(from: previousWeekStart, through: now)
        let recentDays = Set(recent.map { calendar.startOfDay(for: $0.date) }).count
        let thisWeekStart = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) ?? now
        let previousWeekCount = recent.filter { $0.date < thisWeekStart }.count
        let thisWeekCount = recent.filter { $0.date >= thisWeekStart }.count
        let direction = thisWeekCount < previousWeekCount ? "减少" : thisWeekCount > previousWeekCount ? "增加" : "持平"

        var lines = [
            "当前自律指数：\(currentScore)/100（\(ScoreBand.band(for: currentScore).title)）",
            "当前稳定节奏：\(stableDays) 天",
            "成功转移率：\(redirectRate)%",
            "近 14 天共记录 \(recent.count) 次，覆盖 \(recentDays) 天",
            "近 7 天记录次数相较此前 7 天：\(direction)",
            "指数基于 68 基础分，结合连续稳定加成（最高 +14）、近 14 天指数衰减的转移加分与未化解欲望扣分（完成转移即抵消并加分）、以及节律和诱因评估。",
            "说明：分数仅用于观察趋势，不代表医学、心理诊断或人的价值。"
        ]

        if includeDetailedCategories {
            let details = CheckInKind.allCases.map { kind in
                "\(kind.displayTitle(discreetMode: discreetMode, coded: true)) \(recent.filter { $0.kind == kind }.count) 次"
            }.joined(separator: "；")
            lines.append("近 14 天详细分类：\(details)")
        }
        return lines.joined(separator: "\n")
    }

    private func save(changed: [CheckIn] = [], deleted: Set<UUID> = []) {
        if !deleted.isEmpty { onEntriesDeleted?(deleted, activeCloudKey) }
        guard let activeCloudKey else {
            writeLocalEntries(entries)
            return
        }

        cloudState.entries = entries
        cloudState.deletedIDs.formUnion(deleted)
        for entry in changed { cloudState.pending[entry.id] = .save(entry) }
        for id in deleted { cloudState.pending[id] = .delete }
        writeCloudState(cloudState, key: activeCloudKey)
    }

    private func writeLocalEntries(_ entries: [CheckIn]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: key)
        localEntries = entries
    }

    private func readLocalEntries() -> [CheckIn] {
        guard let data = defaults.data(forKey: key),
              let entries = try? JSONDecoder().decode([CheckIn].self, from: data) else { return [] }
        return entries.sorted(by: Self.newestFirst)
    }

    private func writeCloudState(_ state: CloudCheckInState, key: String) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: "private.checkins.cloud.v1." + key)
    }

    private func readCloudState(_ key: String) -> CloudCheckInState? {
        guard let data = defaults.data(forKey: "private.checkins.cloud.v1." + key) else { return nil }
        return try? JSONDecoder().decode(CloudCheckInState.self, from: data)
    }

    private static func newestFirst(_ first: CheckIn, _ second: CheckIn) -> Bool {
        if first.date == second.date { return first.id.uuidString < second.id.uuidString }
        return first.date > second.date
    }

    private func averageDailyScore(from start: Date, until end: Date, asOf referenceDate: Date) -> Double {
        var date = start
        var total = 0
        var days = 0
        while date < end && date <= referenceDate {
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
            let dayEnd = Date(timeIntervalSinceReferenceDate: next.timeIntervalSinceReferenceDate.nextDown)
            total += history.score(at: min(dayEnd, referenceDate))
            days += 1
            date = next
        }
        return days == 0 ? Double(ScoreBreakdown.baseScore) : Double(total) / Double(days)
    }
}

struct CheckInBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .plainText] }
    static var writableContentTypes: [UTType] { [.json] }
    let entries: [CheckIn]

    init(entries: [CheckIn] = []) {
        self.entries = entries
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        entries = try Self.decodeImport(from: data).entries
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try Self.encodeEntries(entries))
    }

    static func encodeEntries(_ entries: [CheckIn]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(entries)
    }

    static func decodeImport(from data: Data) throws -> CheckInImportResult {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let value = try decoder.singleValueContainer()
            if let seconds = try? value.decode(Double.self) {
                // FlyMe and 日常健康记录 store Swift Date values relative to 2001.
                return Date(timeIntervalSinceReferenceDate: seconds)
            }
            let timestamp = try value.decode(String.self)
            if let date = try? Date(timestamp, strategy: .iso8601) { return date }
            if let date = try? Date(timestamp, strategy: .iso8601.time(includingFractionalSeconds: true)) { return date }
            throw DecodingError.dataCorruptedError(in: value, debugDescription: "Invalid record date")
        }
        if let native = try? decoder.decode([CheckIn].self, from: data) {
            return CheckInImportResult(entries: native, skipped: 0)
        }
        guard let export = try? decoder.decode(HealthRecordExport.self, from: data) else {
            throw CheckInImportError.unsupportedFormat
        }
        let entries = export.healthRecords.compactMap(\.entry)
        if entries.isEmpty && !export.healthRecords.isEmpty {
            throw CheckInImportError.noSupportedRecords
        }
        return CheckInImportResult(entries: entries, skipped: export.healthRecords.count - entries.count)
    }
}

struct CheckInImportResult: Sendable {
    let entries: [CheckIn]
    let skipped: Int

    static func readCopy(from url: URL) async throws -> Self {
        try await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: url) else {
                throw CheckInImportError.unreadableFile
            }
            return try CheckInBackupDocument.decodeImport(from: data)
        }.value
    }
}

enum CheckInImportError: LocalizedError {
    case unreadableFile
    case unsupportedFormat
    case noSupportedRecords

    var errorDescription: String? {
        switch self {
        case .unreadableFile: "无法读取文件。请确认文件已下载，再重新选择。"
        case .unsupportedFormat: "文件格式不支持。请选择 FlyMe 备份或「日常健康记录」导出的 JSON。"
        case .noSupportedRecords: "文件里没有可导入的打卡记录。"
        }
    }
}

private struct HealthRecordExport: Decodable {
    let healthRecords: [ImportedRecord]

    struct ImportedRecord: Decodable {
        let entry: CheckIn?

        init(from decoder: Decoder) {
            entry = try? Record(from: decoder).checkIn()
        }
    }

    private struct Record: Decodable {
        let id: String
        let kind: String
        let date: Date
        let note: String?
        let subtype: String?

        func checkIn() throws -> CheckIn? {
            guard let kind = CheckInKind(rawValue: kind) else { return nil }
            // The export prefixes the original UUID with a timestamp and "_h_".
            let idSuffix = id.components(separatedBy: "_h_").last ?? id
            guard let id = UUID(uuidString: idSuffix) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let subtype = subtype.flatMap(MasturbationSubtype.init(rawValue:))
            return CheckIn(id: id, kind: kind, date: date, note: note ?? "", subtype: subtype)
        }
    }
}
