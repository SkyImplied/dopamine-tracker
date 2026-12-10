import SwiftUI

private let companionPink = Color.flyMePink

struct CompanionCard: View {
    @Environment(CompanionStore.self) private var companion
    @Environment(CheckInStore.self) private var checkIns
    let onShop: () -> Void
    let onChat: () -> Void
    let onCheckIn: () -> Void

    var body: some View {
        let affection = companion.affection(at: checkIns.score)
        let rhythm = checkIns.companionRhythm(since: companion.wallet.firstDay)
        let offer = companion.wallet.settlementOffer(streak: rhythm.completedDays, now: .now)

        GlassCard(tint: companionPink, padding: 15, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onShop) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            ModuleIconBadge(symbol: "heart.fill", tint: companionPink, size: 32, cornerRadius: 10)
                            Text(companion.name)
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            StatusPill(
                                text: companion.wallet.balance.formatted(),
                                symbol: "sparkles",
                                tint: .orange
                            )
                            Spacer(minLength: 4)
                            if offer > 0 {
                                StatusPill(text: "+\(offer)", symbol: "gift.fill", tint: .orange)
                            }
                            Text("\(affection)%")
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .fontDesign(.rounded)
                                .foregroundStyle(companionPink)
                                .contentTransition(.numericText())
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.flyMeSubtleFill)
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [companionPink.opacity(0.75), companionPink],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: max(8, geo.size.width * CGFloat(affection) / 100.0))
                            }
                        }
                        .frame(height: 6)
                        .accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(FlyMeCardButtonStyle())
                .accessibilityLabel("\(companion.name)，好感度 \(affection) 分，点数 \(companion.wallet.balance)，打开投喂商店" + (offer > 0 ? "，有奖励可领" : ""))

                HStack(alignment: .center, spacing: 8) {
                    quickAction("聊天", symbol: "bubble.left.fill", action: onChat)
                    quickAction("招呼", symbol: "hand.wave.fill", action: companion.greet)
                    quickAction("打卡", symbol: "checkmark.circle.fill", action: onCheckIn)
                }
            }
        }
    }

    private func quickAction(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.regular)
        .tint(companionPink)
    }
}

struct CompanionCharactersView: View {
    @Environment(CompanionStore.self) private var companion
    @Environment(CheckInStore.self) private var checkIns
    @State private var editedName = ""
    @State private var renaming = false
    @State private var unlockingMomo = false
    @State private var password = ""
    @State private var incorrectPassword = false

