import SwiftUI

private let companionPink = Color(red: 1, green: 0.64, blue: 0.80)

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
        VStack(alignment: .leading, spacing: 12) {
            Button(action: onShop) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("好感度", systemImage: "heart.fill")
                            .font(.headline)
                            .foregroundStyle(companionPink)
                        Spacer()
                        Text("\(affection)/100")
                            .font(.headline.monospacedDigit())
                            .contentTransition(.numericText())
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: Double(affection), total: 100)
                        .tint(companionPink)
                        .accessibilityHidden(true)
                    if offer > 0 {
                        Label("昨日奖励 +\(offer) 点可领取", systemImage: "gift")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.orange)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("好感度 \(affection) 分，打开投喂商店" + (offer > 0 ? "，有奖励可领" : ""))

            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(companion.name).font(.subheadline.weight(.semibold))
                    Label("\(companion.wallet.balance.formatted()) 专注点数", systemImage: "sparkles")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Menu {
                    Button("聊天", systemImage: "bubble.left", action: onChat)
                    Button("打招呼", systemImage: "hand.wave", action: companion.greet)
                    Button("自律打卡", systemImage: "checkmark.circle", action: onCheckIn)
                } label: {
                    Label("互动", systemImage: "bubble.left")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.glass)
                .tint(companionPink)
            }
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 24)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.24, green: 0.13, blue: 0.28), Color(red: 0.11, green: 0.09, blue: 0.19)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 24).strokeBorder(companionPink.opacity(0.20))
                }
        }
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
        ScrollView {
            VStack(spacing: 14) {
                characterCard(.maid, subtitle: "粉发女仆") {
                    Image("CompanionMaid")
                        .resizable()
                        .scaledToFit()
                }

                characterCard(.momo, subtitle: "SKY专属") {
                    CompanionMomoSprite()
                        .saturation(companion.isUnlocked(.momo) ? 1 : 0)
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 7) {
                        LabeledContent("自律指数折算", value: "\(companion.disciplinePoints(checkIns.score))/40")
                        LabeledContent("互动累积", value: "\(companion.interactionPoints)/60")
                    }
                    .font(.subheadline)
                }

                lockedCard("深发女仆", artwork: "LockedDarkMaid")
                lockedCard("眼镜秘书", artwork: "LockedSecretary")
            }
            .padding(16)
            .padding(.bottom, 70)
        }
        .navigationTitle("角色")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .alert("给角色改名", isPresented: $renaming) {
            TextField("角色名字", text: $editedName)
                .textContentType(.nickname)
            Button("保存") { companion.rename(editedName) }
            Button("取消", role: .cancel) {}
        } message: {
            Text("最多 16 个字符")
        }
        .alert("解锁\(CompanionCharacter.momo.defaultName)", isPresented: $unlockingMomo) {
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
        return GlassCard {
            HStack(spacing: 15) {
                artwork()
                    .frame(width: 99, height: 138)
                    .background(companionPink.opacity(0.12), in: .rect(cornerRadius: 18))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    Text(companion.name(for: character))
                        .font(.title2.weight(.semibold))
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                    if selected {
                        Label("当前桌宠 · 好感度 \(companion.affection(at: checkIns.score))/100", systemImage: "heart.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(companionPink)
                        Button("改名字", systemImage: "pencil") {
                            editedName = companion.name
                            renaming = true
                        }
                        .buttonStyle(.glass)
                        .tint(companionPink)
                    } else if unlocked {
                        Button("设为桌宠", systemImage: "checkmark.circle") { companion.select(character) }
                            .buttonStyle(.glass)
                            .tint(companionPink)
                    } else {
                        Button("输入专属密码", systemImage: "lock") {
                            password = ""
                            incorrectPassword = false
                            unlockingMomo = true
                        }
                        .buttonStyle(.glass)
                        .tint(companionPink)
                        if incorrectPassword {
                            Text("密码不正确")
                                .font(.footnote)
                                .foregroundStyle(.orange)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func lockedCard(_ title: String, artwork: String) -> some View {
        GlassCard {
            HStack(spacing: 13) {
                Image(artwork)
                    .resizable()
                    .scaledToFit()
                    .saturation(0)
                    .opacity(0.75)
                    .frame(width: 94, height: 104)
                    .background(.white.opacity(0.06), in: .rect(cornerRadius: 13))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text("未开放").font(.caption)
                }
                Spacer()
                Image(systemName: "lock.fill")
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.secondary)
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
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("角色语音", systemImage: "waveform")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(companionPink)
                Toggle("自动朗读聊天回复", isOn: $settings.enabled)
                    .tint(companionPink)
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
                field("HTTPS 接口地址", text: $settings.customURL)
                    .keyboardType(.URL)
                field("语音模型名称", text: $settings.customModel)
                field("音色 ID", text: $settings.customVoice)
                Text("/audio/speech 须直接返回音频。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            SecureField(
                settings.hasSeparateKey ? "语音密钥已保存" :
                    settings.provider == .custom ? "语音 API 密钥" : "语音密钥（可沿用聊天密钥）",
                text: $key
            )
                .textContentType(.password)
                .padding(13)
                .background(.white.opacity(0.06), in: .rect(cornerRadius: 14))
            HStack {
                Button("保存语音密钥", systemImage: "key", action: saveKey)
                    .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer(minLength: 4)
                if settings.hasSeparateKey {
                    Button("清除", role: .destructive, action: clearKey)
                }
            }
            .font(.footnote.weight(.semibold))

            if let keyStatus {
                Text(keyStatus).font(.footnote).foregroundStyle(.secondary)
            }

            Button {
                if preview.isBusy {
                    preview.stop()
                } else {
                    preview.play("嗨，听得到吗？今天也来陪我聊一会儿吧。", id: previewID, using: settings)
                }
            } label: {
                Label(previewTitle, systemImage: preview.isBusy ? "stop.fill" : "speaker.wave.2.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .tint(companionPink)

            if case .failed(let message) = preview.phase {
                Text(message).font(.footnote).foregroundStyle(.orange)
            }
            Text("回复文字会发送给语音服务商。播放遵循手机静音设置。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var previewTitle: String {
        switch preview.phase {
        case .loading: "正在生成 · 点按取消"
        case .playing: "停止试听"
        default: "试听音色"
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(13)
            .background(.white.opacity(0.06), in: .rect(cornerRadius: 14))
    }

    private func saveKey() {
        do {
            try settings.saveKey(key)
            key = ""
            keyStatus = "语音密钥已保存到本机。"
            resetPreview()
        } catch {
            keyStatus = error.localizedDescription
        }
    }

    private func clearKey() {
        do {
            try settings.saveKey("")
            keyStatus = "独立语音密钥已清除。"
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
                Button("配置虚拟人物大模型", systemImage: "key", action: onSettings)
                    .font(.footnote.weight(.semibold))
                    .tint(companionPink)
            } else if let sendError {
                Text(sendError)
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .accessibilityAddTraits(.updatesFrequently)
            }

            HStack(spacing: 8) {
                TextField("对\(companion.name)说点什么", text: $draft, axis: .vertical)
                    .focused($focused)
                    .lineLimit(1...2)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(.quaternary, in: .rect(cornerRadius: 15))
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
        .padding(.vertical, 6)
        .background(.regularMaterial)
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
                sendError = "请检查大模型接口地址。"
            } catch AIClientError.missingModel {
                sendError = "请填写大模型名称。"
            } catch {
                sendError = "消息发送失败，请检查接口配置或网络后重试。"
            }
        }
    }
}

