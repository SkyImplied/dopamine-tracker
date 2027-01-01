import CryptoKit
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import GoogleSignIn
import Observation
import UIKit

@MainActor
@Observable
final class CloudAccount {
    private(set) var isConfigured = false
    private(set) var isSigningIn = false
    private(set) var isSignedIn = false
    private(set) var requiresAccessKey = false
    private(set) var isAccessKeyVerified = false
    private(set) var email: String?
    private(set) var friendIdentity: FriendIdentity?
    private(set) var accountMessage: String?
    private(set) var syncError: String?
    private(set) var oversizedCount = 0
    private(set) var isServerCurrent = false
    private(set) var isRefreshing = false

    @ObservationIgnored private let store: CheckInStore
    @ObservationIgnored private var auth: Auth?
    @ObservationIgnored private var authListener: AuthStateDidChangeListenerHandle?
    @ObservationIgnored private var firestore: Firestore?
    @ObservationIgnored private var records: CollectionReference?
    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private var listenerID = UUID()
    @ObservationIgnored private var uploadTask: Task<Void, Never>?
    @ObservationIgnored private var refreshTimeout: Task<Void, Never>?
    @ObservationIgnored private var projectID = ""
    @ObservationIgnored private var accessKeyHash: String?

    private static let accessKeySalt = "flyme.login.access.v1:"
    private static let verifiedAccessKeyDefaultsKey = "cloud.loginAccessKeyVerifiedHash"

    init(store: CheckInStore) {
        self.store = store
    }

    func start() {
        let bundle = Bundle.main
        guard auth == nil,
              let values = bundle.object(forInfoDictionaryKey: "FlyMeFirebase") as? [String: String],
              values["BUNDLE_ID"] == bundle.bundleIdentifier,
              let apiKey = values["API_KEY"], !apiKey.isEmpty,
              let appID = values["GOOGLE_APP_ID"], !appID.isEmpty,
              let projectID = values["PROJECT_ID"], !projectID.isEmpty,
              let senderID = values["GCM_SENDER_ID"], !senderID.isEmpty,
              let clientID = values["CLIENT_ID"], !clientID.isEmpty else { return }

        if FirebaseApp.app() == nil {
            let options = FirebaseOptions(googleAppID: appID, gcmSenderID: senderID)
            options.apiKey = apiKey
            options.projectID = projectID
            options.clientID = clientID
            FirebaseApp.configure(options: options)
        }

        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        let database = Firestore.firestore()
        let settings = database.settings
        settings.cacheSettings = MemoryCacheSettings()
        settings.dispatchQueue = .main
        database.settings = settings
        firestore = database
        self.projectID = projectID

        let auth = Auth.auth()
        self.auth = auth
        configureAccessKey(from: values["LOGIN_ACCESS_KEY_HASH"])
        isConfigured = true
        applySession(auth.currentUser)
        authListener = auth.addStateDidChangeListener { [weak self] _, user in
            MainActor.assumeIsolated { self?.applySession(user) }
        }
    }

    func handleURL(_ url: URL) {
        guard isConfigured else { return }
        _ = GIDSignIn.sharedInstance.handle(url)
    }

    @discardableResult
    func verifyAccessKey(_ rawInput: String) -> Bool {
        guard let expected = accessKeyHash else {
            isAccessKeyVerified = true
            return true
        }
        let candidate = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty else { return false }
        let digest = Self.hashAccessKey(candidate)
        guard Self.constantTimeEquals(digest, expected) else { return false }
        UserDefaults.standard.set(expected, forKey: Self.verifiedAccessKeyDefaultsKey)
        isAccessKeyVerified = true
        accountMessage = nil
        return true
    }

