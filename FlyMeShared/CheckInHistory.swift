import Foundation

protocol DatedCheckIn {
    var kind: CheckInKind { get }
    var date: Date { get }
}

struct ScoreBreakdown {
    static let baseScore = 68
    static let windowDays = 14
    static let takeoffGapHours = 48
    static let takeoffWindowDays = 7
    static let takeoffLimit = 3
    static let maxStabilityBonus = 14.0
    static let maxRedirectionSupport = 14.0
    static let maxTakeoffBonus = 5.0

    let stabilityBonus: Double
    let redirectionSupport: Double
    let takeoffAdjustment: Double
    let explicitContentImpact: Double

    var score: Int {
        let total = Double(Self.baseScore)
            + stabilityBonus
            + redirectionSupport
            + takeoffAdjustment
            - explicitContentImpact
        return min(100, max(0, Int(total.rounded())))
    }
}

struct CheckInHistory<Record: DatedCheckIn> {
    let entries: [Record]
    let calendar: Calendar

    func entries(from start: Date, until end: Date) -> ArraySlice<Record> {
        guard start < end else { return [] }
        let first = entryBoundary { $0 < end }
        let pastLast = entryBoundary { $0 < start }
        return entries[first..<pastLast]
    }

    func entries(from start: Date, through end: Date) -> ArraySlice<Record> {
        guard start <= end else { return [] }
        let first = entryBoundary { $0 <= end }
        let pastLast = entryBoundary { $0 < start }
        return entries[first..<pastLast]
    }

    // Entries are kept in descending date order. The predicate identifies the start of the older suffix.
    func entryBoundary(where belongsToSuffix: (Date) -> Bool) -> Int {
        var lower = entries.startIndex
        var upper = entries.endIndex
        while lower < upper {
            let middle = lower + (upper - lower) / 2
            if belongsToSuffix(entries[middle].date) {
                upper = middle
            } else {
                lower = middle + 1
            }
        }
        return lower
    }

    func lastRhythmDisruption(from start: Date, through end: Date) -> Date? {
        scoringEvents(from: start, through: end).last { $0.effect.disruptsRhythm }?.date
    }

    func stableDays(at referenceDate: Date) -> Int {
        let today = calendar.startOfDay(for: referenceDate)
        guard let earliest = entries.last?.date, earliest <= referenceDate,
              let start = calendar.date(byAdding: .day, value: -59, to: today) else { return 0 }
        if let interruption = lastRhythmDisruption(from: start, through: referenceDate) {
            return calendar.dateComponents([.day], from: calendar.startOfDay(for: interruption), to: today).day ?? 0
        }
        let firstDay = max(start, calendar.startOfDay(for: earliest))
        return (calendar.dateComponents([.day], from: firstDay, to: today).day ?? 0) + 1
    }

    func score(at referenceDate: Date) -> Int {
        scoreBreakdown(at: referenceDate).score
    }

    func yesterdayScore(at referenceDate: Date) -> Int {
        let todayStart = calendar.startOfDay(for: referenceDate)
        let yesterdayEnd = Date(timeIntervalSinceReferenceDate: todayStart.timeIntervalSinceReferenceDate.nextDown)
        return score(at: yesterdayEnd)
    }

    func scoreWindowStart(at referenceDate: Date) -> Date {
        let today = calendar.startOfDay(for: referenceDate)
        return calendar.date(byAdding: .day, value: 1 - ScoreBreakdown.windowDays, to: today) ?? today
    }

