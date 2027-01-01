import SwiftUI

@main
struct FlyMeApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("discreetMode") private var discreetMode = true
    @AppStorage("appAppearance") private var appAppearance = AppAppearance.system.rawValue
    @State private var store: CheckInStore
    @State private var locationStore: CheckInLocationStore
    @State private var cloudAccount: CloudAccount
    @State private var friends = FriendsStore()
    @State private var aiSettings = AISettings()
    @State private var companion: CompanionStore
    @State private var aiConversations = AIConversationStore()
    @State private var notifications: LocalNotificationManager

    init() {
        let locationStore = CheckInLocationStore()
        let companion = CompanionStore()
        _companion = State(initialValue: companion)
        let store = CheckInStore(
            onEntriesChange: WidgetSync.publish,
            onEntriesDeleted: locationStore.remove(ids:account:),
            onEntriesAdded: { companion.rewardCheckIns($0) }
        )
        _locationStore = State(initialValue: locationStore)
        let cloudAccount = CloudAccount(store: store)
        cloudAccount.start()
        _store = State(initialValue: store)
        _cloudAccount = State(initialValue: cloudAccount)

        let notifications = LocalNotificationManager()
        notifications.onQuickRedirect = {
            let entry = CheckIn(kind: .redirected, date: .now)
            store.add([entry])
            companion.announceCheckIn(entry, withCompanion: false, disruption: false)
        }
        _notifications = State(initialValue: notifications)
    }

    var body: some Scene {
        let nextCheckIn = store.nextFutureCheckInDate
        let nextTakeoffMonth = cloudAccount.friendIdentity.map { _ in store.takeoffLeaderboardMonth.end }

        WindowGroup {
            RootView()
                .environment(store)
                .environment(locationStore)
                .environment(cloudAccount)
                .environment(friends)
                .environment(aiSettings)
                .environment(companion)
                .environment(aiConversations)
                .environment(notifications)
                .environment(\.locale, Locale(identifier: "zh_Hans_CN"))
                .preferredColorScheme(AppAppearance(rawValue: appAppearance)?.colorScheme)
                .onOpenURL { cloudAccount.handleURL($0) }
                .onChange(of: store.pendingCloudChanges) {
                    cloudAccount.sendPendingChanges()
                }
                .onChange(of: store.entries) {
                    syncNotifications()
                }
                .onChange(of: discreetMode) {
                    WidgetSync.publish(entries: store.entries)
                    syncNotifications()
                }
                .onChange(of: companion.name) {
                    syncNotifications()
                }
                .onChange(of: companion.activeCharacter) {
                    syncNotifications()
                }
                .onChange(of: cloudAccount.friendIdentity, initial: true) {
                    friends.useIdentity(cloudAccount.friendIdentity)
                    friends.updateScore(friendScore)
                    friends.updateTakeoff(friendTakeoff)
                }
                .onChange(of: friendScore) { _, score in
                    friends.updateScore(score)
                }
                .onChange(of: friendTakeoff) { _, takeoff in
                    friends.updateTakeoff(takeoff)
                }
                .onChange(of: scenePhase, initial: true) {
                    if scenePhase == .active {
                        cloudAccount.resumeSync()
                        refreshScore()
                        WidgetSync.publish(entries: store.entries)
                        syncNotifications()
                    } else if scenePhase == .background {
                        syncNotifications()
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                    refreshScore()
                    syncNotifications()
                }
                .task(id: nextCheckIn) { await refreshScore(at: nextCheckIn) }
                .task(id: nextTakeoffMonth) { await refreshScore(at: nextTakeoffMonth) }
        }
    }

    private func syncNotifications() {
        let rhythm = store.companionRhythm(since: companion.wallet.firstDay)
        notifications.sync(
            context: NotificationSyncContext(
                entries: store.entries,
                appDiscreetMode: discreetMode,
                companionName: companion.name,
                companionCharacter: companion.activeCharacter,
                canClaimEveningGreeting: companion.wallet.canClaimGreeting(.evening, at: .now),
                isAdjusting: companion.wallet.isAdjusting(rhythm)
            )
        )
    }

    private func refreshScore() {
        store.refreshScore()
        friends.updateScore(friendScore)
        friends.updateTakeoff(friendTakeoff)
    }

    private func refreshScore(at date: Date?) async {
        guard let date else { return }
        do {
            try await Task.sleep(for: .seconds(max(0, date.timeIntervalSinceNow)))
            try Task.checkCancellation()
            refreshScore()
        } catch {
            // A new refresh date or a view dismissal replaced this task.
        }
    }

    private var friendTakeoff: FriendTakeoffValue? {
        guard friends.sharesTakeoffs, cloudAccount.friendIdentity != nil, cloudAccount.isServerCurrent,
              store.pendingCloudChanges.isEmpty else { return nil }
        return store.takeoffsForFriends()
    }

    private var friendScore: FriendScoreValue? {
        guard cloudAccount.friendIdentity != nil, cloudAccount.isServerCurrent,
              store.pendingCloudChanges.isEmpty else { return nil }
        return store.scoreForFriends()
    }
}
