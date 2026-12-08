import CryptoKit
import FirebaseFirestore
import Foundation
import Observation

struct FriendIdentity: Equatable, Sendable {
    let uid: String
    let email: String?
    let name: String?
    let photoURL: URL?

    var defaultProfile: FriendProfile {
        FriendProfile(
            name: FriendProfile.normalizedName(name ?? "") ?? "FlyMe 用户",
            googlePhoto: FriendProfile.googlePhotoURL(photoURL?.absoluteString),
            avatar: nil,
            discoveryToken: nil,
            sharesScore: false
        )
    }
}

struct FriendProfile: Equatable, Sendable {
    var name: String
    var googlePhoto: URL?
    var avatar: Data?
    var discoveryToken: String?
    var sharesScore: Bool

    var isDiscoverable: Bool { discoveryToken != nil }

    static func normalizedName(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let shortened = String(trimmed.prefix(32))
        guard !shortened.isEmpty, shortened.utf8.count <= 128 else { return nil }
        return shortened
    }

    static func googlePhotoURL(_ value: String?) -> URL? {
        guard let value, value.utf8.count <= 1024, let url = URL(string: value), url.scheme == "https",
              let host = url.host(), host.split(separator: ".").count == 3,
              host.hasSuffix(".googleusercontent.com"), url.path.hasPrefix("/"),
              url.user == nil, url.password == nil, url.port == nil else { return nil }
        return url
    }

    init(name: String, googlePhoto: URL?, avatar: Data?, discoveryToken: String?, sharesScore: Bool) {
        self.name = name
        self.googlePhoto = googlePhoto
        self.avatar = avatar
        self.discoveryToken = discoveryToken
        self.sharesScore = sharesScore
    }

    init?(data: [String: Any]) {
        guard let name = data["name"] as? String, let sharesScore = data["sharesScore"] as? Bool else { return nil }
        self.init(
            name: name,
            googlePhoto: Self.googlePhotoURL(data["googlePhoto"] as? String),
            avatar: data["avatar"] as? Data,
            discoveryToken: data["discoveryToken"] as? String,
            sharesScore: sharesScore
        )
    }

    var fields: [String: Any] {
        [
            "name": name,
            "googlePhoto": googlePhoto?.absoluteString as Any? ?? NSNull(),
            "avatar": avatar as Any? ?? NSNull(),
            "discoveryToken": discoveryToken as Any? ?? NSNull(),
            "sharesScore": sharesScore
        ]
    }
}

struct FriendScoreValue: Equatable, Sendable {
    let points: Int
    let lastCheckInAt: Date?
}

struct FriendScore: Equatable, Sendable {
    let value: FriendScoreValue
    let updatedAt: Date

    init(value: FriendScoreValue, updatedAt: Date) {
        self.value = value
        self.updatedAt = updatedAt
    }

    init?(data: [String: Any]) {
        guard let points = data["points"] as? Int, let updatedAt = data["updatedAt"] as? Timestamp else { return nil }
        self.init(
            value: FriendScoreValue(points: points, lastCheckInAt: (data["lastCheckInAt"] as? Timestamp)?.dateValue()),
            updatedAt: updatedAt.dateValue()
        )
    }
}

struct FriendTakeoff: Equatable, Sendable {
    let value: FriendTakeoffValue
    let updatedAt: Date

    init?(data: [String: Any]) {
        guard let month = data["monthStart"] as? Timestamp, let count = data["count"] as? Int,
              count >= 0, let updatedAt = data["updatedAt"] as? Timestamp else { return nil }
        value = FriendTakeoffValue(
            monthStart: month.dateValue(),
            count: count,
            lastTakeoffAt: (data["lastTakeoffAt"] as? Timestamp)?.dateValue()
        )
        self.updatedAt = updatedAt.dateValue()
    }
}

struct FriendConnection: Identifiable, Sendable {
    enum Status: String, Sendable { case pending, accepted }

    let id: String
    let sender: String
    let recipient: String
    let status: Status
    let createdAt: Date

    init?(document: QueryDocumentSnapshot) {
        let data = document.data()
        guard let sender = data["sender"] as? String, let recipient = data["recipient"] as? String,
              let status = (data["status"] as? String).flatMap(Status.init(rawValue:)),
              let createdAt = data["createdAt"] as? Timestamp else { return nil }
        self.id = document.documentID
        self.sender = sender
        self.recipient = recipient
        self.status = status
        self.createdAt = createdAt.dateValue()
    }

