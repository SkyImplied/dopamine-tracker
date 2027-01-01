import GoogleSignInSwift
import SwiftUI

struct CloudAccountSettingsLink: View {
    @Environment(CloudAccount.self) private var cloud

    var body: some View {
        NavigationLink {
            CloudAccountSettings()
        } label: {
            GlassCard(tint: cloud.isSignedIn ? .flyMeMint : .flyMeAccent, padding: 14, cornerRadius: FlyMeRadius.lg) {
                HStack(spacing: 12) {
                    ModuleIconBadge(
                        symbol: cloud.isSignedIn ? "icloud.fill" : "person.crop.circle.fill",
                        tint: cloud.isSignedIn ? .flyMeMint : .flyMeAccent,
                        size: 36,
                        cornerRadius: 11
                    )
                    VStack(alignment: .leading, spacing: 1) {
                        Text("云同步")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        if cloud.isSignedIn, let email = cloud.email {
                            Text(email)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    StatusPill(
                        text: accountStatus,
                        tint: cloud.isSignedIn ? .flyMeMint : .secondary
                    )
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .buttonStyle(FlyMeCardButtonStyle())
    }

    private var accountStatus: String {
        if !cloud.isConfigured { return "未配置" }
        return cloud.isSignedIn ? "已同步" : "未登录"
    }
}

private struct CloudAccountSettings: View {
    @Environment(CloudAccount.self) private var cloud
    @Environment(CheckInStore.self) private var store
    @State private var sheet: AccountSheet?
    @State private var confirmingSignOut = false
    @State private var importedCount: Int?

    var body: some View {
        ZStack {
            AuroraBackground(accent: cloud.isSignedIn ? .mint : .flyMeAccent)

            ScrollView {
                VStack(spacing: 14) {
                    if !cloud.isConfigured {
                        GlassCard(padding: 26, cornerRadius: 24) {
                            VStack(spacing: 12) {
                                ModuleIconBadge(symbol: "icloud.slash", tint: .secondary, size: 48, cornerRadius: 16)
                                Text("未配置 Firebase")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    } else if cloud.isSignedIn {
                        accountModule
                        syncModule
                        recordsModule
                    } else {
                        GlassCard(tint: .flyMeAccent, padding: 24, cornerRadius: 26) {
                            VStack(spacing: 16) {
                                ModuleIconBadge(symbol: "icloud.fill", tint: .flyMeAccent, size: 52, cornerRadius: 16)
                                Text("多设备同步")
                                    .font(.headline)
                                PageAction(title: "登录账号", symbol: "person.crop.circle", prominent: true) {
                                    sheet = .signIn
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 60)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("云同步")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            if cloud.isSignedIn {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(role: .destructive) {
                            confirmingSignOut = true
                        } label: {
                            Label("退出登录", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel("账号操作")
                }
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .signIn:
                CloudSignInSheet()
                    .presentationDetents([.medium, .large])
            case .importRecords(let snapshot):
                LocalRecordImportSheet(snapshot: snapshot) { importedCount = $0 }
                    .presentationDetents([.medium, .large])
            }
        }
        .alert("退出登录？", isPresented: $confirmingSignOut) {
            Button("退出", role: .destructive) { cloud.signOut() }
            Button("取消", role: .cancel) {}
        } message: {
            Text(pendingCount > 0 ? "待同步记录留在本机" : "退出后显示本机记录")
        }
        .onChange(of: store.activeCloudKey) {
            if case .some(.importRecords) = sheet { sheet = nil }
            importedCount = nil
            confirmingSignOut = false
        }
    }

    private var accountModule: some View {
        GlassCard(tint: .mint, padding: 16, cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    ModuleIconBadge(symbol: "person.crop.circle.fill", tint: .mint, size: 40, cornerRadius: 13)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Google")
                            .font(.subheadline.weight(.semibold))
                        if let email = cloud.email {
                            Text(email)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                    Spacer()
                }
                if let message = cloud.accountMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var syncModule: some View {
        GlassCard(padding: 16, cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 12) {
                ModuleHeader("状态", symbol: "icloud.fill", tint: .cyan) {
                    if cloud.isRefreshing {
                        ProgressView().controlSize(.small)
                    } else {
                        StatusPill(text: syncStatus, tint: cloud.syncError == nil ? .mint : .orange)
                    }
                }

                HStack(spacing: 10) {
                    if pendingCount > 0 {
                        BentoTile(value: "\(pendingCount)", label: "待同步", symbol: "arrow.triangle.2.circlepath", tint: .orange, compact: true)
                    }
                    if let date = store.lastCloudSyncDate {
                        BentoTile(
                            value: date.formatted(.dateTime.month().day().hour().minute()),
                            label: "上次同步",
                            symbol: "clock.fill",
                            tint: .cyan,
                            compact: true
                        )
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                PageAction(
                    title: cloud.syncError == nil ? "立即同步" : "重试",
                    symbol: "arrow.clockwise",
                    prominent: true,
                    accent: .flyMeMint
                ) {
                    cloud.syncNow()
                }
                .disabled(cloud.isRefreshing)

                if let error = cloud.syncError {
                    Text(error).font(.caption).foregroundStyle(.orange)
                }
                if cloud.oversizedCount > 0 {
                    Text("\(cloud.oversizedCount) 条超限未上传")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var recordsModule: some View {
        GlassCard(padding: 14, cornerRadius: 22) {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    guard let accountKey = store.activeCloudKey else { return }
                    sheet = .importRecords(LocalRecordImport(
                        accountKey: accountKey,
                        email: cloud.email,
                        entries: store.localEntries
                    ))
                } label: {
                    HStack(spacing: 12) {
                        ModuleIconBadge(symbol: "tray.and.arrow.up.fill", tint: .flyMeAccent, size: 34, cornerRadius: 11)
                        Text("导入本机记录")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Spacer()
                        StatusPill(text: "\(store.localEntries.count)", tint: .flyMeAccent)
                    }
                }
                .buttonStyle(.plain)
                .disabled(store.localEntries.isEmpty)

                if let importedCount {
                    Text(importedCount == 0 ? "无新增" : "已导入 \(importedCount) 条")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var pendingCount: Int { store.pendingCloudChanges.count }

    private var syncStatus: String {
        if cloud.syncError != nil { return "异常" }
        if !cloud.isServerCurrent { return "连接中" }
        return pendingCount == 0 ? "已同步" : "待同步"
    }

    private enum AccountSheet: Identifiable {
        case signIn
        case importRecords(LocalRecordImport)

        var id: String {
            switch self {
            case .signIn: "signIn"
            case .importRecords: "importRecords"
            }
        }
    }
}

struct CloudSignInSheet: View {
    @Environment(CloudAccount.self) private var cloud
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var accessKey = ""
    @State private var showAccessKey = false
    @State private var accessKeyError: String?
    @FocusState private var isKeyFocused: Bool

    private var needsAccessKey: Bool {
        cloud.requiresAccessKey && !cloud.isAccessKeyVerified
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground(accent: .flyMeAccent)

                VStack(spacing: 20) {
                    Spacer()

                    if needsAccessKey {
                        accessKeyGate
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    } else {
                        googleSignInContent
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }

                    Spacer()
                }
                .padding(24)
                .animation(.snappy(duration: 0.25), value: needsAccessKey)
            }
            .navigationTitle(needsAccessKey ? "访问验证" : "登录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", role: .cancel) { dismiss() }
                        .disabled(cloud.isSigningIn)
                }
            }
        }
        .interactiveDismissDisabled(cloud.isSigningIn)
        .onChange(of: cloud.isSignedIn) { _, isSignedIn in
            if isSignedIn { dismiss() }
        }
    }

    private var accessKeyGate: some View {
        GlassCard(tint: .flyMeAccent, padding: 20, cornerRadius: FlyMeRadius.xl) {
            VStack(spacing: 16) {
                ModuleIconBadge(symbol: "key.fill", tint: .flyMeAccent, size: 56, cornerRadius: 18)

                VStack(spacing: 6) {
                    Text("输入访问密钥")
                        .font(.title3.weight(.bold))
                    Text("验证通过后即可使用 Google 登录、云同步与好友功能")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 8) {
                    Group {
                        if showAccessKey {
                            TextField("请输入访问密钥", text: $accessKey)
                        } else {
                            SecureField("请输入访问密钥", text: $accessKey)
                        }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($isKeyFocused)
                    .onSubmit { verifyAccessKey() }
                    .onChange(of: accessKey) {
                        if accessKeyError != nil { accessKeyError = nil }
                    }

                    Button {
                        showAccessKey.toggle()
                    } label: {
                        Image(systemName: showAccessKey ? "eye.slash" : "eye")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showAccessKey ? "隐藏密钥" : "显示密钥")
                }
                .padding(12)
                .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                if let accessKeyError {
                    StatusPill(text: accessKeyError, symbol: "exclamationmark.triangle.fill", tint: .orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                PageAction(title: "验证并继续", symbol: "checkmark.shield.fill", prominent: true) {
                    verifyAccessKey()
                }
                .disabled(accessKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var googleSignInContent: some View {
        VStack(spacing: 20) {
            ModuleIconBadge(symbol: "icloud.fill", tint: .flyMeAccent, size: 64, cornerRadius: 20)
            Text("云端同步")
                .font(.title2.weight(.bold))

            if cloud.requiresAccessKey {
                StatusPill(text: "密钥已验证", symbol: "checkmark.seal.fill", tint: .flyMeMint)
            }

            GoogleSignInButton(scheme: colorScheme == .dark ? .dark : .light, style: .wide) {
                Task { await cloud.signIn() }
            }
            .frame(maxWidth: 260)
            .disabled(cloud.isSigningIn)

            if cloud.isSigningIn { ProgressView() }
            if let message = cloud.accountMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func verifyAccessKey() {
        isKeyFocused = false
        if cloud.verifyAccessKey(accessKey) {
            accessKey = ""
            accessKeyError = nil
        } else {
            accessKeyError = "密钥不正确，请重新输入"
        }
    }
}

private struct LocalRecordImport {
    let accountKey: String
    let email: String?
    let entries: [CheckIn]
}

private struct LocalRecordImportSheet: View {
    @Environment(CheckInStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let snapshot: LocalRecordImport
    let onImported: (Int) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("本机记录") { Text("\(snapshot.entries.count) 条") }
                    LabeledContent("目标账号") { Text(snapshot.email ?? "Google") }
                }
            }
            .navigationTitle("导入记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("导入") {
                        guard store.activeCloudKey == snapshot.accountKey else { return }
                        onImported(store.restoreBackup(snapshot.entries))
                        dismiss()
                    }
                    .disabled(store.activeCloudKey != snapshot.accountKey)
                }
            }
        }
    }
}
