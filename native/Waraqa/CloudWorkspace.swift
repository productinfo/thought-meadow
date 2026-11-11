import CloudKit
import SwiftUI
import UIKit

struct CloudContent: Codable, Equatable {
    var title = ""
    var body = ""
    var isChecklist = false

    var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? plusText("Untitled", "بلا عنوان") : title
    }
}

struct CloudEntry: Identifiable {
    let id: CKRecord.ID
    let revision: String?
    let content: CloudContent
    let modified: Date
    let isSharedWithMe: Bool
    let hasShare: Bool
}

enum CloudWorkspaceError: LocalizedError {
    case accountUnavailable, accountChanged, conflict, invalidContent, subscriptionRequired

    var errorDescription: String? {
        switch self {
        case .accountUnavailable:
            plusText("Sign in to iCloud on this iPhone to open your cloud notebook.",
                     "سجّل الدخول إلى iCloud على هذا الآيفون لفتح دفترك السحابي.")
        case .accountChanged:
            plusText("The iCloud account changed. Reopen the workspace to continue.",
                     "تغيّر حساب iCloud. افتح المساحة مرة أخرى للمتابعة.")
        case .conflict:
            plusText("This item changed on another device. Your draft is still here. Save a local copy or reopen the latest version.",
                     "تغيّر هذا العنصر على جهاز آخر. مسودتك ما زالت هنا. احفظ نسخة محلية أو افتح أحدث نسخة.")
        case .invalidContent:
            plusText("This item is empty, too large, or uses an unsupported format.",
                     "هذا العنصر فارغ أو كبير جدًا أو بتنسيق غير مدعوم.")
        case .subscriptionRequired:
            plusText("An active Plus subscription is required for this action.",
                     "يتطلب هذا الإجراء اشتراك Plus فعالًا.")
        }
    }
}

@MainActor
final class CloudWorkspace: ObservableObject {
    static let containerID = "iCloud.com.alawyadnan.waraqa"
    private static let recordType = "MeadowItem"
    private static let contentKey = "encryptedContent"
    private lazy var container = CKContainer(identifier: Self.containerID)
    private let personalZone = CKRecordZone.ID(zoneName: "ThoughtMeadowPlus",
                                               ownerName: CKCurrentUserDefaultName)
    private var account: CKRecord.ID?
    private var generation = 0
    @Published private(set) var entries: [CloudEntry] = []
    @Published private(set) var ready = false
    @Published private(set) var busy = false
    @Published var error: String?

    func resetAccount() {
        generation += 1
        account = nil
        entries = []
        ready = false
        error = nil
    }

