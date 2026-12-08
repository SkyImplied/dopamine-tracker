import Foundation
import Observation

enum CompanionCharacter: String, Codable {
    case maid, momo

    var defaultName: String { self == .maid ? "小莓" : "薯条大人" }
}

struct CompanionReaction: Equatable {
    enum Kind { case wave, eat, cheer }

    let kind: Kind
    let startedAt = Date.now
}

@MainActor
@Observable
final class CompanionStore {
    private static let progressKey = "companion.progress.v1"
    let modelSettings: AISettings
    let voiceSettings: CompanionVoiceSettings
    let voice = CompanionVoicePlayback()
    private let defaults: UserDefaults
    private var progress: Progress
    @ObservationIgnored private var awardedTransfers: Set<UUID> = []
    @ObservationIgnored private var greetedWindow: Date?
    @ObservationIgnored private var voiceVisible = false
    private(set) var bubble: CompanionBubble?

    private(set) var feedback = "今天也来坐一会儿吧。"
    private(set) var feedbackCount = 0
    private(set) var reaction: CompanionReaction?
    private var histories: [CompanionCharacter: [AIMessage]] = [:]
    private var outgoingMessages: [CompanionCharacter: AIMessage] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        modelSettings = AISettings(scope: .companion, defaults: defaults)
        voiceSettings = CompanionVoiceSettings(defaults: defaults)
        if let data = defaults.data(forKey: Self.progressKey),
           let saved = try? JSONDecoder().decode(Progress.self, from: data) {
            progress = saved
        } else {
            progress = Progress()
        }
        save()
    }

    var wallet: CompanionWallet { progress.wallet }
    var activeCharacter: CompanionCharacter { progress.character }
    var name: String { name(for: activeCharacter) }
    var interactionPoints: Int { progress.points }
    var pendingMessage: AIMessage? { outgoingMessages[activeCharacter] }

    func name(for character: CompanionCharacter) -> String {
        character == .maid ? progress.name : progress.momoCustomName ?? character.defaultName
    }

    func isUnlocked(_ character: CompanionCharacter) -> Bool {
        character == .maid || progress.momoUnlocked
    }

    @discardableResult
    func unlockMomo(with password: String) -> Bool {
        let input = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard input.caseInsensitiveCompare("FRENCHFRIES") == .orderedSame else { return false }
        if !progress.momoUnlocked {
            progress.momoUnlocked = true
            select(.momo)
        }
        return true
    }

    func select(_ character: CompanionCharacter) {
        guard isUnlocked(character), activeCharacter != character else { return }
        clearBubble()
        reaction = nil
        progress.character = character
        save()
    }

    func disciplinePoints(_ score: Int) -> Int {
        Int((Double(min(100, max(0, score))) * 0.4).rounded())
    }

    func affection(at score: Int) -> Int {
        disciplinePoints(score) + interactionPoints
    }

    func rename(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let updated = trimmed.isEmpty ? nil : String(trimmed.prefix(16))
        switch activeCharacter {
        case .maid: progress.name = updated ?? CompanionCharacter.maid.defaultName
        case .momo: progress.momoCustomName = updated
        }
        save()
    }

    func foodAffection(_ food: CompanionFood) -> Int {
        activeCharacter == .maid ? food.affection : food.baseAffection
    }

    @discardableResult
    func buyFood(_ food: CompanionFood, rhythm: CompanionRhythm) -> Bool {
        guard progress.wallet.purchase(food, rhythm: rhythm) else { return false }
        save()
        return true
    }

    @discardableResult
    func feed(_ food: CompanionFood, rhythm: CompanionRhythm) -> Bool {
        guard progress.wallet.consume(food, rhythm: rhythm) else {
            if food == .macaron, wallet.inventory[food] != nil {
                show(["这份马卡龙留到调整期再一起吃吧。"])
            }
            return false
        }
        let reply = activeCharacter == .momo ? "谢啦，我先把手机放一边！" : food.reply
        progress.points = min(60, progress.points + foodAffection(food))
        note(reply, reaction: .eat)
        show([reply])
        save()
        return true
    }

    func waveAtTap() { reaction = CompanionReaction(kind: .wave) }

    func askToChat() {
        waveAtTap()
        show(["想和我聊聊天吗？"], action: .chatInvitation, duration: .infinity)
    }

    func poke(at date: Date = .now) {
        let replies = activeCharacter == .momo
            ? ["在这儿呢！刚把手机里的东西翻出来。", "轻点轻点，帽子快歪了！", "嘿，我陪你歇一会儿。"]
            : ["被你发现啦，我在这儿等你来打招呼。", "轻一点嘛，我的蝴蝶结都快歪啦。", "嘿，今天也可以过来陪我坐一会儿。"]
        let line = replies[feedbackCount % replies.count]
        let points = progress.wallet.rewardTouch(at: date, points: .random(in: 2...5))
        note(line, reaction: .wave)
        show([line], reward: points)
        if points > 0 { save() }
    }

    func greet() {
        let replies = ["嗨，今天过得怎么样？", "你来啦，我给你留了个位子。", "击掌！给今天打个招呼。"]
        react(replies[feedbackCount % replies.count], to: .greet)
        show([feedback])
    }

    func rewardCheckIns(_ entries: [CheckIn], at date: Date = .now) {
        guard entries.contains(where: { $0.kind == .redirected }) else { return }
        let earned = progress.wallet.rewardTransfers(entries, now: date)
        if !earned.isEmpty {
            awardedTransfers = earned
            save()
        }
    }

    func announceCheckIn(_ entry: CheckIn, withCompanion: Bool, disruption: Bool) {
        if withCompanion { react("记好啦，今天也有认真照顾自己呢。", to: .checkIn) }
        let lines: [String]
        var reward = 0
        var action: CompanionBubble.Action?
        var expression = CompanionReaction.Kind.cheer
        switch entry.kind {
        case .redirected:
            reward = awardedTransfers.remove(entry.id) == nil ? 0 : 30
            lines = reward > 0
                ? ["你做到了，刚才的专注点数已经存好了。", "又多了一次主动选择，值得给自己鼓掌。"]
                : ["刚才稳稳地转移了注意力，做得很好。"]
        case .urge:
            lines = ["先缓一缓，陪我慢慢呼吸一分钟吧。"]
            action = wallet.canCoolDown(entry, now: .now) ? .cooldown : nil
            expression = .wave
        case .nocturnalEmission:
            lines = ["这是正常的生理现象，今晚好好休息吧。"]
            expression = .wave
        case .intimacy:
            lines = ["已记下啦，记得留一点时间好好休息。"]
            expression = .wave
        case .explicitContent:
            lines = ["刚刚有些波动，先放下屏幕休息一下吧。"]
            expression = .wave
        case .masturbation:
            lines = disruption
                ? ["今天节奏有些紧，下一步先给自己留点空间。"]
                : ["收到，这一条也已经稳稳记进今天了。"]
            expression = disruption ? .wave : .cheer
        }
        let dialogue = lines.shuffled()
        note(dialogue[0], reaction: expression)
        show(dialogue, reward: reward, action: action)
    }

    func offerGreeting(at date: Date) {
        guard let greeting = CompanionGreeting.current(at: date), wallet.canClaimGreeting(greeting, at: date) else { return }
        let calendar = CompanionWallet.calendar
        let hour = greeting == .morning ? 6 : 22
        guard let window = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date),
              greetedWindow != window else { return }
        if voice.isBusy { return }
        if let bubble, date.timeIntervalSince(bubble.startedAt) < bubble.duration { return }
        greetedWindow = window
        waveAtTap()
        show([greeting.line], action: .greeting(greeting))
    }

    @discardableResult
    func claimGreeting(_ greeting: CompanionGreeting, at date: Date = .now) -> Bool {
        guard progress.wallet.claimGreeting(greeting, at: date) else { return false }
        note("问候礼物收好啦，等你下次再来。", reaction: .cheer)
        show([feedback], reward: CompanionWallet.greetingReward)
        save()
        return true
    }

    @discardableResult
    func claimSettlement(streak: Int, at date: Date = .now) -> Int {
        let earned = progress.wallet.settle(streak: streak, now: date)
        guard earned > 0 else { return 0 }
        note(earned > 50 ? "连着坚持一周啦，这份特别奖励是你的！" : "昨天的努力，今天来领一份小奖励吧。", reaction: .cheer)
        show([feedback], reward: earned)
        save()
        return earned
    }

    func coolDownEntry(in entries: [CheckIn], at date: Date = .now) -> CheckIn? {
        entries.first { wallet.canCoolDown($0, now: date) }
    }

    @discardableResult
    func completeCooldown(_ entry: CheckIn, at date: Date = .now) -> Bool {
        guard progress.wallet.completeCooldown(entry, now: date) else { return false }
        note("这一分钟你做到了，呼吸慢慢平稳下来。", reaction: .cheer)
        show([feedback], reward: CompanionWallet.cooldownReward)
        save()
        return true
    }

    @discardableResult
    func redeem(_ code: String) throws -> Int {
        let award = try progress.wallet.redeem(code)
        note(award.line ?? "这份专注点数礼物，已经帮你收好啦。", reaction: .cheer)
        show([feedback], reward: award.points)
        save()
        return award.points
    }

    func dismissOrAdvanceBubble() {
        guard let bubble, bubble.lines.count > 1 else { clearBubble(); return }
        show(Array(bubble.lines.dropFirst()))
    }

    func clearBubble() {
        if case .chatReply = bubble?.action { voice.stop() }
        bubble = nil
    }

    func refreshBubbleOnReturn() {
        guard let bubble, Date.now.timeIntervalSince(bubble.startedAt) < bubble.duration else { return }
        show(bubble.lines, reward: bubble.reward, action: bubble.action, duration: bubble.duration, limit: 45)
    }

    func setVoiceVisible(_ visible: Bool) {
        voiceVisible = visible
        if !visible { voice.stop() }
    }

    func playReply(_ bubble: CompanionBubble) {
        guard voiceVisible, voiceSettings.enabled, self.bubble?.id == bubble.id,
              case .chatReply(let id) = bubble.action else { return }
        if voice.clipID == id, voice.isBusy {
            voice.stop()
        } else {
            voice.play(bubble.text, id: id, using: voiceSettings)
        }
    }

    private func show(
        _ lines: [String], reward: Int = 0, action: CompanionBubble.Action? = nil,
        duration: TimeInterval = 4, limit: Int = 25
    ) {
        if case .chatReply = bubble?.action, bubble?.action != action { voice.stop() }
        let briefLines = lines.map { $0.count <= limit ? $0 : String($0.prefix(limit - 1)) + "…" }
        bubble = CompanionBubble(lines: briefLines, reward: reward, action: action, duration: duration)
    }

    func send(_ text: String) async throws {
        let character = activeCharacter
        guard outgoingMessages[character] == nil else { return }
        let clean = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(400))
        guard !clean.isEmpty else { return }
        let configuration = try modelSettings.snapshot()
        voice.stop()
        let outgoing = AIMessage(role: .user, content: clean)
        outgoingMessages[character] = outgoing
        defer { outgoingMessages[character] = nil }

        let history = histories[character, default: []]
        let reply = try await AIClient.sendCompanion(
            configuration: configuration, provider: modelSettings.provider, character: character, messages: history + [outgoing]
        )
        try Task.checkCancellation()
        let incoming = AIMessage(role: .assistant, content: reply)
        histories[character] = Array((history + [outgoing, incoming]).suffix(24))
        guard activeCharacter == character else { return }
        react(reply, to: .chat)
        show([reply], action: .chatReply(incoming.id), duration: voiceSettings.enabled ? 12 : 7, limit: 45)
        if voiceVisible, voiceSettings.enabled {
            voice.play(reply, id: incoming.id, using: voiceSettings)
        }
    }

    private func react(_ reply: String, to action: Interaction) {
        note(reply, reaction: action.reaction)
        let today = Calendar.current.startOfDay(for: .now)
        if today > (progress.day ?? .distantPast) {
            progress.day = today
            progress.dailyCounts = [:]
        }

        let count = progress.dailyCounts[action.rawValue, default: 0]
        guard count < action.dailyLimit, progress.points < 60 else { return }
        progress.dailyCounts[action.rawValue] = count + 1
        progress.points = min(60, progress.points + action.points)
        save()
    }

    private func note(_ reply: String, reaction kind: CompanionReaction.Kind) {
        feedback = reply
        feedbackCount += 1
        reaction = CompanionReaction(kind: kind)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(progress) {
            defaults.set(data, forKey: Self.progressKey)
        }
    }

    private enum Interaction: String, Codable {
        case greet, checkIn, chat

        var reaction: CompanionReaction.Kind {
            switch self {
            case .greet: .wave
            case .checkIn, .chat: .cheer
            }
        }

        var points: Int {
            switch self {
            case .greet: 1
            case .checkIn: 4
            case .chat: 2
            }
        }

        var dailyLimit: Int {
            switch self {
            case .greet, .checkIn: 1
            case .chat: 3
            }
        }
    }

    private struct Progress: Codable {
        var name = CompanionCharacter.maid.defaultName
        var momoCustomName: String?
        var momoUnlocked = false
        var character = CompanionCharacter.maid
        var points = 0
        var day: Date?
        var dailyCounts: [String: Int] = [:]
        var wallet = CompanionWallet()

        private enum PreviousNameKey: String, CodingKey { case momoName }

        init() {}

        init(from decoder: any Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            name = try values.decode(String.self, forKey: .name)
            momoCustomName = try values.decodeIfPresent(String.self, forKey: .momoCustomName)
            if momoCustomName == nil {
                let previous = try decoder.container(keyedBy: PreviousNameKey.self)
                    .decodeIfPresent(String.self, forKey: .momoName)
                if let previous, !previous.isEmpty, previous != "Momo" { momoCustomName = previous }
            }
            momoUnlocked = try values.decodeIfPresent(Bool.self, forKey: .momoUnlocked) ?? false
            let previousCharacter = try? values.decode(CompanionCharacter.self, forKey: .character)
            character = momoUnlocked ? previousCharacter ?? .maid : .maid
            points = min(60, max(0, try values.decode(Int.self, forKey: .points)))
            day = try values.decodeIfPresent(Date.self, forKey: .day)
            dailyCounts = (try? values.decode([String: Int].self, forKey: .dailyCounts)) ?? [:]
            wallet = try values.decodeIfPresent(CompanionWallet.self, forKey: .wallet) ?? CompanionWallet()
        }
    }
}
