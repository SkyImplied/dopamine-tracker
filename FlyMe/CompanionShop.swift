import SwiftUI

struct CompanionShopView: View {
    @Environment(CompanionStore.self) private var companion
    @Environment(CheckInStore.self) private var checkIns
    @Environment(\.dismiss) private var dismiss
    @State private var showRedeem = false
    @State private var code = ""
    @State private var result: String?
    @State private var coolingDown: CheckIn?
    @AppStorage(CompanionPetSize.key) private var petSize = CompanionPetSize.standard

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { time in
                let rhythm = checkIns.companionRhythm(since: companion.wallet.firstDay, at: time.date)
                List {
                    summary
                    rewards(rhythm: rhythm, date: time.date)
                    Section {
                        ForEach(CompanionFood.allCases) { food in
                            foodRow(food, rhythm: rhythm)
                        }
                    } header: {
                        Text("投喂商店")
                    } footer: {
                        Text("食物存入「今天」的物品袋。")
                    }
                    Section("桌宠") {
                        Slider(value: $petSize, in: CompanionPetSize.range, step: 4) {
                            Text("桌宠大小")
                        } minimumValueLabel: {
                            Image(systemName: "textformat.size.smaller")
                        } maximumValueLabel: {
                            Image(systemName: "textformat.size.larger")
                        }
                        .accessibilityValue("\(Int(petSize / CompanionPetSize.standard * 100))%")
                        NavigationLink("角色图鉴", destination: CompanionCharactersView())
                    }
                }
                .listStyle(.insetGrouped)
            }
            .navigationTitle("好感度与投喂")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("兑换码", systemImage: "ticket") {
                        code = ""
                        showRedeem = true
                    }
                }
            }
        }
        .alert("兑换码", isPresented: $showRedeem) {
            TextField("输入兑换码", text: $code)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button("兑换") { redeem() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("每个兑换码可在此设备兑换一次。")
        }
        .sheet(item: $coolingDown) { entry in
            CompanionCooldownView(entry: entry)
                .presentationDetents([.medium])
        }
    }

    private var summary: some View {
        Section {
            let affection = companion.affection(at: checkIns.score)
            HStack(spacing: 14) {
                CompanionAnimatedPortrait().frame(width: 54, height: 72)
                VStack(alignment: .leading, spacing: 7) {
                    Text(companion.name).font(.headline)
                    Text("\(affection < 35 ? "初识" : affection < 65 ? "熟悉" : affection < 90 ? "亲近" : "默契") · 好感度 \(affection)/100")
                        .font(.subheadline)
                    ProgressView(value: Double(affection), total: 100)
                        .tint(.pink)
                }
            }
            LabeledContent {
                Text(companion.wallet.balance.formatted())
                    .monospacedDigit()
                    .foregroundStyle(.orange)
                    .contentTransition(.numericText())
            } label: {
                Label("专注点数", systemImage: "sparkles")
            }
            if let result {
                Text(result).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func rewards(rhythm: CompanionRhythm, date: Date) -> some View {
        let offer = companion.wallet.settlementOffer(streak: rhythm.completedDays, now: date)
        return Section {
            if offer > 0 {
                Button {
                    let now = Date.now
                    let current = checkIns.companionRhythm(since: companion.wallet.firstDay, at: now)
                    let earned = companion.claimSettlement(streak: current.completedDays, at: now)
                    if earned > 0 { result = "昨日自律结算 +\(earned) 点" }
                } label: {
                    Label("领取昨日奖励 +\(offer)", systemImage: "gift")
                }
            } else {
                LabeledContent("连续自律", value: "\(rhythm.activeStreak) 天")
            }
            if let greeting = CompanionGreeting.current(at: date),
               companion.wallet.canClaimGreeting(greeting, at: date) {
                Button {
                    if companion.claimGreeting(greeting) { result = "问候奖励 +10 点" }
                } label: {
                    Label(greeting == .morning ? "领取早安奖励 +10" : "领取晚安奖励 +10",
                          systemImage: greeting == .morning ? "sunrise" : "moon")
                }
            }
            if let entry = companion.coolDownEntry(in: checkIns.entries, at: date) {
                Button("开始一分钟呼吸 · 完成 +20 点", systemImage: "wind") { coolingDown = entry }
            }
            if companion.wallet.isAdjusting(rhythm) {
                Label("节奏调整期", systemImage: "heart.text.clipboard")
                    .foregroundStyle(.secondary)
            }
            DisclosureGroup("奖励规则") {
                VStack(alignment: .leading, spacing: 5) {
                    Text("成功转移 +30 点，每日最多 3 次")
                    Text("昨日节奏稳定 +50 点，每连续 7 天额外 +150 点")
                    Text("按北京时间结算")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        } header: {
            Text("专注奖励")
        }
    }

    private func foodRow(_ food: CompanionFood, rhythm: CompanionRhythm) -> some View {
        let restriction = companion.wallet.foodRestriction(food, rhythm: rhythm)
        let quantity = companion.wallet.inventory[food, default: 0]
        let gain = min(60 - companion.interactionPoints, companion.foodAffection(food))
        let affectionLabel = gain == 0 ? "互动好感已满" : "好感 +\(gain)"
        return HStack(alignment: .center, spacing: 12) {
            CompanionFoodArt(food: food).frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text(food.rawValue).font(.subheadline.weight(.semibold))
                Text(affectionLabel + ((restriction ?? food.condition).map { " · \($0)" } ?? ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if quantity > 0 {
                    Text("袋中 ×\(quantity)").font(.caption).foregroundStyle(.pink)
                }
            }
            Spacer(minLength: 0)
            Button("\(food.price) 点") {
                let current = checkIns.companionRhythm(since: companion.wallet.firstDay)
                if companion.buyFood(food, rhythm: current) {
                    result = "\(food.rawValue)已放入物品袋。"
                }
            }
            .buttonStyle(.glass)
            .tint(.pink)
            .disabled(restriction != nil)
            .accessibilityLabel("花 \(food.price) 点购买 \(food.rawValue)")
        }
        .padding(.vertical, 5)
    }

    private func redeem() {
        do {
            let amount = try companion.redeem(code)
            result = "兑换成功 +\(amount) 点。\(companion.feedback)"
        } catch {
            result = error.localizedDescription
        }
    }
}

struct CompanionCooldownView: View {
    @Environment(CompanionStore.self) private var companion
    @Environment(CheckInStore.self) private var checkIns
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var seconds = CompanionWallet.cooldownSeconds
    @State private var message: String?
    let entry: CheckIn

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                let inhale = (CompanionWallet.cooldownSeconds - seconds) % 10 < 4
                ZStack {
                    Circle().fill(.mint.opacity(0.16))
                        .frame(width: 100, height: 100)
                        .scaleEffect(inhale ? 1.35 : 0.9)
                        .animation(.easeInOut(duration: inhale ? 4 : 6), value: inhale)
                        .accessibilityHidden(true)
                    Text(seconds > 0 ? "\(seconds)" : "完成")
                        .font(.title.weight(.semibold).monospacedDigit())
                        .contentTransition(.numericText())
                        .accessibilityLabel(seconds > 0 ? "剩余 \(seconds) 秒" : "完成")
                }
                .frame(height: 142)

                Text(message ?? (seconds > 0 ? (inhale ? "慢慢吸气" : "慢慢呼气") : "慢慢回到现在"))
                    .font(.headline)
                if seconds > 0 {
                    Text(phase == .active ? "完成 +20 点" : "计时已暂停")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if seconds == 0 {
                    Button("完成") { dismiss() }.buttonStyle(.glassProminent)
                }
            }
            .padding(18)
            .navigationTitle("一分钟冷静时间")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .task(id: phase) {
            guard phase == .active, seconds > 0 else { return }
            do {
                while seconds > 0 {
                    try await Task.sleep(for: .seconds(1))
                    try Task.checkCancellation()
                    guard phase == .active else { return }
                    seconds -= 1
                }
                guard checkIns.entries.contains(where: { $0.id == entry.id }),
                      companion.completeCooldown(entry) else {
                    message = "这条记录已领取奖励或已过可领取时间。"
                    return
                }
                dismiss()
            } catch { }
        }
    }
}