    func otherMember(for uid: String) -> String { sender == uid ? recipient : sender }
}

struct FriendRow: Identifiable, Sendable {
    let connection: FriendConnection
    let profile: FriendProfile?
    let score: FriendScore?
    let takeoff: FriendTakeoff?

    var id: String { connection.id }
    var name: String { profile?.name ?? "FlyMe 用户" }
}

@MainActor
@Observable
final class FriendsStore {
    private(set) var identity: FriendIdentity?
    private(set) var profile: FriendProfile?
    private(set) var ownScore: FriendScore?
    private(set) var ownTakeoff: FriendTakeoff?
    private(set) var takeoffSettingsLoaded = false
    private(set) var takeoffError: String?
    private var takeoffParticipation: String?

    var sharesTakeoffs: Bool { takeoffParticipation != nil }
    private(set) var rows: [FriendRow] = []
    private(set) var profileLoaded = false
    private(set) var isLoading = false
    private(set) var profileError: String?
    private(set) var listError: String?

    @ObservationIgnored private var profileListener: ListenerRegistration?
    @ObservationIgnored private var connectionsListener: ListenerRegistration?
    @ObservationIgnored private var takeoffListener: ListenerRegistration?
    @ObservationIgnored private var takeoffTask: Task<Void, Never>?
    @ObservationIgnored private var desiredTakeoff: FriendTakeoffValue?
    @ObservationIgnored private var lastPublishedTakeoff: FriendTakeoffValue?
    @ObservationIgnored private var session = UUID()
    @ObservationIgnored private var listRequest = UUID()
    @ObservationIgnored private var scoreTask: Task<Void, Never>?
    @ObservationIgnored private var desiredScore: FriendScoreValue?
    @ObservationIgnored private var lastPublishedScore: FriendScoreValue?

    private var database: Firestore { Firestore.firestore() }

    func useIdentity(_ identity: FriendIdentity?) {
        guard self.identity != identity else { return }
        profileListener?.remove()
        connectionsListener?.remove()
        profileListener = nil
        connectionsListener = nil
        takeoffListener?.remove()
        takeoffListener = nil
        takeoffTask?.cancel()
        takeoffTask = nil
        scoreTask?.cancel()
        scoreTask = nil
        session = UUID()
        listRequest = UUID()
        self.identity = identity
        profile = nil
        rows = []
        ownScore = nil
        ownTakeoff = nil
        takeoffParticipation = nil
        takeoffSettingsLoaded = false
        takeoffError = nil
        desiredTakeoff = nil
        lastPublishedTakeoff = nil
        desiredScore = nil
        lastPublishedScore = nil
        profileLoaded = false
        isLoading = false
        profileError = nil
        listError = nil
        listenToProfile()
        listenToTakeoff()
    }