    func scoreBreakdown(at referenceDate: Date) -> ScoreBreakdown {
        let today = calendar.startOfDay(for: referenceDate)
        let windowDays = ScoreBreakdown.windowDays
        var days = Array(repeating: ScoredDay(), count: windowDays)

        for event in scoringEvents(from: scoreWindowStart(at: referenceDate), through: referenceDate) {
            guard let age = calendar.dateComponents([.day], from: calendar.startOfDay(for: event.date), to: today).day,
                  days.indices.contains(age) else { continue }

            switch event.effect {
            case .urge:
                days[age].urges += 1
            case .redirection:
                days[age].redirections += 1
            case .explicitContent:
                days[age].explicitContentCount += 1
            case let .takeoff(credit, pressure):
                days[age].takeoffCredit = max(days[age].takeoffCredit, credit)
                days[age].takeoffPressure = max(days[age].takeoffPressure, pressure)
            }
        }

        var redirectionCredit = 0.0
        var unresolvedUrgeDrag = 0.0
        var takeoffBonus = 0.0
        var takeoffPenalty = 0.0
        var weightedDenseDays = 0.0
        var explicitContentImpact = 0.0
        var weightedExplicitContentDays = 0.0

        for (age, day) in days.enumerated() {
            let weight = exp(-Double(age) / 6.0)

            if day.redirections > 0 {
                // First redirection contributes +2.8, diminishing up to +4.2 per day.
                // Resolving all logged urges on that day adds a +1.0 mastery bonus.
                let baseRedirection = 4.2 - 1.4 / Double(day.redirections)
                let resolvedBonus = (day.urges > 0 && day.redirections >= day.urges) ? 1.0 : 0.0
                redirectionCredit += (baseRedirection + resolvedBonus) * weight
            }

            if day.urges > day.redirections {
                // Only unresolved urges incur a mild penalty: -2.0 for the first, diminishing up to -3.5/day.
                let unresolved = day.urges - day.redirections
                unresolvedUrgeDrag += (3.5 - 1.5 / Double(unresolved)) * weight
            }

            if day.explicitContentCount > 0 {
                // First explicit slip costs 6.5, diminishing up to 10.0 on the same day.
                explicitContentImpact += (10.0 - 3.5 / Double(day.explicitContentCount)) * weight
                weightedExplicitContentDays += weight
            }

            if day.takeoffPressure > 0 {
                takeoffPenalty += 11.0 * day.takeoffPressure * weight
                if day.takeoffPressure >= 0.4 {
                    weightedDenseDays += weight
                }
            }
            if day.takeoffCredit > 0 {
                takeoffBonus += day.takeoffCredit * (1.0 - day.takeoffPressure) * weight
            }
        }

        // Consecutive stable days reward: +1.1/day in first week (+7.7), tapering to +14 across 3 weeks.
        // Passive silence tops out at ~82; reaching 85+ requires active redirection or balanced rhythm.
        let streak = stableDays(at: referenceDate)
        let firstWeek = Double(min(streak, 7)) * 1.1
        let extraWeeks = Double(max(0, min(streak, 21) - 7)) * (6.3 / 14.0)
        let stabilityBonus = min(ScoreBreakdown.maxStabilityBonus, firstWeek + extraWeeks)

        let redirectionSupport = min(ScoreBreakdown.maxRedirectionSupport, redirectionCredit) - unresolvedUrgeDrag
        let denseMultiplier = 1.0 + 0.20 * min(3.0, max(0.0, weightedDenseDays - 1.0))
        let takeoffAdjustment = min(ScoreBreakdown.maxTakeoffBonus, takeoffBonus) - takeoffPenalty * denseMultiplier
        let contentMultiplier = 1.0 + 0.22 * min(4.0, max(0.0, weightedExplicitContentDays - 1.0))

        return ScoreBreakdown(
            stabilityBonus: stabilityBonus,
            redirectionSupport: redirectionSupport,
            takeoffAdjustment: takeoffAdjustment,
            explicitContentImpact: explicitContentImpact * contentMultiplier
        )
    }

    private func scoringEvents(from start: Date, through end: Date) -> [(date: Date, effect: ScoringEffect)] {
        let day: TimeInterval = 24 * 60 * 60
        let gap = Double(ScoreBreakdown.takeoffGapHours) * 60 * 60
        let week = Double(ScoreBreakdown.takeoffWindowDays) * day
        let contextStart = start.addingTimeInterval(-(week + day))
        var previousTakeoffs: [Date] = []

        return entries(from: contextStart, through: end).reversed().compactMap { entry in
            let effect: ScoringEffect
            switch entry.kind {
            case .masturbation:
                let spacing = previousTakeoffs.last.map { entry.date.timeIntervalSince($0) } ?? .infinity
                let weeklySpan = previousTakeoffs.count == ScoreBreakdown.takeoffLimit
                    ? entry.date.timeIntervalSince(previousTakeoffs[0]) : .infinity
                let shortGapPressure = max(0, 1 - spacing / gap)
                let weeklyPressure = min(1, max(0, (week - weeklySpan) / day))
                let regularity = max(0, min(1, (spacing - gap) / day, (week + day - spacing) / day))
                effect = .takeoff(credit: 2.0 * regularity, pressure: max(shortGapPressure, weeklyPressure))
                previousTakeoffs.append(entry.date)
                if previousTakeoffs.count > ScoreBreakdown.takeoffLimit { previousTakeoffs.removeFirst() }
            case .urge:
                effect = .urge
            case .redirected:
                effect = .redirection
            case .explicitContent:
                effect = .explicitContent
            case .intimacy, .nocturnalEmission:
                return nil
            }
            return entry.date >= start ? (entry.date, effect) : nil
        }
    }

    private enum ScoringEffect {
        case urge
        case redirection
        case explicitContent
        case takeoff(credit: Double, pressure: Double)

        var disruptsRhythm: Bool {
            switch self {
            case .urge, .redirection: false
            case .explicitContent: true
            case .takeoff(_, let pressure): pressure >= 0.5
            }
        }
    }

    private struct ScoredDay {
        var urges = 0
        var redirections = 0
        var explicitContentCount = 0
        var takeoffCredit = 0.0
        var takeoffPressure = 0.0
    }
}
