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

    var body: some View {
        NavigationStack {
            Group {
                if let identity = cloud.friendIdentity {
                    if friends.identity == identity {
                        friendList(identity)
                    } else {
                        ProgressView("正在加载好友…")
                    }
                } else if cloud.isSignedIn {
                    ContentUnavailableView(
                        "好友暂不可用", systemImage: "person.2.slash",
                        description: Text("好友功能需要已验证邮箱的 Google 账号。")
                    )
                } else if cloud.isConfigured {
                    ContentUnavailableView {
                        Label("好友", systemImage: "person.2")
                    } description: {
                        EmptyView()
                    } actions: {
                        Button("登录账号") { sheet = .signIn }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    ContentUnavailableView(
                        "好友暂不可用", systemImage: "icloud.slash",
                        description: Text("当前安装包尚未配置 Firebase。")
                    )
                }
            }
            .navigationTitle("好友")
            .toolbar {
                if friends.profile != nil, let identity = cloud.friendIdentity, friends.identity == identity {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("添加好友", systemImage: "person.badge.plus") { sheet = .invite }
                    }
                }
            }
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
            .alert("好友操作", isPresented: showingActionMessage) {
                Button("好", role: .cancel) {}
            } message: {
                if let actionMessage { Text(actionMessage) }
            }
            .confirmationDialog("好友操作", isPresented: showingRemoval, titleVisibility: .visible, presenting: removal) { row in
                Button(removalTitle(row), role: .destructive) { change(row, accept: false) }
                Button("取消", role: .cancel) {}
            } message: { row in
                if row.connection.status == .accepted {
                    Text("移除 \(row.name) 后，彼此的榜单数据将隐藏。")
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

    private func friendList(_ identity: FriendIdentity) -> some View {
        let profile = friends.profile ?? identity.defaultProfile
        let accepted = friends.rows.filter { $0.connection.status == .accepted }
        let pending = friends.rows.filter { $0.connection.status == .pending }

        return List {
            Section {
                Button {
                    sheet = .profile(identity, friends.profile)
                } label: {
                    HStack(spacing: 12) {
                        FriendAvatar(profile: profile, size: 46)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(profile.name)
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text(friends.profile == nil ? "设置好友资料" : "编辑好友资料")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                }
                .disabled(!friends.profileLoaded || friends.profileError != nil)
            } footer: {
                if let error = friends.profileError { Text(error) }
            }

            Section {
                ForEach(FriendsBoard.allCases) { board in
                    NavigationLink {
                        FriendsLeaderboard(board: board)
                    } label: {
                        Label(board.title, systemImage: board.symbol)
                    }
                }
            }

            if !pending.isEmpty {
                Section("好友申请") {
                    ForEach(pending) { row in
                        friendRow(row, isIncoming: row.connection.recipient == identity.uid)
                    }
                }
            }

            Section("我的好友") {
                if friends.isLoading && accepted.isEmpty {
                    ProgressView("正在加载好友…")
                } else if let error = friends.listError {
                    Label(error, systemImage: "exclamationmark.icloud")
                        .foregroundStyle(.secondary)
                } else if accepted.isEmpty {
                    Text(friends.profile == nil ? "保存好友资料后可以发送好友申请。" : "添加好友后，他们会出现在这里。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(accepted) { row in
                        friendRow(row, isIncoming: false)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable { await friends.refresh() }
    }

    private func friendRow(_ row: FriendRow, isIncoming: Bool) -> some View {
        HStack(spacing: 12) {
            FriendAvatar(profile: row.profile, size: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(row.name)
                if row.connection.status == .pending {
                    Text(isIncoming ? "请求添加你为好友" : "等待对方确认")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Menu {
                if isIncoming {
                    Button("接受申请", systemImage: "person.badge.checkmark") { change(row, accept: true) }
                }
                Button(role: .destructive) {
                    removal = row
                } label: {
                    Label(removalTitle(row), systemImage: "xmark.circle")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("管理 \(row.name) 的好友关系")
            .disabled(changingConnection != nil)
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
                actionMessage = friendMessage(error, fallback: "暂时无法更新好友关系，请稍后重试。")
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
    var title: String { self == .discipline ? "自律指数排行榜" : "起飞指数榜" }
    var symbol: String { self == .discipline ? "trophy" : "airplane" }
    var unit: String { self == .discipline ? "分" : "次" }
    var lastRecordLabel: String { self == .discipline ? "上次打卡" : "上次起飞" }
    var emptyTime: String { self == .discipline ? "暂无打卡" : "暂无起飞记录" }
}

private struct FriendsLeaderboard: View {
    @Environment(FriendsStore.self) private var friends
    @Environment(CloudAccount.self) private var cloud
    @Environment(CheckInStore.self) private var checkIns
    @State private var changingSharing = false
    @State private var sharingError: String?
    let board: FriendsBoard

    var body: some View {
        List {
            if let identity = cloud.friendIdentity, friends.identity == identity {
                switch board {
                case .discipline:
                    disciplineSharingStatus
                case .takeoffs:
                    takeoffSharingSection
                }
                rankingSection(for: identity.uid)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(board.title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: friends.identity?.uid) { await friends.refresh() }
        .refreshable { await friends.refresh() }
    }

    @ViewBuilder
    private var disciplineSharingStatus: some View {
        if friends.profile?.sharesScore != true {
            Section {
                Label("在好友资料中开启上榜", systemImage: "eye")
                    .foregroundStyle(.secondary)
            }
        } else if friends.ownScore == nil {
            Section {
                Label("指数待同步", systemImage: "icloud")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var takeoffSharingSection: some View {
        Section {
            Toggle("参与起飞榜", isOn: Binding(
                get: { friends.sharesTakeoffs },
                set: changeTakeoffSharing
            ))
            .disabled(changingSharing || !friends.takeoffSettingsLoaded
                      || (friends.profile == nil && !friends.sharesTakeoffs))

            if changingSharing {
                ProgressView("正在更新分享设置…")
            } else if let message = sharingError ?? friends.takeoffError {
                Text(message).foregroundStyle(.secondary)
            } else if friends.profileLoaded && friends.profile == nil {
                Text("先保存好友资料。").foregroundStyle(.secondary)
            } else if friends.sharesTakeoffs && friends.ownTakeoff?.value.monthStart != checkIns.takeoffLeaderboardMonth.start {
                Label("本月成绩待同步", systemImage: "icloud")
                    .foregroundStyle(.secondary)
            }
        } header: {
            let month = checkIns.takeoffLeaderboardMonth.start
            Text(month.formatted(takeoffDateFormat(.dateTime.year().month(.wide))))
        } footer: {
            Text("本月次数和上次起飞时间仅向好友显示。")
        }
    }

    @ViewBuilder
    private func rankingSection(for uid: String) -> some View {
        if let error = friends.listError {
            Text(error).foregroundStyle(.secondary)
        } else {
            let rows = ranking(for: uid)
            Section {
                if rows.isEmpty {
                    if friends.isLoading {
                        ProgressView("正在加载排行榜…")
                    } else {
                        ContentUnavailableView("暂无上榜好友", systemImage: board.symbol)
                    }
                } else {
                    ForEach(rows) { row in
                        rankingRow(row, uid: uid)
                    }
                }
            } footer: {
                Text(board == .discipline
                     ? "按最新自律指数排名，同分并列。"
                     : "按北京时间统计，次数相同并列。")
            }
        }
    }

    private func rankingRow(_ row: RankingRow, uid: String) -> some View {
        HStack(spacing: 10) {
            Text(row.rank.formatted())
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityLabel("第 \(row.rank) 名")
            FriendAvatar(profile: row.profile, size: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(row.name + (row.id == uid ? "（你）" : ""))
                    .font(.headline)
                Text(row.lastRecordAt.map { "\(board.lastRecordLabel) \($0.formatted(recordDateFormat))" } ?? board.emptyTime)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(board == .discipline ? row.value.formatted() : "\(row.value.formatted()) 次")
                .font(.title3.monospacedDigit().weight(.semibold))
                .foregroundStyle(Color.flyMeAccent)
                .accessibilityLabel(board == .discipline ? "自律指数 \(row.value) 分" : "本月起飞 \(row.value) 次")
        }
        .accessibilityElement(children: .combine)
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
                sharingError = friendMessage(error, fallback: "暂时无法更新起飞榜分享设置，请重试。")
            }
        }
    }

    private var recordDateFormat: Date.FormatStyle {
        if board == .discipline { return Date.FormatStyle(date: .abbreviated, time: .shortened) }
        return takeoffDateFormat(.dateTime.year().month().day().hour().minute())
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
        var name: String { profile?.name ?? "FlyMe 用户" }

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
            Form {
                Section {
                    TextField("Google 账号邮箱", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .disabled(isSending || didSend)
                        .onSubmit { send() }
                } footer: {
                    Text("对方需开启邮箱查找。")
                }
                if isSending { ProgressView("正在发送…") }
                if let message { Text(message).foregroundStyle(.secondary) }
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
                        Button("发送申请") { send() }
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
                message = "好友申请已发送，等待对方确认。"
            } catch {
                message = friendMessage(error, fallback: "发送失败，请检查网络后重试。")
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
            Form {
                Section("好友资料") {
                    HStack(spacing: 16) {
                        FriendAvatar(profile: preview, size: 64)
                        PhotosPicker(selection: $photo, matching: .images) {
                            Label("更换头像", systemImage: "photo")
                        }
                    }
                    if isLoadingPhoto { ProgressView("正在处理头像…") }
                    if avatar != nil {
                        Button("恢复 Google 头像") {
                            photo = nil
                            avatar = nil
                        }
                    }
                    TextField("好友昵称", text: $name)
                        .textContentType(.nickname)
                    if name != identity.defaultProfile.name {
                        Button("恢复 Google 昵称") { name = identity.defaultProfile.name }
                    }
                }

                Section {
                    Toggle("允许通过 Google 邮箱找到我", isOn: $discoverable)
                        .disabled(identity.email == nil)
                } footer: {
                    Text("知道你完整邮箱的人可发好友申请。")
                }

                Section {
                    Toggle("参与好友排行榜", isOn: $sharesScore)
                } footer: {
                    Text("昵称、头像、指数和最近打卡时间仅向好友显示。")
                }

                if let message { Text(message).foregroundStyle(.secondary) }
            }
            .disabled(isSaving)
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
                message = "无法读取这张图片，请重新选择。"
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
                message = friendMessage(error, fallback: "保存失败，请检查网络后重试。")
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