    func startBrowsing() {
        guard let identity else { return }
        if profileListener == nil { listenToProfile() }
        guard connectionsListener == nil else { return }
        let session = session
        let query = database.collection("friendConnections").whereField("members", arrayContains: identity.uid)
        connectionsListener = query.addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self, self.session == session else { return }
                if error != nil {
                    self.connectionsListener = nil
                    self.rows = []
                    self.listError = "暂时无法获取好友，请下拉重试。"
                    return
                }
                guard let snapshot, !snapshot.metadata.isFromCache, !snapshot.metadata.hasPendingWrites else { return }
                Task { await self.loadRows(snapshot.documents.compactMap(FriendConnection.init(document:))) }
            }
        }
    }

    func refresh() async {
        guard let identity else { return }
        if profileListener == nil { listenToProfile() }
        if takeoffListener == nil { listenToTakeoff() }
        startBrowsing()
        let session = session
        let request = UUID()
        listRequest = request
        isLoading = true
        defer {
            if listRequest == request { isLoading = false }
        }

        do {
            let snapshot = try await database.collection("friendConnections")
                .whereField("members", arrayContains: identity.uid)
                .getDocuments(source: .server)
            guard self.session == session, listRequest == request else { return }
            await loadRows(snapshot.documents.compactMap(FriendConnection.init(document:)))
            publishScoreIfNeeded()
            publishTakeoffIfNeeded()
        } catch {
            guard self.session == session, listRequest == request else { return }
            rows = []
            listError = "暂时无法获取好友，请下拉重试。"
        }
    }

    private func loadRows(_ connections: [FriendConnection]) async {
        guard let uid = identity?.uid else { return }
        let request = UUID()
        listRequest = request
        let current = Dictionary(uniqueKeysWithValues: connections.map { ($0.id, $0) })
        rows.removeAll { row in
            current[row.id]?.status != row.connection.status || current[row.id]?.createdAt != row.connection.createdAt
        }
        isLoading = true
        var next: [FriendRow] = []

        await withTaskGroup(of: FriendRow.self) { group in
            for connection in connections {
                let peer = connection.otherMember(for: uid)
                let profileRef = database.collection("friendProfiles").document(peer)
                let scoreRef = connection.status == .accepted
                    ? database.collection("friendScores").document(peer) : nil
                let takeoffRef = connection.status == .accepted
                    ? database.collection("friendTakeoffs").document(peer) : nil
                group.addTask {
                    async let profile = try? profileRef.getDocument(source: .server)
                    async let score = try? scoreRef?.getDocument(source: .server)
                    async let takeoff = try? takeoffRef?.getDocument(source: .server)
                    let (profileDocument, scoreDocument, takeoffDocument) = await (profile, score, takeoff)
                    return FriendRow(
                        connection: connection,
                        profile: profileDocument?.data().flatMap(FriendProfile.init(data:)),
                        score: scoreDocument?.data().flatMap(FriendScore.init(data:)),
                        takeoff: takeoffDocument?.data().flatMap(FriendTakeoff.init(data:))
                    )
                }
            }
            for await row in group { next.append(row) }
        }
        guard listRequest == request else { return }
        rows = next.sorted { $0.connection.createdAt > $1.connection.createdAt }
        listError = nil
        isLoading = false
    }

    func saveProfile(
        name: String, avatar: Data?, discoverable: Bool, sharesScore: Bool, original: FriendProfile?
    ) async throws {
        guard let identity else { throw FriendsError.signedOut }
        guard let name = FriendProfile.normalizedName(name) else { throw FriendsError.invalidName }
        let emailHash = identity.email.flatMap(Self.emailHash)
        if discoverable, emailHash == nil { throw FriendsError.invalidEmail }
        let updated = FriendProfile(
            name: name,
            googlePhoto: identity.defaultProfile.googlePhoto,
            avatar: avatar,
            discoveryToken: discoverable ? original?.discoveryToken ?? UUID().uuidString : nil,
            sharesScore: sharesScore
        )

        let profile = database.collection("friendProfiles").document(identity.uid)
        let score = database.collection("friendScores").document(identity.uid)
        let directory = emailHash.map { database.collection("friendDirectory").document($0) }
        try await transact { transaction in
            let latest = try transaction.getDocument(profile).data().flatMap(FriendProfile.init(data:))
            guard latest == original else { throw FriendsError.profileChanged }

            transaction.setData(updated.fields, forDocument: profile)
            if let directory {
                if let token = updated.discoveryToken {
                    transaction.setData(["uid": identity.uid, "token": token], forDocument: directory)
                } else {
                    transaction.deleteDocument(directory)
                }
            }
            if !sharesScore { transaction.deleteDocument(score) }
        }
    }

    func sendRequest(email: String) async throws {
        guard let identity, profile != nil else { throw FriendsError.signedOut }
        guard let hash = Self.emailHash(email) else { throw FriendsError.invalidEmail }
        let lookup = database.collection("friendDirectory").document(hash)
        let connections = database.collection("friendConnections")

        try await transact { transaction in
            guard let target = try transaction.getDocument(lookup).data()?["uid"] as? String else {
                throw FriendsError.userNotFound
            }
            guard target != identity.uid else { throw FriendsError.ownAccount }
            let sent = connections.document(identity.uid + "~" + target)
            let received = connections.document(target + "~" + identity.uid)
            if let status = try transaction.getDocument(received).data()?["status"] as? String {
                throw status == "accepted" ? FriendsError.alreadyFriends : FriendsError.incomingRequest
            }
            if let status = try transaction.getDocument(sent).data()?["status"] as? String {
                throw status == "accepted" ? FriendsError.alreadyFriends : FriendsError.alreadySent
            }
            transaction.setData([
                "sender": identity.uid,
                "recipient": target,
                "members": [identity.uid, target],
                "status": "pending",
                "emailHash": hash,
                "createdAt": FieldValue.serverTimestamp()
            ], forDocument: sent)
        }
    }

    func changeConnection(_ connection: FriendConnection, accepting: Bool) async throws {
        guard let identity, connection.sender == identity.uid || connection.recipient == identity.uid else {
            throw FriendsError.signedOut
        }
        let reference = database.collection("friendConnections").document(connection.id)
        try await transact { transaction in
            guard let data = try transaction.getDocument(reference).data(),
                  let status = data["status"] as? String,
                  let createdAt = data["createdAt"] as? Timestamp,
                  createdAt.dateValue() == connection.createdAt else {
                throw FriendsError.requestChanged
            }
            if accepting {
                guard status == "pending", connection.recipient == identity.uid else {
                    throw FriendsError.requestChanged
                }
                transaction.updateData(["status": "accepted"], forDocument: reference)
            } else {
                guard status == connection.status.rawValue else { throw FriendsError.requestChanged }
                transaction.deleteDocument(reference)
            }
        }
    }

    func updateScore(_ score: FriendScoreValue?) {
        desiredScore = score
        publishScoreIfNeeded()
    }

    func updateTakeoff(_ takeoff: FriendTakeoffValue?) {
        desiredTakeoff = takeoff
        publishTakeoffIfNeeded()
    }

    func setTakeoffSharing(_ enabled: Bool) async throws {
        guard let identity, !enabled || profile != nil else { throw FriendsError.signedOut }
        let reference = database.collection("friendTakeoffs").document(identity.uid)
        let participation = UUID().uuidString
        try await transact { transaction in
            if enabled {
                if try !transaction.getDocument(reference).exists {
                    transaction.setData(["participation": participation], forDocument: reference)
                }
            } else {
                transaction.deleteDocument(reference)
            }
        }
    }

    private func listenToTakeoff() {
        guard let identity else { return }
        let session = session
        takeoffListener = database.collection("friendTakeoffs").document(identity.uid)
            .addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
                MainActor.assumeIsolated {
                    guard let self, self.session == session else { return }
                    if error != nil {
                        self.takeoffListener = nil
                        self.takeoffSettingsLoaded = false
                        self.takeoffError = "起飞榜暂不可用，请下拉刷新。"
                        return
                    }
                    guard let snapshot, !snapshot.metadata.isFromCache, !snapshot.metadata.hasPendingWrites else { return }
                    self.takeoffParticipation = snapshot.data()?["participation"] as? String
                    self.ownTakeoff = snapshot.data().flatMap(FriendTakeoff.init(data:))
                    self.lastPublishedTakeoff = self.ownTakeoff?.value
                    self.takeoffSettingsLoaded = true
                    self.takeoffError = nil
                    self.publishTakeoffIfNeeded()
                }
            }
    }

    private func publishTakeoffIfNeeded() {
        guard takeoffTask == nil, takeoffSettingsLoaded, let identity,
              let participation = takeoffParticipation, let desired = desiredTakeoff,
              desired != lastPublishedTakeoff else { return }
        let session = session
        let reference = database.collection("friendTakeoffs").document(identity.uid)

        takeoffTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.transact { transaction in
                    let current = try transaction.getDocument(reference).data()
                    guard current?["participation"] as? String == participation else {
                        throw FriendsError.takeoffSharingChanged
                    }
                    if current.flatMap(FriendTakeoff.init(data:))?.value != desired {
                        transaction.updateData([
                            "monthStart": Timestamp(date: desired.monthStart),
                            "count": desired.count,
                            "lastTakeoffAt": desired.lastTakeoffAt.map { Timestamp(date: $0) } as Any? ?? NSNull(),
                            "updatedAt": FieldValue.serverTimestamp()
                        ], forDocument: reference)
                    }
                }
                guard self.session == session else { return }
                self.takeoffTask = nil
                if self.takeoffParticipation == participation {
                    self.lastPublishedTakeoff = desired
                    self.takeoffError = nil
                }
                self.publishTakeoffIfNeeded()
            } catch {
                guard self.session == session else { return }
                self.takeoffTask = nil
                if self.takeoffParticipation != participation {
                    self.publishTakeoffIfNeeded()
                } else if (error as? FriendsError) != .takeoffSharingChanged {
                    self.takeoffError = "起飞榜成绩同步失败，请下拉重试。"
                }
            }
        }
    }

    private func listenToProfile() {
        guard let identity else { return }
        let session = session
        profileListener = database.collection("friendProfiles").document(identity.uid)
            .addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
                MainActor.assumeIsolated {
                    guard let self, self.session == session else { return }
                    if error != nil {
                        self.profileListener = nil
                        self.profileError = "好友服务暂不可用，请下拉重试。"
                        return
                    }
                    guard let snapshot, !snapshot.metadata.isFromCache, !snapshot.metadata.hasPendingWrites else { return }
                    self.profile = snapshot.data().flatMap(FriendProfile.init(data:))
                    self.profileLoaded = true
                    self.profileError = nil
                    if self.profile?.sharesScore != true {
                        self.lastPublishedScore = nil
                        self.ownScore = nil
                    }
                    self.publishScoreIfNeeded()
                }
            }
    }

    private func publishScoreIfNeeded() {
        guard scoreTask == nil, let identity, profile?.sharesScore == true,
              let desiredScore, desiredScore != lastPublishedScore else { return }
        let session = session
        let reference = database.collection("friendScores").document(identity.uid)

        scoreTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.transact { transaction in
                    let previous = try transaction.getDocument(reference).data().flatMap(FriendScore.init(data:))
                    if previous?.value != desiredScore {
                        transaction.setData([
                            "points": desiredScore.points,
                            "lastCheckInAt": desiredScore.lastCheckInAt.map { Timestamp(date: $0) } as Any? ?? NSNull(),
                            "updatedAt": FieldValue.serverTimestamp()
                        ], forDocument: reference)
                    }
                }
                let document = try await reference.getDocument(source: .server)
                guard self.session == session else { return }
                self.scoreTask = nil
                guard self.profile?.sharesScore == true else { return }
                self.lastPublishedScore = desiredScore
                self.ownScore = document.data().flatMap(FriendScore.init(data:))
                self.publishScoreIfNeeded()
            } catch {
                guard self.session == session else { return }
                self.scoreTask = nil
            }
        }
    }

    private func transact(_ update: @escaping @Sendable (Transaction) throws -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            database.runTransaction({ @Sendable transaction, errorPointer in
                do {
                    try update(transaction)
                } catch {
                    errorPointer?.pointee = error as NSError
                }
                return nil
            }, completion: { _, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            })
        }
    }

    private nonisolated static func emailHash(_ input: String) -> String? {
        let email = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard email.utf8.count <= 254, parts.count == 2, !parts[0].isEmpty, parts[1].contains("."),
              !email.contains(where: \.isWhitespace) else { return nil }
        return SHA256.hash(data: Data(email.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

enum FriendsError: Int, LocalizedError, Sendable {
    case signedOut, invalidName, invalidEmail, userNotFound, ownAccount, incomingRequest
    case alreadyFriends, alreadySent, requestChanged, profileChanged, takeoffSharingChanged

    var errorDescription: String? {
        switch self {
        case .signedOut: "请先登录并设置好友资料。"
        case .invalidName: "请输入有效的好友昵称。"
        case .invalidEmail: "请输入完整的 Google 账号邮箱。"
        case .userNotFound: "未找到可添加的账号。请确认对方已启用邮箱查找。"
        case .ownAccount: "不能添加自己的账号。"
        case .incomingRequest: "对方已经发来申请，请在「好友申请」中处理。"
        case .alreadyFriends: "你们已经是好友。"
        case .alreadySent: "已发送申请，等待对方确认。"
        case .requestChanged: "这条申请或好友关系已更新，请刷新列表。"
        case .profileChanged: "好友资料已在另一台设备更新，请重新打开编辑页。"
        case .takeoffSharingChanged: "起飞榜分享设置已更新，请刷新榜单。"
        }
    }
}
