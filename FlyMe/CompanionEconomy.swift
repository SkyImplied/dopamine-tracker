import Foundation

enum CompanionFood: String, CaseIterable, Identifiable, Codable {
    case tea = "方糖红茶"
    case coffee = "手冲黑咖啡"
    case cake = "草莓奶油蛋糕"
    case chocolate = "黑森林熔岩巧克力"
    case bento = "特制爱心便当"
    case macaron = "原谅马卡龙"

    var id: Self { self }

    var artwork: String {
        switch self {
        case .tea: "FoodTea"
        case .coffee: "FoodCoffee"
        case .cake: "FoodCake"
        case .chocolate: "FoodChocolate"
        case .bento: "FoodBento"
        case .macaron: "FoodMacaron"
        }
    }

    var price: Int {
        switch self {
        case .tea: 20
        case .coffee: 40
        case .cake: 60
        case .chocolate: 80
        case .bento: 150
        case .macaron: 200
        }
    }

    var baseAffection: Int {
        switch self {
        case .tea: 2
        case .coffee: 5
        case .cake: 8
        case .chocolate: 12
        case .bento: 25
        case .macaron: 15
        }
    }

    var affection: Int {
        self == .cake ? Int((Double(baseAffection) * 1.2).rounded(.up)) : baseAffection
    }

    var condition: String? {
        switch self {
        case .tea: nil
        case .coffee: "眼镜秘书偏好 · 解锁后 +6"
        case .cake: "小莓偏好 · 额外 20%（向上取整）"
        case .chocolate: "深发女仆偏好 · 解锁后 +15"
        case .bento: "连续自律满 3 天后可购买"
        case .macaron: "调整期可购买，投喂后恢复日常互动"
        }
    }

    var reply: String {
        switch self {
        case .tea: "这个温度刚刚好，给你也倒一杯。"
        case .coffee: "好香的咖啡，和你一起慢慢喝吧。"
        case .cake: "是我最喜欢的草莓蛋糕，留一半给你！"
        case .chocolate: "这一口好浓郁，忍不住想再尝一点。"
        case .bento: "便当我吃完啦，今天也一起加油吧！"
        case .macaron: "谢谢你，今天的节奏我们重新找回来。"
        }
    }
}

enum CompanionGreeting: String, Codable, Equatable {
    case morning, evening

    static func current(at date: Date) -> Self? {
        switch CompanionWallet.calendar.component(.hour, from: date) {
        case 6..<9: .morning
        case 22..<24: .evening
        default: nil
        }
    }

    var line: String {
        switch self {
        case .morning: "早呀，给你留了一份今天的问候礼物。"
        case .evening: "夜深啦，收下这份晚安礼物再休息吧。"
        }
    }
}

struct CompanionRhythm {
    let completedDays: Int
    let todayDisruption: Date?
    var activeStreak: Int { todayDisruption == nil ? completedDays : 0 }
}

struct CompanionWallet: Codable {
    static let calendar = FriendTakeoffValue.calendar
    static let touchLimit = 5
    static let transferLimit = 3
    static let greetingReward = 10
    static let cooldownSeconds = 60
    static let cooldownReward = 20

    let firstDay: Date
    private(set) var balance = 0
    private var daily = Daily()
    private var lastSettlement: Date?
    private var lastStreakBonus: Date?
    private var clearedDisruption: Date?
    private(set) var redeemedCodes: Set<String> = []
    private var completedCooldowns: Set<UUID> = []
    private var stockedFood: [CompanionFood: Int]?

    var inventory: [CompanionFood: Int] { stockedFood ?? [:] }

    init(now: Date = .now) {
        firstDay = Self.calendar.startOfDay(for: now)
    }

    mutating func rewardTransfers(_ entries: [CheckIn], now: Date) -> Set<UUID> {
        let date = Self.calendar.startOfDay(for: now)
        guard openDay(date) else { return [] }
        var awarded: Set<UUID> = []
        for entry in entries where entry.kind == .redirected && entry.date <= now
            && Self.calendar.isDate(entry.date, inSameDayAs: now) {
            guard daily.transferIDs.count < Self.transferLimit else { break }
            if daily.transferIDs.insert(entry.id).inserted {
                awarded.insert(entry.id)
                balance += 30
            }
        }
        return awarded
    }

    mutating func rewardTouch(at date: Date, points: Int) -> Int {
        guard openDay(Self.calendar.startOfDay(for: date)), daily.touches < Self.touchLimit else { return 0 }
        daily.touches += 1
        let earned = min(5, max(2, points))
        balance += earned
        return earned
    }

    func canClaimGreeting(_ greeting: CompanionGreeting, at date: Date) -> Bool {
        guard CompanionGreeting.current(at: date) == greeting else { return false }
        let today = Self.calendar.startOfDay(for: date)
        guard today >= (daily.day ?? firstDay) else { return false }
        return daily.day != today || !daily.greetings.contains(greeting)
    }

    mutating func claimGreeting(_ greeting: CompanionGreeting, at date: Date) -> Bool {
        guard canClaimGreeting(greeting, at: date), openDay(Self.calendar.startOfDay(for: date)) else { return false }
        daily.greetings.insert(greeting)
        balance += Self.greetingReward
        return true
    }

