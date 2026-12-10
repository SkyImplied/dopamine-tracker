import SwiftUI
import UIKit

private struct ScreenWidthReader: UIViewRepresentable {
    let onChange: (CGFloat) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        reportWidth(from: view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        reportWidth(from: uiView)
    }

    private func reportWidth(from view: UIView) {
        DispatchQueue.main.async {
            let width = view.window?.windowScene?.screen.bounds.width ?? view.bounds.width
            guard width > 0 else { return }
            onChange(width)
        }
    }
}

struct AIView: View {
    @Environment(CheckInStore.self) private var store
    @Environment(AISettings.self) private var settings
    @Environment(AIConversationStore.self) private var conversations
    @Environment(\.colorScheme) private var colorScheme
    let onReturnHome: () -> Void
    let onCheckInComplete: (CheckIn) -> Void

    @State private var input = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingSettings = false
    @State private var showingHistory = false
    @State private var proposedCheckIns: [ProposedCheckIn] = []
    @State private var visibleScreenWidth: CGFloat?
    @State private var successKind: CheckInKind?
    @State private var pendingPetCheckIn: CheckIn?
    @State private var pendingScoreAlert: ScoreAlert?
    @State private var scoreAlert: ScoreAlert?
    @AppStorage("discreetMode") private var discreetMode = true
    @FocusState private var isInputFocused: Bool