    func signIn() async {
        guard let auth, !isSignedIn, !isSigningIn else { return }
        guard !requiresAccessKey || isAccessKeyVerified else {
            accountMessage = "请先验证访问密钥。"
            return
        }
        guard let presenter = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })?
            .keyWindow?.rootViewController else {
            accountMessage = "无法打开 Google 登录，请返回设置后重试。"
            return
        }
        var currentPresenter = presenter
        while let presented = currentPresenter.presentedViewController {
            currentPresenter = presented
        }

        accountMessage = nil
        isSigningIn = true
        defer { isSigningIn = false }
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: currentPresenter)
            guard let idToken = result.user.idToken?.tokenString else {
                accountMessage = "Google 未返回登录凭证，请重试。"
                return
            }
            let credential = GoogleAuthProvider.credential(
                withIDToken: idToken, accessToken: result.user.accessToken.tokenString
            )
            let session = try await auth.signIn(with: credential)
            applySession(session.user)
        } catch {
            GIDSignIn.sharedInstance.signOut()
            let failure = error as NSError
            if failure.domain != kGIDSignInErrorDomain || failure.code != GIDSignInError.canceled.rawValue {
                accountMessage = "Google 登录失败，请检查网络后重试。"
            }
        }
    }

    func signOut() {
        guard let auth else { return }
        do {
            try auth.signOut()
            GIDSignIn.sharedInstance.signOut()
            if requiresAccessKey {
                UserDefaults.standard.removeObject(forKey: Self.verifiedAccessKeyDefaultsKey)
                isAccessKeyVerified = false
            }
            applySession(nil)
        } catch {
            accountMessage = "退出登录失败，请重试。"
        }
    }

    private func configureAccessKey(from rawHash: String?) {
        let normalized = (rawHash ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard normalized.count == 64, normalized.allSatisfy(\.isHexDigit) else {
            accessKeyHash = nil
            requiresAccessKey = false
            isAccessKeyVerified = true
            return
        }
        accessKeyHash = normalized
        requiresAccessKey = true
        let saved = UserDefaults.standard.string(forKey: Self.verifiedAccessKeyDefaultsKey)?.lowercased()
        isAccessKeyVerified = saved.map { Self.constantTimeEquals($0, normalized) } ?? false
    }

    private static func hashAccessKey(_ key: String) -> String {
        SHA256.hash(data: Data("\(accessKeySalt)\(key)".utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    private static func constantTimeEquals(_ lhs: String, _ rhs: String) -> Bool {
        let left = Array(lhs.utf8)
        let right = Array(rhs.utf8)
        guard left.count == right.count else { return false }
        var diff: UInt8 = 0
        for (a, b) in zip(left, right) {
            diff |= a ^ b
        }
        return diff == 0
    }

    func resumeSync() {
        if listener == nil { listenForRecords() }
        sendPendingChanges()
    }

    func syncNow() {
        guard isSignedIn, !isRefreshing else { return }
        isRefreshing = true
        listener?.remove()
        listener = nil
        syncError = nil
        isServerCurrent = false

        refreshTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled, let self else { return }
            self.finishRefresh()
            self.syncError = "暂时无法连接云端。恢复连接后会自动同步。"
        }
        resumeSync()
    }

    func sendPendingChanges() {
        guard !store.pendingCloudChanges.isEmpty else {
            oversizedCount = 0
            return
        }
        guard uploadTask == nil, isServerCurrent,
              let records, let accountKey = store.activeCloudKey else { return }

        uploadTask = Task { [weak self] in
            await self?.uploadPendingRecords(to: records, accountKey: accountKey)
        }
    }

    private func applySession(_ user: User?) {
        let accountKey = user.map { user in
            SHA256.hash(data: Data("\(projectID):\(user.uid)".utf8))
                .map { String(format: "%02x", $0) }.joined()
        }
        guard accountKey != store.activeCloudKey else { return }

        uploadTask?.cancel()
        uploadTask = nil
        finishRefresh()
        listener?.remove()
        listener = nil
        listenerID = UUID()
        isServerCurrent = false
        syncError = nil
        oversizedCount = 0
        accountMessage = nil

        store.useCloudAccount(accountKey)
        email = user?.email
        friendIdentity = user.flatMap { user in
            guard user.isEmailVerified, let google = user.providerData.first(where: { $0.providerID == "google.com" }) else {
                return nil
            }
            return FriendIdentity(uid: user.uid, email: user.email, name: google.displayName ?? user.displayName,
                                  photoURL: google.photoURL ?? user.photoURL)
        }
        isSignedIn = user != nil
        records = firestore.flatMap { database in
            user.map { database.collection("users").document($0.uid).collection("checkins") }
        }
        listenForRecords()
    }

    private func listenForRecords() {
        guard let records, let accountKey = store.activeCloudKey else { return }
        let id = UUID()
        listenerID = id
        listener = records.addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self, self.listenerID == id else { return }
                self.receive(snapshot, error: error, accountKey: accountKey)
            }
        }
    }

    private func receive(_ snapshot: QuerySnapshot?, error: (any Error)?, accountKey: String) {
        if error != nil {
            finishRefresh()
            listener = nil
            isServerCurrent = false
            syncError = "无法读取云端记录，请检查网络和 Firebase 访问规则后重试。"
            return
        }
        guard let snapshot else { return }
        guard !snapshot.metadata.isFromCache, !snapshot.metadata.hasPendingWrites else {
            isServerCurrent = false
            return
        }
        finishRefresh()

        do {
            var changes: [UUID: CloudCheckInChange] = [:]
            for document in snapshot.documents {
                guard let id = UUID(uuidString: document.documentID), document.documentID == id.uuidString else {
                    throw CloudRecordError.invalidRecord
                }
                changes[id] = try CloudRecord.decode(document.data(), id: id)
            }
            store.applyCloudRecords(changes, accountKey: accountKey)
            isServerCurrent = true
            syncError = nil
            sendPendingChanges()
        } catch {
            isServerCurrent = false
            syncError = "云端有无法识别的记录。已保留本机数据。"
        }
    }

    private func finishRefresh() {
        refreshTimeout?.cancel()
        refreshTimeout = nil
        isRefreshing = false
    }

    private func uploadPendingRecords(to records: CollectionReference, accountKey: String) async {
        defer {
            if !Task.isCancelled { uploadTask = nil }
        }

        while !Task.isCancelled, isServerCurrent, store.activeCloudKey == accountKey {
            let pending = store.pendingCloudChanges
            let uploads = pending.compactMap { CloudRecord(id: $0.key, change: $0.value) }
            oversizedCount = pending.count - uploads.count
            guard !uploads.isEmpty else { return }

            do {
                // Bound both transaction size and record count when importing old backups.
                var batch: [CloudRecord] = []
                var size = 0
                for upload in uploads {
                    guard !Task.isCancelled, isServerCurrent else { return }
                    if batch.count == 50 || size + upload.size > 4_000_000 {
                        try await uploadBatch(batch, to: records)
                        batch.removeAll(keepingCapacity: true)
                        size = 0
                    }
                    batch.append(upload)
                    size += upload.size
                }
                guard !Task.isCancelled, isServerCurrent else { return }
                try await uploadBatch(batch, to: records)
                guard !Task.isCancelled else { return }
                if store.pendingCloudChanges.isEmpty { return }
                // The listener acknowledges the committed values. Retry if it has not caught up.
                try await Task.sleep(for: .seconds(5))
            } catch {
                guard !Task.isCancelled else { return }
                syncError = "暂时无法上传，记录已保存在本机，将自动重试。"
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    private func uploadBatch(_ batch: [CloudRecord], to records: CollectionReference) async throws {
        guard let firestore else { return }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            firestore.runTransaction({ @Sendable transaction, errorPointer in
                do {
                    let updates = try batch.compactMap { record -> (DocumentReference, [String: Any])? in
                        let reference = records.document(record.id.uuidString)
                        let snapshot = try transaction.getDocument(reference)
                        let current = try snapshot.data().map { try CloudRecord.decode($0, id: record.id) }
                        guard current != .delete else { return nil }
                        if case .save(let stored) = current, case .save(let pending) = record.change {
                            let merged = stored.mergingImport(pending)
                            guard merged != stored else { return nil }
                            guard let update = CloudRecord(id: record.id, change: .save(merged)) else {
                                throw CloudRecordError.invalidRecord
                            }
                            return (reference, update.fields)
                        }
                        return (reference, record.fields)
                    }
                    for (reference, data) in updates {
                        transaction.setData(data, forDocument: reference)
                    }
                    return nil
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }, completion: { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            })
        }
    }
}

private enum CloudRecordError: Error {
    case invalidRecord
}

private struct CloudRecord: Sendable {
    let id: UUID
    let change: CloudCheckInChange
    let payload: Data?

    init?(id: UUID, change: CloudCheckInChange) {
        self.id = id
        self.change = change
        switch change {
        case .delete:
            payload = nil
        case .save(let entry):
            guard let encoded = try? JSONEncoder().encode(entry), encoded.count <= 900_000 else { return nil }
            payload = encoded
        }
    }

    var size: Int { (payload?.count ?? 0) + 256 }

    var fields: [String: Any] {
        if let payload { return ["deleted": false, "entry": payload] }
        return ["deleted": true]
    }

    static func decode(_ data: [String: Any], id: UUID) throws -> CloudCheckInChange {
        if data["deleted"] as? Bool == true { return .delete }
        guard data["deleted"] as? Bool == false, let payload = data["entry"] as? Data,
              let entry = try? JSONDecoder().decode(CheckIn.self, from: payload),
              entry.id == id else { throw CloudRecordError.invalidRecord }
        return .save(entry)
    }
}
