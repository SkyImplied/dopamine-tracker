import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct FriendsView: View {
    @Environment(CloudAccount.self) private var cloud
    @Environment(FriendsStore.self) private var friends
    @State private var sheet: FriendsSheet?
    @State private var removal: FriendRow?
    @State private var actionMessage: String?
    @State private var changingConnection: String?
    @State private var isScrolled = false

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground(accent: .flyMeAccent)

                ScrollView {
                    VStack(spacing: 14) {
                        PageHeader(title: "好友") {
                            if friends.profile != nil, let identity = cloud.friendIdentity, friends.identity == identity {
                                HeaderCapsuleButton(title: "添加", symbol: "person.badge.plus", tint: .flyMeAccent) {
                                    sheet = .invite
                                }
                            }
                        }

                        if let identity = cloud.friendIdentity {
                            if friends.identity == identity {
                                friendModules(identity)
                            } else {
                                GlassCard(padding: 28, cornerRadius: 24) {
                                    ProgressView()
                                        .frame(maxWidth: .infinity)
                                }
                            }
                        } else if cloud.isSignedIn {
                            emptyStateCard(symbol: "person.2.slash", tint: .orange, title: "需验证邮箱")
                        } else if cloud.isConfigured {
                            GlassCard(tint: .flyMeAccent, padding: 26, cornerRadius: FlyMeRadius.xl, elevation: .elevated) {
                                VStack(spacing: 16) {
                                    ModuleIconBadge(symbol: "person.2.fill", tint: .flyMeAccent, size: 54, cornerRadius: 18)
                                    Text("好友与榜单")
                                        .font(.headline)
                                    PageAction(title: "登录账号", symbol: "person.crop.circle", prominent: true) {
                                        sheet = .signIn
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }
                        } else {
                            emptyStateCard(symbol: "icloud.slash", tint: .secondary, title: "未配置云端")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 114)
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    if friends.identity != nil { await friends.refresh() }
                }
                .onScrollGeometryChange(for: Bool.self) {
                    $0.contentOffset.y + $0.contentInsets.top > 10
                } action: { _, newValue in
                    isScrolled = newValue
                }
                .overlay(alignment: .top) {
                    TopStatusBarBlur(isVisible: isScrolled)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .signIn:
                    CloudSignInSheet()
                        .presentationDetents([.medium, .large])
                case .profile(let identity, let profile):
                    FriendProfileEditor(identity: identity, original: profile)
                case .invite:
                    FriendInviteSheet()
                        .presentationDetents([.medium, .large])
                }
            }
            .alert("提示", isPresented: showingActionMessage) {
                Button("好", role: .cancel) {}
            } message: {
                if let actionMessage { Text(actionMessage) }
            }
            .confirmationDialog("好友", isPresented: showingRemoval, titleVisibility: .visible, presenting: removal) { row in
                Button(removalTitle(row), role: .destructive) { change(row, accept: false) }
                Button("取消", role: .cancel) {}
            } message: { row in
                if row.connection.status == .accepted {
                    Text("移除 \(row.name)")
                }
            }
            .task(id: friends.identity?.uid) {
                guard friends.identity != nil else { return }
                await friends.refresh()
            }
            .onChange(of: cloud.friendIdentity?.uid) {
                if sheet?.id != FriendsSheet.signIn.id { sheet = nil }
                removal = nil
                actionMessage = nil
                changingConnection = nil
            }
        }
    }

    private func emptyStateCard(symbol: String, tint: Color, title: String, detail: String? = nil) -> some View {
        GlassCard(padding: 26, cornerRadius: FlyMeRadius.xl) {
            VStack(spacing: 12) {
                ModuleIconBadge(symbol: symbol, tint: tint, size: 48, cornerRadius: 16)
                VStack(spacing: 4) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    if let detail {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func friendModules(_ identity: FriendIdentity) -> some View {
        let profile = friends.profile ?? identity.defaultProfile
        let accepted = friends.rows.filter { $0.connection.status == .accepted }
        let pending = friends.rows.filter { $0.connection.status == .pending }

        // Profile Module
        Button {
            sheet = .profile(identity, friends.profile)
        } label: {
            GlassCard(tint: .flyMeAccent, padding: 14, cornerRadius: 24) {
                HStack(spacing: 12) {
                    FriendAvatar(profile: profile, size: 48)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(profile.name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        HStack(spacing: 6) {
                            StatusPill(
                                text: friends.profile == nil ? "未设置" : (profile.sharesScore ? "上榜中" : "已隐藏"),
                                tint: profile.sharesScore ? .mint : .secondary
                            )
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(FlyMeCardButtonStyle())
        .disabled(!friends.profileLoaded || friends.profileError != nil)

        if let error = friends.profileError {
            StatusPill(text: error, symbol: "exclamationmark.triangle", tint: .orange)
                .frame(maxWidth: .infinity, alignment: .leading)
        }

        // Leaderboard 2-Column Bento Modules
        HStack(spacing: 12) {
            ForEach(FriendsBoard.allCases) { board in
                NavigationLink {
                    FriendsLeaderboard(board: board)
                } label: {
                    GlassCard(tint: board.tint, padding: 15, cornerRadius: FlyMeRadius.lg) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                ModuleIconBadge(symbol: board.symbol, tint: board.tint, size: 36, cornerRadius: 12)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                            }
                            Text(board.shortTitle)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    }
                }
                .buttonStyle(FlyMeCardButtonStyle())
            }
        }
        .fixedSize(horizontal: false, vertical: true)

        // Pending Requests Module
        if !pending.isEmpty {
            GlassCard(tint: .orange, padding: 16, cornerRadius: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    ModuleHeader("申请", symbol: "bell.badge.fill", tint: .orange) {
                        StatusPill(text: "\(pending.count)", tint: .orange)
                    }
                    ForEach(pending) { row in
                        friendRow(row, isIncoming: row.connection.recipient == identity.uid, isLast: row.id == pending.last?.id)
                    }
                }
            }
        }

        // Accepted Friends Module
        GlassCard(padding: 16, cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 12) {
                ModuleHeader("列表", symbol: "person.2.fill", tint: .flyMeAccent) {
                    StatusPill(text: "\(accepted.count)", tint: .flyMeAccent)
                }

                if friends.isLoading && accepted.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                } else if let error = friends.listError {
                    Label(error, systemImage: "exclamationmark.icloud")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if accepted.isEmpty {
                    Text(friends.profile == nil ? "先保存资料" : "暂无好友")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                } else {
                    ForEach(accepted) { row in
                        friendRow(row, isIncoming: false, isLast: row.id == accepted.last?.id)
                    }
                }
            }
        }
    }

    private func friendRow(_ row: FriendRow, isIncoming: Bool, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                FriendAvatar(profile: row.profile, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(.subheadline.weight(.semibold))
                    if row.connection.status == .pending {
                        Text(isIncoming ? "申请添加" : "待确认")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if isIncoming {
                    HStack(spacing: 8) {
                        Button("接受申请", systemImage: "checkmark") {
                            change(row, accept: true)
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(.small)
                        .tint(.mint)
                        .disabled(changingConnection != nil)

                        Button("拒绝申请", systemImage: "xmark") {
                            removal = row
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(.small)
                        .tint(.red)
                        .disabled(changingConnection != nil)
                    }
                } else {
                    Menu {
                        Button(role: .destructive) {
                            removal = row
                        } label: {
                            Label(removalTitle(row), systemImage: "xmark.circle")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.small)
                    .accessibilityLabel("管理 \(row.name) 的好友关系")
                    .disabled(changingConnection != nil)
                }
            }
            .padding(.vertical, 8)

            if !isLast {
                Divider().overlay(Color.flyMeHairline)
            }
        }
    }

    private func removalTitle(_ row: FriendRow) -> String {
        if row.connection.status == .accepted { return "移除好友" }
        return row.connection.recipient == friends.identity?.uid ? "拒绝申请" : "撤回申请"
    }

    private func change(_ row: FriendRow, accept: Bool) {
        guard changingConnection == nil else { return }
        let account = friends.identity?.uid
        changingConnection = row.id
        Task {
            defer {
                if friends.identity?.uid == account { changingConnection = nil }
            }
            do {
                try await friends.changeConnection(row.connection, accepting: accept)
                if friends.identity?.uid == account { await friends.refresh() }
            } catch {
                guard friends.identity?.uid == account else { return }
                actionMessage = friendMessage(error, fallback: "操作失败，请重试")
            }
        }
    }

    private var showingRemoval: Binding<Bool> {
        Binding(get: { removal != nil }, set: { if !$0 { removal = nil } })
    }

    private var showingActionMessage: Binding<Bool> {
        Binding(get: { actionMessage != nil }, set: { if !$0 { actionMessage = nil } })
    }

    private enum FriendsSheet: Identifiable {
        case signIn, invite
        case profile(FriendIdentity, FriendProfile?)

        var id: String {
            switch self {
            case .signIn: "signIn"
            case .invite: "invite"
            case .profile: "profile"
            }
        }
    }
}

private enum FriendsBoard: CaseIterable, Identifiable {
    case discipline
    case takeoffs

    var id: Self { self }
    var title: String { self == .discipline ? "自律榜" : "起飞榜" }
    var shortTitle: String { title }
    var symbol: String { self == .discipline ? "trophy.fill" : "airplane" }
    var tint: Color { self == .discipline ? .cyan : .purple }
    var unit: String { self == .discipline ? "分" : "次" }
    var emptyTime: String { "暂无记录" }
}

private struct FriendsLeaderboard: View {
    @Environment(FriendsStore.self) private var friends
    @Environment(CloudAccount.self) private var cloud
    @Environment(CheckInStore.self) private var checkIns
    @State private var changingSharing = false
    @State private var sharingError: String?
    let board: FriendsBoard

    var body: some View {
        ZStack {
            AuroraBackground(accent: board.tint)

            ScrollView {
                VStack(spacing: 14) {
                    if let identity = cloud.friendIdentity, friends.identity == identity {
                        switch board {
                        case .discipline:
                            disciplineSharingStatus
                        case .takeoffs:
                            takeoffSharingModule
                        }
                        rankingModule(for: identity.uid)
                    }
                }
                .padding(16)
                .padding(.bottom, 80)
            }
            .scrollIndicators(.hidden)
            .refreshable { await friends.refresh() }
        }
        .navigationTitle(board.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task(id: friends.identity?.uid) { await friends.refresh() }
    }

    @ViewBuilder
    private var disciplineSharingStatus: some View {
        if friends.profile?.sharesScore != true {
            StatusPill(text: "资料中开启上榜", symbol: "eye.slash", tint: .orange)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if friends.ownScore == nil {
            StatusPill(text: "同步中", symbol: "icloud", tint: .cyan)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var takeoffSharingModule: some View {
        let month = checkIns.takeoffLeaderboardMonth.start
        return GlassCard(tint: .purple, padding: 14, cornerRadius: 22) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    StatusPill(
                        text: month.formatted(takeoffDateFormat(.dateTime.year().month(.wide))),
                        symbol: "calendar",
                        tint: .purple
                    )
                    Spacer()
                    Toggle("参与", isOn: Binding(
                        get: { friends.sharesTakeoffs },
                        set: changeTakeoffSharing
                    ))
                    .labelsHidden()
                    .tint(.purple)
                    .disabled(changingSharing || !friends.takeoffSettingsLoaded
                              || (friends.profile == nil && !friends.sharesTakeoffs))
                }
                if changingSharing {
                    ProgressView().controlSize(.small)
                } else if let message = sharingError ?? friends.takeoffError {
                    Text(message).font(.caption).foregroundStyle(.orange)
                } else if friends.profileLoaded && friends.profile == nil {
                    Text("先保存资料").font(.caption).foregroundStyle(.secondary)
                } else if friends.sharesTakeoffs && friends.ownTakeoff?.value.monthStart != checkIns.takeoffLeaderboardMonth.start {
                    Label("待同步", systemImage: "icloud")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func rankingModule(for uid: String) -> some View {
        if let error = friends.listError {
            GlassCard {
                Label(error, systemImage: "exclamationmark.icloud")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } else {
            let rows = ranking(for: uid)
            GlassCard(padding: 8, cornerRadius: 24) {
                if rows.isEmpty {
                    if friends.isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                    } else {
                        VStack(spacing: 10) {
                            ModuleIconBadge(symbol: board.symbol, tint: board.tint, size: 42, cornerRadius: 14)
                            Text("暂无上榜")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 26)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(rows) { row in
                            rankingRow(row, uid: uid, isLast: row.id == rows.last?.id)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func rankingRow(_ row: RankingRow, uid: String, isLast: Bool) -> some View {
        let isMe = row.id == uid
        let rankTint: Color = switch row.rank {
        case 1: .orange
        case 2: .flyMeSilverRank
        case 3: .brown
        default: .secondary
        }
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Text(row.rank.formatted())
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .fontDesign(.rounded)
                    .foregroundStyle(rankTint)
                    .frame(width: 28, height: 28)
                    .background(rankTint.opacity(row.rank <= 3 ? 0.16 : 0.08), in: .circle)
                    .accessibilityLabel("第 \(row.rank) 名")

                FriendAvatar(profile: row.profile, size: 38)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(row.name)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        if isMe {
                            Text("我")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(board.tint)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(board.tint.opacity(0.14), in: .capsule)
                        }
                    }
                    Text(row.lastRecordAt.map { $0.formatted(recordDateFormat) } ?? board.emptyTime)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(board == .discipline ? row.value.formatted() : "\(row.value.formatted())次")
                    .font(.title3.weight(.bold).monospacedDigit())
                    .fontDesign(.rounded)
                    .foregroundStyle(board.tint)
                    .layoutPriority(1)
                    .accessibilityLabel(board == .discipline ? "自律指数 \(row.value) 分" : "本月起飞 \(row.value) 次")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(
                isMe ? board.tint.opacity(0.08) : .clear,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .accessibilityElement(children: .combine)

            if !isLast {
                Divider()
                    .overlay(Color.flyMeHairline)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)
            }
        }
    }

    private func changeTakeoffSharing(_ enabled: Bool) {
        guard !changingSharing else { return }
        changingSharing = true
        sharingError = nil
        Task {
            defer { changingSharing = false }
            do {
                try await friends.setTakeoffSharing(enabled)
            } catch {
                sharingError = friendMessage(error, fallback: "更新失败")
            }
        }
    }

    private var recordDateFormat: Date.FormatStyle {
        if board == .discipline { return Date.FormatStyle(date: .abbreviated, time: .shortened) }
        return takeoffDateFormat(.dateTime.month().day().hour().minute())
    }

    private func takeoffDateFormat(_ style: Date.FormatStyle) -> Date.FormatStyle {
        var format = style
        format.timeZone = FriendTakeoffValue.calendar.timeZone
        return format
    }

    private func ranking(for uid: String) -> [RankingRow] {
        let monthStart = checkIns.takeoffLeaderboardMonth.start
        let accepted = friends.rows.filter { $0.connection.status == .accepted }
        var rows: [RankingRow]

        switch board {
        case .discipline:
            rows = accepted.compactMap { row in
                row.score.map { RankingRow(id: row.connection.otherMember(for: uid), profile: row.profile, score: $0) }
            }
            if let score = friends.ownScore, let profile = friends.profile, profile.sharesScore {
                rows.append(RankingRow(id: uid, profile: profile, score: score))
            }
        case .takeoffs:
            rows = accepted.compactMap { row in
                guard let takeoff = row.takeoff, takeoff.value.monthStart == monthStart else { return nil }
                return RankingRow(id: row.connection.otherMember(for: uid), profile: row.profile, takeoff: takeoff)
            }
            if friends.sharesTakeoffs, let takeoff = friends.ownTakeoff, takeoff.value.monthStart == monthStart {
                rows.append(RankingRow(id: uid, profile: friends.profile, takeoff: takeoff))
            }
        }

        rows.sort {
            if $0.value != $1.value { return $0.value > $1.value }
            let nameOrder = $0.name.localizedCompare($1.name)
            return nameOrder == .orderedSame ? $0.id < $1.id : nameOrder == .orderedAscending
        }

        var previousValue: Int?
        var rank = 0
        return rows.enumerated().map { index, row in
            if previousValue != row.value {
                rank = index + 1
                previousValue = row.value
            }
            var ranked = row
            ranked.rank = rank
            return ranked
        }
    }

    private struct RankingRow: Identifiable {
        let id: String
        let profile: FriendProfile?
        let value: Int
        let lastRecordAt: Date?
        var rank = 0
        var name: String { profile?.name ?? "FlyMe" }

        init(id: String, profile: FriendProfile?, score: FriendScore) {
            self.id = id
            self.profile = profile
            value = score.value.points
            lastRecordAt = score.value.lastCheckInAt
        }

        init(id: String, profile: FriendProfile?, takeoff: FriendTakeoff) {
            self.id = id
            self.profile = profile
            value = takeoff.value.count
            lastRecordAt = takeoff.value.lastTakeoffAt
        }
    }
}

private struct FriendInviteSheet: View {
    @Environment(FriendsStore.self) private var friends
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var isSending = false
    @State private var message: String?
    @State private var didSend = false

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground(accent: .flyMeAccent)

                ScrollView {
                    VStack(spacing: 14) {
                        GlassCard(tint: .flyMeAccent, padding: FlyMeSpace.lg, cornerRadius: FlyMeRadius.xl) {
                            VStack(alignment: .leading, spacing: 12) {
                                ModuleHeader("Google 邮箱", symbol: "envelope.fill", tint: .flyMeAccent)

                                TextField("example@gmail.com", text: $email)
                                    .keyboardType(.emailAddress)
                                    .textContentType(.emailAddress)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .disabled(isSending || didSend)
                                    .onSubmit { send() }
                                    .padding(12)
                                    .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                                if isSending {
                                    HStack(spacing: 8) {
                                        ProgressView().controlSize(.small)
                                        Text("发送中…")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                if let message {
                                    StatusPill(
                                        text: message,
                                        symbol: didSend ? "checkmark.circle.fill" : "exclamationmark.triangle",
                                        tint: didSend ? .flyMeMint : .orange
                                    )
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("添加好友")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(didSend ? "完成" : "取消") { dismiss() }
                        .disabled(isSending)
                }
                if !didSend {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("发送") { send() }
                            .disabled(isSending || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
        .interactiveDismissDisabled(isSending)
    }

    private func send() {
        guard !isSending, !didSend else { return }
        let targetEmail = email
        isSending = true
        message = nil
        Task {
            defer { isSending = false }
            do {
                try await friends.sendRequest(email: targetEmail)
                didSend = true
                message = "已发送申请"
            } catch {
                message = friendMessage(error, fallback: "发送失败")
            }
        }
    }
}

private struct FriendProfileEditor: View {
    @Environment(FriendsStore.self) private var friends
    @Environment(\.dismiss) private var dismiss
    let identity: FriendIdentity
    let original: FriendProfile?
    @State private var name: String
    @State private var avatar: Data?
    @State private var discoverable: Bool
    @State private var sharesScore: Bool
    @State private var photo: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var isSaving = false
    @State private var message: String?

    init(identity: FriendIdentity, original: FriendProfile?) {
        self.identity = identity
        self.original = original
        let profile = original ?? identity.defaultProfile
        _name = State(initialValue: profile.name)
        _avatar = State(initialValue: profile.avatar)
        _discoverable = State(initialValue: profile.isDiscoverable)
        _sharesScore = State(initialValue: profile.sharesScore)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground(accent: .flyMeAccent)

                ScrollView {
                    VStack(spacing: 14) {
                        GlassCard(tint: .flyMeAccent, padding: FlyMeSpace.lg, cornerRadius: FlyMeRadius.xl) {
                            VStack(alignment: .leading, spacing: 14) {
                                ModuleHeader("资料", symbol: "person.crop.circle.fill", tint: .flyMeAccent)

                                HStack(spacing: 16) {
                                    FriendAvatar(profile: preview, size: 60)
                                    VStack(alignment: .leading, spacing: 6) {
                                        PhotosPicker(selection: $photo, matching: .images) {
                                            Label("更换头像", systemImage: "photo")
                                                .font(.caption.weight(.semibold))
                                        }
                                        .buttonStyle(.glass)
                                        .buttonBorderShape(.capsule)
                                        .controlSize(.small)

                                        if avatar != nil {
                                            Button("恢复默认头像") {
                                                photo = nil
                                                avatar = nil
                                            }
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                }

                                if isLoadingPhoto {
                                    ProgressView().controlSize(.small)
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    TextField("好友昵称", text: $name)
                                        .textContentType(.nickname)
                                        .padding(12)
                                        .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    if name != identity.defaultProfile.name {
                                        Button("恢复默认昵称") { name = identity.defaultProfile.name }
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }

                        GlassCard(padding: 15, cornerRadius: FlyMeRadius.xl) {
                            VStack(spacing: 0) {
                                Toggle("允许邮箱查找", isOn: $discoverable)
                                    .font(.subheadline.weight(.semibold))
                                    .disabled(identity.email == nil)
                                    .tint(.flyMeAccent)
                                    .frame(minHeight: 48)

                                Divider().overlay(Color.flyMeHairline)

                                Toggle("参与排行榜", isOn: $sharesScore)
                                    .font(.subheadline.weight(.semibold))
                                    .tint(.flyMeAccent)
                                    .frame(minHeight: 48)
                            }
                        }

                        if let message {
                            StatusPill(text: message, symbol: "exclamationmark.triangle", tint: .orange)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
                .disabled(isSaving)
            }
            .navigationTitle("好友资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", role: .cancel) { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(isLoadingPhoto || isSaving || FriendProfile.normalizedName(name) == nil)
                }
            }
        }
        .interactiveDismissDisabled(isSaving)
        .task(id: photo) {
            guard let photo else {
                isLoadingPhoto = false
                return
            }
            isLoadingPhoto = true
            message = nil
            defer { if !Task.isCancelled { isLoadingPhoto = false } }
            do {
                guard let data = try await photo.loadTransferable(type: Data.self),
                      let thumbnail = await Task.detached(priority: .userInitiated, operation: {
                          Self.thumbnail(from: data)
                      }).value else { throw CocoaError(.fileReadCorruptFile) }
                guard !Task.isCancelled else { return }
                avatar = thumbnail
            } catch {
                guard !Task.isCancelled else { return }
                message = "图片读取失败"
            }
        }
    }

    private var preview: FriendProfile {
        var profile = identity.defaultProfile
        profile.avatar = avatar
        return profile
    }

    private func save() {
        guard !isSaving, !isLoadingPhoto, friends.identity == identity else { return }
        isSaving = true
        message = nil
        Task {
            defer { isSaving = false }
            do {
                try await friends.saveProfile(name: name, avatar: avatar, discoverable: discoverable,
                                              sharesScore: sharesScore, original: original)
                dismiss()
            } catch {
                message = friendMessage(error, fallback: "保存失败")
            }
        }
    }

    private nonisolated static func thumbnail(from data: Data) -> Data? {
        guard let image = friendAvatarThumbnail(from: data) else { return nil }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.72] as CFDictionary)
        guard CGImageDestinationFinalize(destination), output.length <= 65_536 else { return nil }
        return output as Data
    }
}

private struct FriendAvatar: View {
    let profile: FriendProfile?
    let size: CGFloat

    var body: some View {
        Group {
            if let data = profile?.avatar, let image = friendAvatarThumbnail(from: data) {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
            } else if let url = profile?.googlePhoto {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    placeholder
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .overlay {
            Circle().strokeBorder(Color.flyMeHairline, lineWidth: 0.8)
        }
        .accessibilityHidden(true)
    }

    private var placeholder: some View {
        Image(systemName: "person.crop.circle.fill")
            .resizable()
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.secondary)
    }
}

private func friendAvatarThumbnail(from data: Data) -> CGImage? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    return CGImageSourceCreateThumbnailAtIndex(source, 0, [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: 192
    ] as CFDictionary)
}

private func friendMessage(_ error: any Error, fallback: String) -> String {
    let domain = (FriendsError.signedOut as NSError).domain
    let result = error as NSError
    if result.domain == domain, let known = FriendsError(rawValue: result.code) {
        return known.localizedDescription
    }
    return fallback
}
