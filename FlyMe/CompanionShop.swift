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
            ZStack {
                AuroraBackground(accent: .flyMePink)

                TimelineView(.everyMinute) { time in
                    let rhythm = checkIns.companionRhythm(since: companion.wallet.firstDay, at: time.date)
                    ScrollView {
                        VStack(spacing: 14) {
                            summaryModule
                            rewardsModule(rhythm: rhythm, date: time.date)
                            shopGridModule(rhythm: rhythm)
                            petControlsModule
                        }
                        .padding(16)
                        .padding(.bottom, 30)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .navigationTitle("陪伴商店")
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
        }
        .sheet(item: $coolingDown) { entry in
            CompanionCooldownView(entry: entry)
                .presentationDetents([.medium])
        }
    }

    private var summaryModule: some View {
        let affection = companion.affection(at: checkIns.score)
        let stage = affection < 35 ? "初识" : affection < 65 ? "熟悉" : affection < 90 ? "亲近" : "默契"
        return GlassCard(tint: .flyMePink, padding: 16, cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    CompanionAnimatedPortrait()
                        .frame(width: 56, height: 74)
                        .background(Color.flyMePink.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(companion.name)
                                .font(.headline)
                            StatusPill(text: stage, tint: .flyMePink)
                            Spacer()
                            StatusPill(text: companion.wallet.balance.formatted(), symbol: "sparkles", tint: .orange)
                        }

                        HStack(spacing: 8) {
                            ProgressView(value: Double(affection), total: 100)
                                .tint(.flyMePink)
                            Text("\(affection)%")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(Color.flyMePink)
                        }
                    }
                }

                if let result {
                    StatusPill(text: result, symbol: "checkmark.circle", tint: .flyMeMint)
                }
            }
        }
    }

    private func rewardsModule(rhythm: CompanionRhythm, date: Date) -> some View {
        let offer = companion.wallet.settlementOffer(streak: rhythm.completedDays, now: date)
        let greeting = CompanionGreeting.current(at: date).flatMap {
            companion.wallet.canClaimGreeting($0, at: date) ? $0 : nil
        }
        let cooldownEntry = companion.coolDownEntry(in: checkIns.entries, at: date)

        return GlassCard(tint: .orange, padding: 16, cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 12) {
                ModuleHeader("奖励", symbol: "gift.fill", tint: .orange) {
                    HStack(spacing: 6) {
                        if companion.wallet.isAdjusting(rhythm) {
                            StatusPill(text: "调整期", tint: .secondary)
                        }
                        StatusPill(text: "连续 \(rhythm.activeStreak)天", symbol: "flame.fill", tint: .orange)
                    }
                }

                if offer > 0 || greeting != nil || cooldownEntry != nil {
                    VStack(spacing: 8) {
                        if offer > 0 {
                            rewardActionRow("昨日结算", reward: "+\(offer)", symbol: "gift.fill", tint: .orange) {
                                let now = Date.now
                                let current = checkIns.companionRhythm(since: companion.wallet.firstDay, at: now)
                                let earned = companion.claimSettlement(streak: current.completedDays, at: now)
                                if earned > 0 { result = "昨日结算 +\(earned)" }
                            }
                        }

                        if let greeting {
                            rewardActionRow(
                                greeting == .morning ? "早安问候" : "晚安问候",
                                reward: "+10",
                                symbol: greeting == .morning ? "sunrise.fill" : "moon.fill",
                                tint: .yellow
                            ) {
                                if companion.claimGreeting(greeting) { result = "问候 +10" }
                            }
                        }

                        if let cooldownEntry {
                            rewardActionRow("1分钟呼吸", reward: "+20", symbol: "wind", tint: .mint) {
                                coolingDown = cooldownEntry
                            }
                        }
                    }
                }

                HStack(spacing: 6) {
                    rewardHintChip("转移 +30")
                    rewardHintChip("稳定 +50")
                    rewardHintChip("7天 +150")
                }
            }
        }
    }

    private func rewardActionRow(_ title: String, reward: String, symbol: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ModuleIconBadge(symbol: symbol, tint: tint, size: 30, cornerRadius: 9)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                StatusPill(text: reward, tint: tint)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(tint.opacity(0.28), lineWidth: 0.7)
            }
        }
        .buttonStyle(FlyMeCardButtonStyle())
    }

    private func rewardHintChip(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func shopGridModule(rhythm: CompanionRhythm) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ModuleHeader("投喂", symbol: "bag.fill", tint: .flyMePink)
                .padding(.horizontal, 4)

            LazyVGrid(columns: [.init(.flexible(), spacing: 12), .init(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(CompanionFood.allCases) { food in
                    foodTile(food, rhythm: rhythm)
                }
            }
        }
    }

    private func foodTile(_ food: CompanionFood, rhythm: CompanionRhythm) -> some View {
        let restriction = companion.wallet.foodRestriction(food, rhythm: rhythm)
        let quantity = companion.wallet.inventory[food, default: 0]
        let gain = min(60 - companion.interactionPoints, companion.foodAffection(food))
        let hint = restriction ?? food.condition

        return GlassCard(tint: quantity > 0 ? .flyMePink : nil, padding: 12, cornerRadius: 22) {
            VStack(spacing: 8) {
                HStack(alignment: .center) {
                    if gain > 0 {
                        Text("+\(gain)♥")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(Color.flyMePink)
                    } else {
                        Text("已满")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    if quantity > 0 {
                        Text("×\(quantity)")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.flyMePink, in: .capsule)
                    }
                }
                .frame(height: 18)

                CompanionFoodArt(food: food)
                    .frame(width: 56, height: 56)

                VStack(spacing: 2) {
                    Text(food.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text(hint ?? " ")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .opacity(hint == nil ? 0 : 1)
                        .frame(height: 14)
                }

                Spacer(minLength: 0)

                Button {
                    let current = checkIns.companionRhythm(since: companion.wallet.firstDay)
                    if companion.buyFood(food, rhythm: current) {
                        result = "已购 \(food.rawValue)"
                    }
                } label: {
                    Text("\(food.price) 点")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .frame(maxWidth: .infinity, minHeight: 28)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .tint(.flyMePink)
                .disabled(restriction != nil)
                .accessibilityLabel("花 \(food.price) 点购买 \(food.rawValue)")
            }
            .frame(maxWidth: .infinity)
            .frame(height: 174)
        }
    }

    private var petControlsModule: some View {
        GlassCard(padding: 16, cornerRadius: 24) {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    ModuleHeader("桌宠", symbol: "sparkles.rectangle.stack", tint: .flyMePink) {
                        Text("\(Int(petSize / CompanionPetSize.standard * 100))%")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $petSize, in: CompanionPetSize.range, step: 4) {
                        Text("桌宠大小")
                    } minimumValueLabel: {
                        Image(systemName: "textformat.size.smaller")
                            .font(.caption)
                    } maximumValueLabel: {
                        Image(systemName: "textformat.size.larger")
                            .font(.caption)
                    }
                    .tint(.flyMePink)
                }

                Divider().overlay(Color.flyMeHairline)

                NavigationLink {
                    CompanionCharactersView()
                } label: {
                    HStack {
                        ModuleIconBadge(symbol: "person.2.crop.square.stack.fill", tint: .flyMePink, size: 32, cornerRadius: 10)
                        Text("角色图鉴")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(FlyMeCardButtonStyle())
            }
        }
    }

    private func redeem() {
        do {
            let amount = try companion.redeem(code)
            result = "兑换 +\(amount)"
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var seconds = CompanionWallet.cooldownSeconds
    @State private var message: String?
    let entry: CheckIn

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground(accent: .mint)

                VStack(spacing: 18) {
                    let inhale = (CompanionWallet.cooldownSeconds - seconds) % 10 < 4
                    ZStack {
                        Circle()
                            .stroke(.mint.opacity(0.24), lineWidth: 1.5)
                            .frame(width: 146, height: 146)
                            .scaleEffect(!reduceMotion && inhale ? 1.18 : 0.88)
                            .animation(reduceMotion ? nil : .easeInOut(duration: inhale ? 4 : 6), value: inhale)
                        Circle()
                            .fill(.mint.opacity(0.18))
                            .frame(width: 108, height: 108)
                            .scaleEffect(!reduceMotion && inhale ? 1.32 : 0.88)
                            .animation(reduceMotion ? nil : .easeInOut(duration: inhale ? 4 : 6), value: inhale)
                            .accessibilityHidden(true)
                        Text(seconds > 0 ? "\(seconds)" : "完成")
                            .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                            .contentTransition(.numericText())
                            .accessibilityLabel(seconds > 0 ? "剩余 \(seconds) 秒" : "完成")
                    }
                    .frame(height: 164)

                    Text(message ?? (seconds > 0 ? (inhale ? "吸气" : "呼气") : "已平静"))
                        .font(.title3.weight(.semibold))
                    if seconds > 0 {
                        StatusPill(text: phase == .active ? "+20 点" : "已暂停", symbol: "wind", tint: .mint)
                    }
                    if seconds == 0 {
                        Button("完成") { dismiss() }
                            .buttonStyle(.glassProminent)
                            .tint(.mint)
                    }
                }
                .padding(18)
            }
            .navigationTitle("呼吸")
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
                    message = "奖励已领取或过期"
                    return
                }
                dismiss()
            } catch { }
        }
    }
}