    var body: some View {
        ZStack {
            AuroraBackground(accent: .flyMeMint)

            GeometryReader { geometry in
                let contentWidth = min(geometry.size.width, visibleScreenWidth ?? geometry.size.width)

                VStack(spacing: 0) {
                    header
                    conversation
                    composer
                }
                .frame(width: contentWidth, height: geometry.size.height)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .clipped()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            successOverlay
        }
        .overlay {
            scoreCareOverlay
        }
        .background {
            ScreenWidthReader { width in
                guard visibleScreenWidth != width else { return }
                visibleScreenWidth = width
            }
        }
        .sheet(isPresented: $showingSettings) {
            AISettingsView(initialTab: .assistant)
                .presentationDetents([.large])
                .presentationBackground(.ultraThinMaterial)
        }
        .sheet(isPresented: $showingHistory) {
            AIConversationHistoryView()
                .presentationDetents([.medium, .large])
                .presentationBackground(.ultraThinMaterial)
        }
        .alert("连接失败", isPresented: .constant(errorMessage != nil)) {
            Button("好") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .simultaneousGesture(edgeBackGesture)
    }

    private var edgeBackGesture: some Gesture {
        DragGesture(minimumDistance: 18, coordinateSpace: .global)
            .onEnded { value in
                let beganAtLeftEdge = value.startLocation.x <= 24
                let movedRight = value.translation.width >= 80
                let mostlyHorizontal = abs(value.translation.width) > abs(value.translation.height) * 1.4
                guard beganAtLeftEdge, movedRight, mostlyHorizontal else { return }
                isInputFocused = false
                onReturnHome()
            }
    }

    @ViewBuilder
    private var successOverlay: some View {
        if let successKind {
            CheckInSuccessView(kind: successKind) {
                finishSuccess()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
            .zIndex(20)
        }
    }

    @ViewBuilder
    private var scoreCareOverlay: some View {
        if let scoreAlert, successKind == nil {
            ScoreCareView(alert: scoreAlert) {
                withAnimation(.easeOut(duration: 0.22)) {
                    self.scoreAlert = nil
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
            .zIndex(21)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            HeaderIconButton(symbol: "chevron.left", label: "回到今天", tint: .flyMeMint, size: .regular) {
                isInputFocused = false
                onReturnHome()
            }

            HStack(spacing: 7) {
                Text("助手")
                    .font(.title2.weight(.bold))
                    .fontDesign(.rounded)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Circle()
                    .fill(settings.hasAPIKey ? Color.flyMeMint : Color.orange)
                    .frame(width: 7, height: 7)
                    .accessibilityLabel(settings.hasAPIKey ? "已配置" : "未配置")
            }

            Spacer(minLength: 6)

            HStack(spacing: 8) {
                HeaderIconButton(symbol: "plus", label: "新对话", size: .regular) {
                    newConversation()
                }
                HeaderIconButton(symbol: "clock.arrow.circlepath", label: "历史对话", size: .regular) {
                    showingHistory = true
                }
                HeaderIconButton(symbol: "gearshape.fill", label: "智能助手设置", size: .regular) {
                    showingSettings = true
                }
            }
        }
        .padding(.horizontal, FlyMeSpace.lg)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(messages) { message in
                        messageBubble(message)
                            .id(message.id)
                    }
                    if !proposedCheckIns.isEmpty {
                        proposedRecordsCard
                    }
                    if isLoading {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text("正在思考…")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.flyMeSurface, in: .capsule)
                        .overlay {
                            Capsule().strokeBorder(Color.flyMeHairline, lineWidth: 0.7)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("正在回复")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, FlyMeSpace.lg)
                .padding(.top, 8)
                .padding(.bottom, 18)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .simultaneousGesture(
                TapGesture().onEnded {
                    isInputFocused = false
                }
            )
            .onChange(of: messages.count) {
                guard let id = messages.last?.id else { return }
                withAnimation { proxy.scrollTo(id, anchor: .bottom) }
            }
        }
    }

    private func promptChip(_ title: String, symbol: String, prompt: String) -> some View {
        Button {
            send(prompt)
        } label: {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .disabled(isLoading)
    }

    @ViewBuilder
    private func messageBubble(_ message: AIMessage) -> some View {
        if message.role == .user {
            HStack {
                Spacer(minLength: 52)
                ViewThatFits(in: .horizontal) {
                    bubbleText(message, isUser: true)
                        .fixedSize(horizontal: true, vertical: false)
                    bubbleText(message, isUser: true)
                        .frame(maxWidth: 260, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity)
        } else {
            HStack {
                bubbleText(message, isUser: false)
                    .frame(maxWidth: 310, alignment: .leading)
                Spacer(minLength: 52)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func bubbleText(_ message: AIMessage, isUser: Bool) -> some View {
        let isDark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return Text(renderedContent(for: message))
            .font(.body)
            .lineSpacing(4)
            .textSelection(.enabled)
            .padding(14)
            .background(
                isUser ? Color.flyMeMint.opacity(isDark ? 0.22 : 0.14) : Color.flyMeSurface,
                in: shape
            )
            .overlay {
                shape.strokeBorder(
                    isUser ? Color.flyMeMint.opacity(isDark ? 0.34 : 0.26) : Color.flyMeHairline,
                    lineWidth: 0.75
                )
            }
    }

    private func renderedContent(for message: AIMessage) -> AttributedString {
        guard message.role == .assistant else {
            return AttributedString(message.content)
        }

        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        let formattedContent = formattedAssistantContent(message.content)
        return (try? AttributedString(markdown: formattedContent, options: options))
            ?? AttributedString(formattedContent)
    }

    private func formattedAssistantContent(_ content: String) -> String {
        var formatted = content.replacingOccurrences(of: "\r\n", with: "\n")

        let inlineListBoundary = #"(?<!\n)[ \t]+(?=(?:[1-9]|1[0-9])[.、][ \t]*)"#
        formatted = formatted.replacingOccurrences(
            of: inlineListBoundary,
            with: "\n\n",
            options: .regularExpression
        )

        let inlineBulletBoundary = #"(?<!\n)[ \t]+(?=[\-•][ \t]+)"#
        formatted = formatted.replacingOccurrences(
            of: inlineBulletBoundary,
            with: "\n\n",
            options: .regularExpression
        )

        return formatted
    }

    private var composer: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                promptChip("趋势", symbol: "chart.xyaxis.line", prompt: "请总结我的近 14 天趋势，并给一个简短判断。")
                promptChip("建议", symbol: "sparkles", prompt: "请根据我的趋势给 3 条具体、低压力、今天就能做的建议。")
                promptChip("补记", symbol: "plus.circle", prompt: "我想让你帮我补记记录。请告诉我可以直接怎么说，并提醒我你会先生成待确认记录。")
            }

            HStack(alignment: .bottom, spacing: 10) {
                TextField("输入消息", text: $input, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(minHeight: 42)
                    .focused($isInputFocused)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))

                Button("发送消息", systemImage: "arrow.up") {
                    send()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .tint(.flyMeMint)
                .disabled(!canSend)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private var canSend: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isLoading
    }

    private var proposedRecordsCard: some View {
        GlassCard(tint: .cyan, padding: 15, cornerRadius: FlyMeRadius.lg, elevation: .elevated) {
            VStack(alignment: .leading, spacing: 12) {
                ModuleHeader("待确认", symbol: "square.and.pencil", tint: .cyan) {
                    StatusPill(text: "\(proposedCheckIns.count)", tint: .cyan)
                }

                ForEach($proposedCheckIns) { $item in
                    HStack(alignment: .top, spacing: 10) {
                        ModuleIconBadge(
                            symbol: item.kind.displaySymbol(discreetMode: discreetMode),
                            tint: item.kind.displayTint(discreetMode: discreetMode),
                            size: 32,
                            cornerRadius: 10
                        )
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.kind.displayTitle(discreetMode: discreetMode, coded: true))
                                .font(.subheadline.weight(.semibold))
                            Text(item.date.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                            if !item.note.isEmpty {
                                Text(item.note)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            if item.kind == .masturbation {
                                Picker("方式", selection: $item.subtype) {
                                    ForEach(MasturbationSubtype.allCases) { subtype in
                                        Text(subtype.title).tag(subtype)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .padding(.top, 2)
                            }
                        }
                        Spacer(minLength: 4)
                        Button {
                            proposedCheckIns.removeAll { $0.id == item.id }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("移除这条待确认记录")
                    }
                    .padding(10)
                    .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                HStack(spacing: 10) {
                    Button {
                        proposedCheckIns.removeAll()
                    } label: {
                        Text("忽略")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)

                    Button {
                        confirmProposedRecords()
                    } label: {
                        Text("确认写入 \(proposedCheckIns.count) 条")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.cyan)
                }
            }
        }
    }

    private func send(_ explicitPrompt: String? = nil) {
        let prompt = (explicitPrompt ?? input).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isLoading else { return }
        isInputFocused = false

        do {
            let configuration = try settings.snapshot()
            let provider = settings.provider
            let context = store.aiTrendContext(
                includeDetailedCategories: settings.shareDetailedCategories,
                discreetMode: discreetMode
            )
            conversations.append(AIMessage(role: .user, content: prompt))
            input = ""
            isLoading = true

            Task {
                do {
                    let result = try await AIClient.send(
                        configuration: configuration,
                        provider: provider,
                        messages: messages,
                        trendContext: context
                    )
                    conversations.append(AIMessage(role: .assistant, content: result.reply))
                    proposedCheckIns = result.proposedCheckIns
                } catch {
                    errorMessage = error.localizedDescription
                }
                isLoading = false
            }
        } catch {
            if case AIClientError.missingAPIKey = error {
                errorMessage = nil
            } else {
                errorMessage = error.localizedDescription
            }
            showingSettings = true
        }
    }

    private func confirmProposedRecords() {
        let records = proposedCheckIns.map {
            CheckIn(kind: $0.kind, date: $0.date, note: $0.note, subtype: $0.subtype)
        }
        guard let first = records.first else { return }
        let scoreAlert = store.add(records)
        let now = Date.now
        pendingPetCheckIn = records.first {
            $0.date <= now && CompanionWallet.calendar.isDate($0.date, inSameDayAs: now)
        } ?? pendingPetCheckIn
        proposedCheckIns.removeAll()
        conversations.append(AIMessage(role: .assistant, content: "已保存 \(records.count) 条记录。"))
        presentCheckInSuccess(kind: first.kind, alert: scoreAlert)
    }

    private func presentCheckInSuccess(kind: CheckInKind, alert: ScoreAlert?) {
        pendingScoreAlert = alert
        withAnimation(.easeIn(duration: 0.22)) {
            successKind = kind
        }
    }

    private func finishSuccess() {
        withAnimation(.easeOut(duration: 0.22)) {
            successKind = nil
        }
        if let entry = pendingPetCheckIn {
            onCheckInComplete(entry)
            pendingPetCheckIn = nil
        }
        guard let pendingScoreAlert else { return }
        self.pendingScoreAlert = nil
        withAnimation(.easeIn(duration: 0.25).delay(0.12)) {
            scoreAlert = pendingScoreAlert
        }
    }

    private var messages: [AIMessage] {
        conversations.activeMessages
    }

    private func newConversation() {
        guard !isLoading else { return }
        proposedCheckIns.removeAll()
        input = ""
        isInputFocused = false
        conversations.newConversation()
    }
}

struct AIConversationHistoryView: View {
    @Environment(AIConversationStore.self) private var conversations
    @Environment(\.dismiss) private var dismiss
    @State private var pendingDeletion: AIConversation?

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground(accent: .flyMeMint)

                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(conversations.conversations) { conversation in
                            let active = conversation.id == conversations.activeConversationID
                            GlassCard(tint: active ? .flyMeMint : nil, padding: 14, cornerRadius: 20) {
                                HStack(spacing: 10) {
                                    Button {
                                        conversations.select(conversation)
                                        dismiss()
                                    } label: {
                                        HStack(spacing: 12) {
                                            ModuleIconBadge(
                                                symbol: active ? "checkmark.circle.fill" : "message.fill",
                                                tint: active ? .flyMeMint : .secondary,
                                                size: 34,
                                                cornerRadius: 11
                                            )
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(conversation.title)
                                                    .font(.subheadline.weight(.semibold))
                                                    .lineLimit(1)
                                                Text("\(conversation.messages.count) 条 · \(conversation.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer(minLength: 0)
                                        }
                                        .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain)

                                    Button("删除对话", systemImage: "trash.fill", role: .destructive) {
                                        pendingDeletion = conversation
                                    }
                                    .labelStyle(.iconOnly)
                                    .buttonStyle(.glass)
                                    .buttonBorderShape(.circle)
                                    .controlSize(.small)
                                    .tint(.red)
                                }
                            }
                            .contextMenu {
                                Button("删除对话", systemImage: "trash", role: .destructive) {
                                    pendingDeletion = conversation
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("历史对话")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("新对话") {
                        conversations.newConversation()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .alert("删除对话？", isPresented: deletionBinding) {
                Button("取消", role: .cancel) {
                    pendingDeletion = nil
                }
                Button("删除", role: .destructive) {
                    if let pendingDeletion {
                        conversations.delete(pendingDeletion)
                    }
                    pendingDeletion = nil
                }
            }
        }
    }

    private var deletionBinding: Binding<Bool> {
        Binding(
            get: { pendingDeletion != nil },
            set: { isPresented in
                if !isPresented {
                    pendingDeletion = nil
                }
            }
        )
    }
}

enum AISettingsTab: String, CaseIterable, Identifiable {
    case assistant = "助手"
    case companion = "陪伴"

    var id: Self { self }

    var accent: Color {
        switch self {
        case .assistant: .flyMeMint
        case .companion: .flyMePink
        }
    }
}

struct AISettingsView: View {
    @Environment(\.dismiss) private var dismiss
    var initialTab: AISettingsTab = .assistant

    var body: some View {
        NavigationStack {
            AISettingsContent(initialTab: initialTab)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { dismiss() }
                    }
                }
        }
    }
}

struct AISettingsContent: View {
    @Environment(AISettings.self) private var assistantSettings
    @Environment(CompanionStore.self) private var companion
    @State private var selectedTab: AISettingsTab
    @State private var apiKey = ""
    @State private var statusMessage: String?

    init(initialTab: AISettingsTab = .assistant) {
        _selectedTab = State(initialValue: initialTab)
    }

    private var activeSettings: AISettings {
        selectedTab == .assistant ? assistantSettings : companion.modelSettings
    }

    var body: some View {
        ZStack {
            AuroraBackground(accent: selectedTab.accent)

            ScrollView {
                VStack(spacing: 14) {
                    Picker("AI 场景", selection: $selectedTab) {
                        ForEach(AISettingsTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)

                    modelCard(for: activeSettings, accent: selectedTab.accent)

                    if selectedTab == .assistant {
                        assistantOptionsCard
                    } else {
                        CompanionVoiceSettingsCard(settings: companion.voiceSettings)
                    }
                }
                .padding(16)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .onChange(of: selectedTab) {
            apiKey = ""
            statusMessage = nil
        }
        .onChange(of: activeSettings.provider) {
            apiKey = ""
            statusMessage = nil
        }
        .navigationTitle("AI 模型")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func modelCard(for target: AISettings, accent: Color) -> some View {
        @Bindable var settings = target
        return GlassCard(tint: accent, padding: FlyMeSpace.lg, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 12) {
                ModuleHeader(
                    selectedTab == .assistant ? "助手模型" : "陪伴模型",
                    symbol: "network",
                    tint: accent
                ) {
                    StatusPill(
                        text: settings.hasAPIKey ? "已配置" : "未配置",
                        tint: settings.hasAPIKey ? .flyMeMint : .orange
                    )
                }

                LabeledContent("服务商") {
                    Picker("服务商", selection: $settings.provider) {
                        ForEach(AIProvider.allCases) { provider in
                            Text(provider.title).tag(provider)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                if settings.provider == .grok {
                    LabeledContent("地址", value: settings.provider.defaultBaseURL)
                        .font(.caption)
                } else {
                    field("接口地址", text: $settings.baseURL)
                }
                field("模型名称", text: $settings.model)

                SecureField(settings.hasAPIKey ? "密钥已保存" : "API 密钥", text: $apiKey)
                    .textContentType(.password)
                    .padding(12)
                    .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                Button {
                    saveKey(into: target)
                } label: {
                    Label("保存密钥", systemImage: "key.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .tint(accent)
                .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if let statusMessage {
                    StatusPill(text: statusMessage, symbol: "checkmark.circle", tint: .flyMeMint)
                }
            }
        }
    }

    private var assistantOptionsCard: some View {
        @Bindable var settings = assistantSettings
        return GlassCard(padding: 15, cornerRadius: FlyMeRadius.lg) {
            Toggle(isOn: $settings.shareDetailedCategories) {
                HStack(spacing: 12) {
                    ModuleIconBadge(symbol: "chart.bar.doc.horizontal", tint: .purple, size: 32, cornerRadius: 10)
                    Text("附带分类明细")
                        .font(.subheadline.weight(.semibold))
                }
            }
            .tint(.purple)
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(12)
            .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func saveKey(into target: AISettings) {
        do {
            try target.saveAPIKey(apiKey)
            apiKey = ""
            statusMessage = "已保存"
        } catch {
            statusMessage = error.localizedDescription
        }
    }
}