    func settlementOffer(streak: Int, now: Date) -> Int {
        let today = Self.calendar.startOfDay(for: now)
        guard streak > 0, today > firstDay, today > (lastSettlement ?? .distantPast) else { return 0 }
        return bonusMilestone(streak: streak, today: today) == nil ? 50 : 200
    }

    mutating func settle(streak: Int, now: Date) -> Int {
        let earned = settlementOffer(streak: streak, now: now)
        guard earned > 0 else { return 0 }
        let today = Self.calendar.startOfDay(for: now)
        if let milestone = bonusMilestone(streak: streak, today: today) { lastStreakBonus = milestone }
        lastSettlement = today
        balance += earned
        return earned
    }

    func canCoolDown(_ entry: CheckIn, now: Date) -> Bool {
        entry.kind == .urge && entry.date <= now && Self.calendar.isDate(entry.date, inSameDayAs: now)
            && !completedCooldowns.contains(entry.id)
    }

    mutating func completeCooldown(_ entry: CheckIn, now: Date) -> Bool {
        guard canCoolDown(entry, now: now) else { return false }
        completedCooldowns.insert(entry.id)
        balance += Self.cooldownReward
        return true
    }

    func isAdjusting(_ rhythm: CompanionRhythm) -> Bool {
        guard let disruption = rhythm.todayDisruption else { return false }
        return disruption > (clearedDisruption ?? .distantPast)
    }

    func foodRestriction(_ food: CompanionFood, rhythm: CompanionRhythm) -> String? {
        if food == .bento, rhythm.activeStreak < 3 { return "连续自律满 3 天后解锁" }
        if food == .macaron, !isAdjusting(rhythm) { return "调整期可用" }
        if balance < food.price { return "点数不足" }
        return nil
    }

    mutating func purchase(_ food: CompanionFood, rhythm: CompanionRhythm) -> Bool {
        guard foodRestriction(food, rhythm: rhythm) == nil else { return false }
        balance -= food.price
        var stock = inventory
        stock[food, default: 0] += 1
        stockedFood = stock
        return true
    }

    mutating func consume(_ food: CompanionFood, rhythm: CompanionRhythm) -> Bool {
        var stock = inventory
        guard let count = stock[food], count > 0,
              food != .macaron || isAdjusting(rhythm) else { return false }
        stock[food] = count == 1 ? nil : count - 1
        stockedFood = stock
        if food == .macaron { clearedDisruption = rhythm.todayDisruption }
        return true
    }

    mutating func redeem(_ input: String) throws -> (points: Int, line: String?) {
        let code = input.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let award = Self.codes[code] else { throw CodeError.unknown }
        guard redeemedCodes.insert(code).inserted else { throw CodeError.alreadyUsed }
        balance += award.points
        return award
    }

    private mutating func openDay(_ date: Date) -> Bool {
        guard date >= (daily.day ?? firstDay) else { return false }
        if daily.day != date { daily = Daily(day: date) }
        return true
    }

    private func bonusMilestone(streak: Int, today: Date) -> Date? {
        guard streak >= 7,
              let milestone = Self.calendar.date(byAdding: .day, value: -(streak % 7) - 1, to: today),
              milestone > (lastStreakBonus ?? .distantPast) else { return nil }
        return milestone
    }

    private struct Daily: Codable {
        var day: Date?
        var transferIDs: Set<UUID> = []
        var touches = 0
        var greetings: Set<CompanionGreeting> = []
    }

    enum CodeError: LocalizedError {
        case unknown, alreadyUsed
        var errorDescription: String? {
            switch self {
            case .unknown: "没找到这个兑换码，请检查后重试。"
            case .alreadyUsed: "这台设备已兑换过这个码。"
            }
        }
    }

    static let codes: [String: (points: Int, line: String?)] = [
        "GIRL2026": (100, nil), "SELF888": (100, nil), "KEEPGOING": (150, nil), "SWEETTEA": (150, nil),
        "FOCUS100": (100, nil), "MAIDLOVE": (200, nil), "NICEJOB66": (200, nil), "CALM999": (150, nil),
        "STARTER01": (300, nil), "GIFT2026": (250, nil), "FORGIVE500": (500, nil), "REBORN666": (500, nil),
        "VIPTEST888": (1000, nil), "DEVMAX9999": (9999, nil),
        "LOLIMAID": (300, "小莓的专属礼物找到了，快来拆开看看！"),
        "QUEEN666": (300, "深发女仆托我把这份礼物先交给你。"),
        "SECRETARY": (300, "秘书留下了一份礼物，说等见面再谢她。"),
        "CAKE2026": (120, nil), "COFFEE88": (120, nil), "HEART520": (520, nil)
    ]
}

struct CompanionBubble: Identifiable {
    enum Action: Equatable {
        case greeting(CompanionGreeting)
        case cooldown
        case chatInvitation
        case chatReply(UUID)
    }

    let id = UUID()
    let lines: [String]
    let reward: Int
    let action: Action?
    let duration: TimeInterval
    let startedAt: Date = .now

    var text: String { lines[0] }
}
