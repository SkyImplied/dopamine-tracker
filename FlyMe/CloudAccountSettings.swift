import GoogleSignInSwift
import SwiftUI

struct CloudAccountSettingsLink: View {
    @Environment(CloudAccount.self) private var cloud

    var body: some View {
        NavigationLink {
            CloudAccountSettings()
        } label: {
            GlassCard {
                HStack(spacing: 10) {
                    Label("账号与云同步", systemImage: "person.crop.circle")
                        .font(.headline)
                    Spacer()
                    Text(accountStatus)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .buttonStyle(.plain)
    }

    private var accountStatus: LocalizedStringKey {
        if !cloud.isConfigured { return "未配置" }
        return cloud.isSignedIn ? "已登录" : "未登录"
    }
}

private struct CloudAccountSettings: View {
    @Environment(CloudAccount.self) private var cloud
    @Environment(CheckInStore.self) private var store
    @State private var sheet: AccountSheet?
    @State private var confirmingSignOut = false
    @State private var importedCount: Int?

    var body: some View {
        Form {
            if !cloud.isConfigured {
                ContentUnavailableView(
                    "云同步暂不可用",
                    systemImage: "icloud.slash",
                    description: Text("当前安装包尚未配置 Firebase。")
                )
            } else if cloud.isSignedIn {
                accountSection
                syncSection
                recordsSection
            } else {
                Section {
                    Button {
                        sheet = .signIn
                    } label: {
                        Label("登录账号", systemImage: "person.crop.circle")
                    }
                }
            }
        }
        .navigationTitle("账号与云同步")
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
            Button("退出登录", role: .destructive) { cloud.signOut() }
            Button("取消", role: .cancel) {}
        } message: {
            if pendingCount > 0 {
                Text("待同步记录留在本机。重新登录同一账号后继续同步。")
            } else {
                Text("退出后将显示本机记录。")
            }
        }
        .onChange(of: store.activeCloudKey) {
            if case .some(.importRecords) = sheet { sheet = nil }
            importedCount = nil
            confirmingSignOut = false
        }
    }

    private var accountSection: some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Google 账号")
                        .font(.headline)
                    if let email = cloud.email {
                        Text(email)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            } icon: {
                Image(systemName: "person.crop.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
            }
        } footer: {
            if let message = cloud.accountMessage { Text(message) }
        }
    }

    private var syncSection: some View {
        Section {
            LabeledContent("状态") {
                if cloud.isRefreshing {
                    ProgressView("正在连接")
                        .controlSize(.small)
                } else {
                    Text(syncStatus)
                }
            }

            if pendingCount > 0 {
                LabeledContent("待同步变更") { Text("\(pendingCount) 条") }
            }

            if let date = store.lastCloudSyncDate {
                LabeledContent("上次完成同步") {
                    Text(date, format: .dateTime.year().month().day().hour().minute())
                }
            }

            Button {
                cloud.syncNow()
            } label: {
                Label(cloud.syncError == nil ? "立即同步" : "重试同步", systemImage: "arrow.clockwise")
            }
            .disabled(cloud.isRefreshing)
        } header: {
            Text("云同步")
        } footer: {
            if cloud.syncError != nil || cloud.oversizedCount > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    if let error = cloud.syncError { Text(error) }
                    if cloud.oversizedCount > 0 {
                        Text("\(cloud.oversizedCount) 条记录超过上传大小限制，已留在本机。")
                    }
                }
            }
        }
    }

    private var recordsSection: some View {
        Section {
            Button {
                guard let accountKey = store.activeCloudKey else { return }
                sheet = .importRecords(LocalRecordImport(
                    accountKey: accountKey,
                    email: cloud.email,
                    entries: store.localEntries
                ))
            } label: {
                HStack {
                    Label("导入未登录时的记录", systemImage: "tray.and.arrow.up")
                    Spacer()
                    Text("\(store.localEntries.count) 条")
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(store.localEntries.isEmpty)
        } header: {
            Text("记录管理")
        } footer: {
            if let importedCount {
                Text(importedCount == 0 ? "没有新增记录。" : "已导入 \(importedCount) 条记录。")
            }
        }
    }

    private var pendingCount: Int { store.pendingCloudChanges.count }

    private var syncStatus: LocalizedStringKey {
        if cloud.syncError != nil { return "同步暂不可用" }
        if !cloud.isServerCurrent { return "等待连接云端" }
        return pendingCount == 0 ? "已与云端同步" : "等待同步"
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

    var body: some View {
        NavigationStack {
            ScrollView {
                ContentUnavailableView {
                    Label("在多台设备同步记录", systemImage: "icloud")
                } description: {
                    Text("打卡分类、时间和备注会保存到 Firebase。")
                } actions: {
                    GoogleSignInButton(scheme: .dark, style: .wide) {
                        Task { await cloud.signIn() }
                    }
                    .disabled(cloud.isSigningIn)

                    if cloud.isSigningIn { ProgressView("正在登录…") }
                    if let message = cloud.accountMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("登录账号")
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
                    LabeledContent("同步到") { Text(snapshot.email ?? "当前 Google 账号") }
                } footer: {
                    Text("分类、时间和备注会复制到此账号。本机记录仍会保留。")
                }
            }
            .navigationTitle("导入本机记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("导入并同步") {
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
