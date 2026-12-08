import Foundation

protocol DatedCheckIn {
    var kind: CheckInKind { get }
    var date: Date { get }
}

struct ScoreBreakdown {
    static let baseScore = 80
    static let windowDays = 14
    static let takeoffGapHours = 48
    static let takeoffWindowDays = 7
    static let takeoffLimit = 3

    let redirectionSupport: Double
    let takeoffAdjustment: Double
    let explicitContentImpact: Double

    var score: Int {
        let total = Double(Self.baseScore) + redirectionSupport + takeoffAdjustment - explicitContentImpact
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
            case .redirection:
                days[age].redirections += 1
            case .explicitContent:
                days[age].explicitContentCount += 1
            case let .takeoff(credit, pressure):
                days[age].takeoffCredit = max(days[age].takeoffCredit, credit)
                days[age].takeoffPressure = max(days[age].takeoffPressure, pressure)
            }
        }

        var redirectionSupport = 0.0
        var takeoffAdjustment = 0.0
        var explicitContentImpact = 0.0
        var weightedExplicitContentDays = 0.0
        for (age, day) in days.enumerated() {
            let weight = Double(windowDays - age) / Double(windowDays)

            if day.redirections > 0 {
                // The first redirection contributes 2.5 points, with diminishing returns up to 4 per day.
                redirectionSupport += (4 - 1.5 / Double(day.redirections)) * weight
            }
            if day.explicitContentCount > 0 {
                explicitContentImpact += (3 - 1 / Double(day.explicitContentCount)) * weight
                weightedExplicitContentDays += weight
            }
            // A dense cluster reduces any credit earned that day and is counted once.
            takeoffAdjustment += (day.takeoffCredit * (1 - day.takeoffPressure) - 6 * day.takeoffPressure) * weight
        }

        let frequencyMultiplier = 1 + 0.1 * min(4, max(0, weightedExplicitContentDays - 1))
        return ScoreBreakdown(
            redirectionSupport: min(20, redirectionSupport),
            takeoffAdjustment: takeoffAdjustment,
            explicitContentImpact: explicitContentImpact * frequencyMultiplier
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
                // Ramp the adjustment near both limits so a few minutes cannot swing the score.
                let shortGapPressure = max(0, 1 - spacing / gap)
                let weeklyPressure = min(1, max(0, (week - weeklySpan) / day))
                let regularity = max(0, min(1, (spacing - gap) / day, (week + day - spacing) / day))
                effect = .takeoff(credit: 1.5 * regularity, pressure: max(shortGapPressure, weeklyPressure))
                previousTakeoffs.append(entry.date)
                if previousTakeoffs.count > ScoreBreakdown.takeoffLimit { previousTakeoffs.removeFirst() }
            case .redirected:
                effect = .redirection
            case .explicitContent:
                effect = .explicitContent
            case .urge, .intimacy, .nocturnalEmission:
                return nil
            }
            return entry.date >= start ? (entry.date, effect) : nil
        }
    }

    private enum ScoringEffect {
        case redirection
        case explicitContent
        case takeoff(credit: Double, pressure: Double)

        var disruptsRhythm: Bool {
            switch self {
            case .redirection: false
            case .explicitContent: true
            case .takeoff(_, let pressure): pressure >= 0.5
            }
        }
    }

    private struct ScoredDay {
        var redirections = 0
        var explicitContentCount = 0
        var takeoffCredit = 0.0
        var takeoffPressure = 0.0
    }
}