    var body: some View {
        ZStack {
            AuroraBackground(accent: companionPink)

            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 10) {
                        BentoTile(
                            value: "\(companion.disciplinePoints(checkIns.score))/40",
                            label: "自律折算",
                            symbol: "gauge.with.needle",
                            tint: .cyan,
                            compact: true
                        )
                        BentoTile(
                            value: "\(companion.interactionPoints)/60",
                            label: "互动累积",
                            symbol: "heart.fill",
                            tint: companionPink,
                            compact: true
                        )
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    characterCard(.maid, subtitle: "粉发女仆") {
                        Image("CompanionMaid")
                            .resizable()
                            .scaledToFit()
                    }

                    characterCard(.momo, subtitle: "SKY 专属") {
                        CompanionMomoSprite()
                            .saturation(companion.isUnlocked(.momo) ? 1 : 0)
                    }

                    HStack(spacing: 12) {
                        lockedCard("深发女仆", artwork: "LockedDarkMaid")
                        lockedCard("眼镜秘书", artwork: "LockedSecretary")
                    }
                }
                .padding(16)
                .padding(.bottom, 70)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("角色")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .alert("改名", isPresented: $renaming) {
            TextField("角色名字", text: $editedName)
                .textContentType(.nickname)
            Button("保存") { companion.rename(editedName) }
            Button("取消", role: .cancel) {}
        }
        .alert("解锁 \(CompanionCharacter.momo.defaultName)", isPresented: $unlockingMomo) {
            SecureField("专属密码", text: $password)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button("解锁") {
                incorrectPassword = !companion.unlockMomo(with: password)
                password = ""
            }
            .disabled(password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("取消", role: .cancel) { password = "" }
        }
    }

    private func characterCard<Artwork: View>(
        _ character: CompanionCharacter, subtitle: String, @ViewBuilder artwork: () -> Artwork
    ) -> some View {
        let unlocked = companion.isUnlocked(character)
        let selected = companion.activeCharacter == character
        return GlassCard(tint: selected ? companionPink : nil, padding: 14, cornerRadius: 24) {
            HStack(spacing: 14) {
                artwork()
                    .frame(width: 90, height: 124)
                    .background(companionPink.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(companion.name(for: character))
                            .font(.title3.weight(.bold))
                        if selected {
                            StatusPill(text: "使用中", tint: companionPink)
                        }
                    }

                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer(minLength: 4)

                    if selected {
                        Button {
                            editedName = companion.name
                            renaming = true
                        } label: {
                            Label("改名", systemImage: "pencil")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.glass)
                        .tint(companionPink)
                    } else if unlocked {
                        Button {
                            companion.select(character)
                        } label: {
                            Label("启用", systemImage: "checkmark.circle")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.glass)
                        .tint(companionPink)
                    } else {
                        Button {
                            password = ""
                            incorrectPassword = false
                            unlockingMomo = true
                        } label: {
                            Label("解锁", systemImage: "lock")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.glass)
                        .tint(companionPink)
                        if incorrectPassword {
                            Text("密码错误")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func lockedCard(_ title: String, artwork: String) -> some View {
        GlassCard(padding: 12, cornerRadius: 22) {
            VStack(spacing: 10) {
                Image(artwork)
                    .resizable()
                    .scaledToFit()
                    .saturation(0)
                    .opacity(0.65)
                    .frame(height: 96)
                    .frame(maxWidth: .infinity)
                    .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                HStack(spacing: 4) {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

struct CompanionVoiceSettingsCard: View {
    @Bindable var settings: CompanionVoiceSettings
    @Environment(\.scenePhase) private var scenePhase
    @State private var preview = CompanionVoicePlayback()
    @State private var previewID = UUID()
    @State private var key = ""
    @State private var keyStatus: String?

    var body: some View {
        GlassCard(tint: companionPink, padding: 16, cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 12) {
                ModuleHeader("语音", symbol: "waveform", tint: companionPink) {
                    Toggle("自动朗读", isOn: $settings.enabled)
                        .labelsHidden()
                        .tint(companionPink)
                }
                if settings.enabled {
                    configuration
                }
            }
        }
        .onChange(of: settings.provider) {
            key = ""
            keyStatus = nil
        }
        .onChange(of: [settings.provider.rawValue, settings.preset.rawValue, settings.grokVoice.rawValue,
                       settings.customURL, settings.customModel, settings.customVoice, String(settings.enabled)],
                  resetPreview)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { preview.stop() }
        }
        .onDisappear { preview.stop() }
    }

    private var configuration: some View {
        Group {
            Picker("语音服务商", selection: $settings.provider) {
                ForEach(CompanionVoiceSettings.Provider.allCases) { provider in
                    Text(provider.title).tag(provider)
                }
            }
            .pickerStyle(.segmented)

            switch settings.provider {
            case .siliconFlow:
                Picker("音色", selection: $settings.preset) {
                    ForEach(CompanionVoiceSettings.Preset.allCases) { preset in
                        Text(preset.title).tag(preset)
                    }
                }
            case .grok:
                Picker("音色", selection: $settings.grokVoice) {
                    ForEach(CompanionVoiceSettings.GrokVoice.allCases) { voice in
                        Text(voice.title).tag(voice)
                    }
                }
            case .custom:
                field("HTTPS 地址", text: $settings.customURL)
                    .keyboardType(.URL)
                field("语音模型", text: $settings.customModel)
                field("音色 ID", text: $settings.customVoice)
            }

            SecureField(
                settings.hasSeparateKey ? "密钥已保存" :
                    settings.provider == .custom ? "API 密钥" : "语音密钥（可选）",
                text: $key
            )
            .textContentType(.password)
            .padding(12)
            .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack(spacing: 10) {
                Button("保存密钥", systemImage: "key", action: saveKey)
                    .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer(minLength: 4)
                if settings.hasSeparateKey {
                    Button("清除", role: .destructive, action: clearKey)
                }
            }
            .font(.caption.weight(.semibold))

            if let keyStatus {
                Text(keyStatus).font(.caption).foregroundStyle(.secondary)
            }

            Button {
                if preview.isBusy {
                    preview.stop()
                } else {
                    preview.play("嗨，听得到吗？今天也来陪我聊一会儿吧。", id: previewID, using: settings)
                }
            } label: {
                Label(previewTitle, systemImage: preview.isBusy ? "stop.fill" : "speaker.wave.2.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .tint(companionPink)

            if case .failed(let message) = preview.phase {
                Text(message).font(.caption).foregroundStyle(.orange)
            }
        }
    }

    private var previewTitle: String {
        switch preview.phase {
        case .loading: "生成中…"
        case .playing: "停止"
        default: "试听"
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(12)
            .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func saveKey() {
        do {
            try settings.saveKey(key)
            key = ""
            keyStatus = "已保存"
            resetPreview()
        } catch {
            keyStatus = error.localizedDescription
        }
    }

    private func clearKey() {
        do {
            try settings.saveKey("")
            keyStatus = "已清除"
            resetPreview()
        } catch {
            keyStatus = error.localizedDescription
        }
    }

    private func resetPreview() {
        preview.stop()
        previewID = UUID()
    }
}

struct CompanionInlineComposer: View {
    @Environment(CompanionStore.self) private var companion
    @FocusState private var focused: Bool
    @State private var draft = ""
    @State private var sendError: String?
    @State private var sendTask: Task<Void, Never>?
    let onClose: () -> Void
    let onSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !companion.modelSettings.hasAPIKey {
                Button("配置模型", systemImage: "key", action: onSettings)
                    .font(.caption.weight(.semibold))
                    .tint(companionPink)
            } else if let sendError {
                Text(sendError)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .accessibilityAddTraits(.updatesFrequently)
            }

            HStack(spacing: 8) {
                TextField("对\(companion.name)说点什么", text: $draft, axis: .vertical)
                    .focused($focused)
                    .lineLimit(1...2)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .onChange(of: draft) { _, text in
                        if text.count > 400 { draft = String(text.prefix(400)) }
                    }
                    .accessibilityIdentifier("companionChatInput")

                Button(action: send) {
                    Group {
                        if sendTask != nil {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.up").fontWeight(.semibold)
                        }
                    }
                    .frame(width: 22, height: 22)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .tint(companionPink)
                .accessibilityLabel("发送消息")
                .disabled(sendTask != nil || companion.pendingMessage != nil || !companion.modelSettings.hasAPIKey
                          || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button {
                    focused = false
                    onClose()
                } label: {
                    Image(systemName: "xmark").font(.footnote.weight(.semibold))
                        .frame(minWidth: 34, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭聊天")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .task { focused = true }
    }

    private func send() {
        guard sendTask == nil, companion.pendingMessage == nil else { return }
        let message = draft
        sendError = nil
        sendTask = Task {
            defer { sendTask = nil }
            do {
                try await companion.send(message)
                if draft == message { draft = "" }
            } catch is CancellationError {
                return
            } catch AIClientError.invalidBaseURL {
                sendError = "检查接口地址"
            } catch AIClientError.missingModel {
                sendError = "填写模型名称"
            } catch {
                sendError = "发送失败"
            }
        }
    }
}