    func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let start = generation
        do {
            guard try await container.accountStatus() == .available else {
                resetAccount()
                throw CloudWorkspaceError.accountUnavailable
            }
            let user = try await container.userRecordID()
            guard start == generation else { return }
            if account != user {
                entries = []
                ready = false
            }
            account = user
            let own = try await entries(in: personalZone, database: container.privateCloudDatabase, shared: false)
            var incoming: [CloudEntry] = []
            for zone in try await container.sharedCloudDatabase.allRecordZones() {
                incoming += try await entries(in: zone.zoneID, database: container.sharedCloudDatabase, shared: true)
            }
            try await checkAccount(user, generation: start)
            entries = (own + incoming).sorted { $0.modified > $1.modified }
            ready = true
            error = nil
        } catch {
            if start == generation || account == nil { self.error = error.localizedDescription }
        }
    }

    func save(_ content: CloudContent, replacing existing: CloudEntry?, draftID: UUID,
              subscription: PlusSubscription) async throws {
        guard let user = account, ready else { throw CloudWorkspaceError.accountUnavailable }
        let start = generation
        if existing?.isSharedWithMe != true {
            guard await subscription.refresh() else { throw CloudWorkspaceError.subscriptionRequired }
        }
        let encoded = try JSONEncoder().encode(content)
        guard content.title.count <= 300, content.body.count <= 200_000, encoded.count <= 500_000,
              !(content.title + content.body).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw CloudWorkspaceError.invalidContent
        }
        try await checkAccount(user, generation: start)
        let database = existing?.isSharedWithMe == true ? container.sharedCloudDatabase : container.privateCloudDatabase
        let record: CKRecord
        if let existing {
            record = try await currentRecord(existing, in: database)
        } else {
            try await ensurePersonalZone(in: database)
            let id = CKRecord.ID(recordName: draftID.uuidString, zoneID: personalZone)
            do {
                let previous = try await database.record(for: id)
                guard let saved = try makeEntry(previous, shared: false), saved.content == content else {
                    throw CloudWorkspaceError.conflict
                }
                try await checkAccount(user, generation: start)
                publish(saved)
                return
            } catch let error as CKError where error.code == .unknownItem {
                record = CKRecord(recordType: Self.recordType, recordID: id)
            }
        }
        record.encryptedValues[Self.contentKey] = encoded
        try await checkAccount(user, generation: start)
        let saved = try await saveRecords([record], in: database)
        guard let result = saved[record.recordID], let entry = try makeEntry(result, shared: existing?.isSharedWithMe == true) else {
            throw CloudWorkspaceError.invalidContent
        }
        try await checkAccount(user, generation: start)
        publish(entry)
    }

    func share(_ entry: CloudEntry, subscription: PlusSubscription) async throws -> CloudSharePresentation {
        guard let user = account, ready else { throw CloudWorkspaceError.accountUnavailable }
        let start = generation
        guard !entry.isSharedWithMe, entry.content.isChecklist else {
            throw CloudWorkspaceError.subscriptionRequired
        }
        try await checkAccount(user, generation: start)
        let database = container.privateCloudDatabase
        let record = try await currentRecord(entry, in: database)
        let share: CKShare
        if let reference = record.share {
            guard let existing = try await database.record(for: reference.recordID) as? CKShare else {
                throw CloudWorkspaceError.invalidContent
            }
            share = existing
        } else {
            guard await subscription.refresh() else { throw CloudWorkspaceError.subscriptionRequired }
            let newShare = CKShare(rootRecord: record)
            newShare.publicPermission = .none
            newShare[CKShare.SystemFieldKey.title] = "Thought Meadow Checklist"
            try await checkAccount(user, generation: start)
            let saved = try await saveRecords([record, newShare], in: database)
            guard let persistedShare = saved[newShare.recordID] as? CKShare else {
                throw CloudWorkspaceError.invalidContent
            }
            share = persistedShare
        }
        try await checkAccount(user, generation: start)
        return CloudSharePresentation(share: share, container: container)
    }

    func accept(_ metadata: CKShare.Metadata) async throws {
        guard metadata.containerIdentifier == Self.containerID else {
            throw CloudWorkspaceError.invalidContent
        }
        guard try await container.accountStatus() == .available else {
            throw CloudWorkspaceError.accountUnavailable
        }
        if metadata.participantStatus != .accepted { _ = try await container.accept(metadata) }
        await load()
    }

    func delete(_ entry: CloudEntry) async throws {
        guard let user = account, ready, !entry.isSharedWithMe else {
            throw CloudWorkspaceError.accountUnavailable
        }
        let start = generation
        let database = container.privateCloudDatabase
        // Refuse to delete a revision that changed since the user opened the list.
        _ = try await currentRecord(entry, in: database)
        try await checkAccount(user, generation: start)
        _ = try await database.deleteRecord(withID: entry.id)
        try await checkAccount(user, generation: start)
        entries.removeAll { $0.id == entry.id }
    }

    private func publish(_ entry: CloudEntry) {
        entries.removeAll { $0.id == entry.id }
        entries.insert(entry, at: 0)
    }

    private func checkAccount(_ user: CKRecord.ID, generation expected: Int) async throws {
        guard expected == generation, account == user else { throw CloudWorkspaceError.accountChanged }
        let current = try await container.userRecordID()
        guard expected == generation, current == user, account == user else {
            if expected == generation { resetAccount() }
            throw CloudWorkspaceError.accountChanged
        }
    }

    private func ensurePersonalZone(in database: CKDatabase) async throws {
        do {
            _ = try await database.recordZone(for: personalZone)
        } catch let error as CKError where error.code == .zoneNotFound || error.code == .unknownItem {
            _ = try await database.save(CKRecordZone(zoneID: personalZone))
        }
    }

    private func entries(in zone: CKRecordZone.ID, database: CKDatabase, shared: Bool) async throws -> [CloudEntry] {
        var items: [CKRecord.ID: CloudEntry] = [:]
        var token: CKServerChangeToken?
        var more = true
        do {
            while more {
                let changes = try await database.recordZoneChanges(inZoneWith: zone, since: token)
                for result in changes.modificationResultsByID.values {
                    let record = try result.get().record
                    if let entry = try makeEntry(record, shared: shared) {
                        items[entry.id] = entry
                    }
                }
                for deletion in changes.deletions { items[deletion.recordID] = nil }
                token = changes.changeToken
                more = changes.moreComing
            }
        } catch let error as CKError where error.code == .zoneNotFound || error.code == .userDeletedZone || error.code == .unknownItem {
            return []
        }
        return Array(items.values)
    }

    private func makeEntry(_ record: CKRecord, shared: Bool) throws -> CloudEntry? {
        guard record.recordType == Self.recordType else { return nil }
        guard let bytes = record.encryptedValues[Self.contentKey] as? Data else {
            throw CloudWorkspaceError.invalidContent
        }
        let content = try JSONDecoder().decode(CloudContent.self, from: bytes)
        guard !shared || content.isChecklist else { return nil }
        return CloudEntry(id: record.recordID, revision: record.recordChangeTag,
                          content: content, modified: record.modificationDate ?? .distantPast,
                          isSharedWithMe: shared, hasShare: record.share != nil)
    }

    private func currentRecord(_ entry: CloudEntry, in database: CKDatabase) async throws -> CKRecord {
        do {
            let record = try await database.record(for: entry.id)
            guard record.recordChangeTag == entry.revision else { throw CloudWorkspaceError.conflict }
            return record
        } catch let error as CKError where error.code == .unknownItem || error.code == .serverRecordChanged {
            throw CloudWorkspaceError.conflict
        }
    }

    private func saveRecords(_ records: [CKRecord], in database: CKDatabase) async throws -> [CKRecord.ID: CKRecord] {
        do {
            let result = try await database.modifyRecords(saving: records, deleting: [],
                                                          savePolicy: .ifServerRecordUnchanged,
                                                          atomically: true)
            return try result.saveResults.mapValues { try $0.get() }
        } catch let error as CKError {
            if error.code == .serverRecordChanged ||
                error.partialErrorsByItemID?.values.contains(where: { ($0 as? CKError)?.code == .serverRecordChanged }) == true {
                throw CloudWorkspaceError.conflict
            }
            throw error
        }
    }
}

struct CloudSharePresentation: Identifiable {
    var id: CKRecord.ID { share.recordID }
    let share: CKShare
    let container: CKContainer
}

@MainActor
final class CloudShareInbox: ObservableObject {
    static let shared = CloudShareInbox()
    @Published var invitation: CKShare.Metadata?
}

final class MeadowAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = MeadowSceneDelegate.self
        return configuration
    }
}

final class MeadowSceneDelegate: UIResponder, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options: UIScene.ConnectionOptions) {
        if let metadata = options.cloudKitShareMetadata {
            CloudShareInbox.shared.invitation = metadata
        }
    }

    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        CloudShareInbox.shared.invitation = metadata
    }
}
