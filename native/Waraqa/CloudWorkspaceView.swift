import CloudKit
import StoreKit
import SwiftUI
import UIKit

private struct CloudDraft: Identifiable {
    let id = UUID()
    var content = CloudContent()
    var existing: CloudEntry?
}

struct CloudWorkspaceView: View {
    private let openOnAppear: Bool
    @EnvironmentObject private var subscription: PlusSubscription
    @EnvironmentObject private var invitations: CloudShareInbox
    @EnvironmentObject private var local: NotebookStore
    @Environment(\.scenePhase) private var phase
    @StateObject private var workspace = CloudWorkspace()
    @ViewState private var opened = false
    @ViewState private var showPurchase = false
    @ViewState private var manage = false
    @ViewState private var draft: CloudDraft?
    @ViewState private var pickLocal = false
    @ViewState private var copiedNote: Note?
    @ViewState private var share: CloudSharePresentation?
    @ViewState private var shareEntry: CloudEntry?
    @ViewState private var deleteEntry: CloudEntry?
    @ViewState private var operationInProgress = false

    init(openOnAppear: Bool = false) {
        self.openOnAppear = openOnAppear
        _opened = ViewState(initialValue:openOnAppear)
    }

    var body: some View {
        List {
            if !openOnAppear || !subscription.isActive { Section {
                if !subscription.hasLoaded {
                    ProgressView()
                } else if subscription.isActive {
                    Button(plusText("Manage subscription", "إدارة الاشتراك")) { manage = true }
                } else {
                    Button(plusText("See Plus and trial options", "عرض Plus وخيارات التجربة")) { showPurchase = true }
                }
            } footer: {
                Text(plusText("Plus lets you create and edit your own iCloud notes and start sharing checklists. Invited participants can join for free.",
                              "يتيح Plus إنشاء ملاحظات iCloud وتحريرها وبدء مشاركة القوائم. يمكن للمدعوين الانضمام مجانًا."))
            } }

            Section {
                if let metadata = invitations.invitation {
                    Button(plusText("Accept checklist invitation", "قبول دعوة القائمة")) {
                        perform {
                            try await workspace.accept(metadata)
                            if invitations.invitation?.share.recordID == metadata.share.recordID {
                                invitations.invitation = nil
                            }
                            opened = true
                        }
                    }
                    .disabled(operationInProgress)
                }
                if !opened {
                    Button(plusText("Open iCloud workspace", "فتح مساحة iCloud")) {
                        opened = true
                        Task { await workspace.load() }
                    }
                }
                if workspace.busy || operationInProgress { ProgressView() }
                if let error = workspace.error { Text(error).foregroundStyle(.secondary) }
                if opened && workspace.error != nil {
                    Button(plusText("Try again", "حاول مجددًا")) { Task { await workspace.load() } }
                        .disabled(workspace.busy || operationInProgress)
                }
            } header: {
                Text(plusText("iCloud workspace", "مساحة iCloud"))
            } footer: {
                Text(plusText(
                    "Items here are stored in your iCloud. Your local notebook and its password lock are separate. Only checklists you choose to share are visible to the people you invite.",
                    "تُحفظ عناصر هذه المساحة في iCloud. دفترك المحلي وقفل كلمة مروره منفصلان عنها. يرى المدعوون القوائم التي تختار مشاركتها فقط."
                ))
            }

            if workspace.ready {
                if subscription.isActive {
                    Section {
                        Button { draft = CloudDraft() } label: {
                            Label(plusText("New iCloud note", "ملاحظة iCloud جديدة"), systemImage: "square.and.pencil")
                        }
                        Button { draft = CloudDraft(content: CloudContent(isChecklist: true)) } label: {
                            Label(plusText("New iCloud checklist", "قائمة iCloud جديدة"), systemImage: "checklist")
                        }
                        if !local.isEncrypted {
                            Button { pickLocal = true } label: {
                                Label(plusText("Copy a local note to iCloud", "نسخ ملاحظة محلية إلى iCloud"), systemImage: "doc.on.doc")
                            }
                        }
                    } footer: {
                        if local.isEncrypted {
                            Text(plusText("Notes in your password-protected notebook stay local.",
                                          "تبقى ملاحظات دفترك المحمي بكلمة مرور على هذا الجهاز."))
                        }
                    }
                }
                entrySection(plusText("My iCloud items", "عناصري في iCloud"), shared: false)
                entrySection(plusText("Shared with me", "المشاركة معي"), shared: true)
            }
        }
        .navigationTitle(openOnAppear ? plusText("iCloud notes", "ملاحظات iCloud") : "Thought Meadow Plus")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { if opened && !operationInProgress && draft == nil { await workspace.load() } }
        .task {
            await subscription.refresh()
            if openOnAppear { await workspace.load() }
        }
        .onChange(of: phase) { _, value in
            if value == .active && opened && !operationInProgress && draft == nil && share == nil {
                Task { await workspace.load() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged)) { _ in
            workspace.resetAccount()
            draft = nil
            share = nil
            shareEntry = nil
            deleteEntry = nil
            copiedNote = nil
            pickLocal = false
            opened = false
        }
        .sheet(isPresented: $showPurchase, onDismiss: { Task { await subscription.refresh() } }) {
            PlusPurchaseView()
        }
        .manageSubscriptionsSheet(isPresented: $manage)
        .sheet(item: $draft) { value in
            CloudEntryEditor(workspace: workspace, draft: value)
        }
        .sheet(isPresented: $pickLocal, onDismiss: {
            if let note = copiedNote, !local.isEncrypted, !local.locked {
                draft = CloudDraft(content: CloudContent(title: note.title, body: note.body))
            }
            copiedNote = nil
        }) { localPicker }
        .sheet(item: $share, onDismiss: { Task { await workspace.load() } }) { item in
            PrivateChecklistSharing(item: item) { workspace.error = $0.localizedDescription }
        }
        .confirmationDialog(
            plusText("Share this checklist through iCloud?", "مشاركة هذه القائمة عبر iCloud؟"),
            isPresented: Binding(get: { shareEntry != nil }, set: { if !$0 { shareEntry = nil } }),
            titleVisibility: .visible, presenting: shareEntry
        ) { entry in
            Button(plusText("Choose people", "اختيار الأشخاص")) {
                perform { share = try await workspace.share(entry, subscription: subscription) }
            }
        } message: { _ in
            Text(plusText("People you invite can see the checklist and edit it if you give them permission.",
                          "يمكن للمدعوين رؤية القائمة وتحريرها إذا أعطيتهم الإذن."))
        }
        .confirmationDialog(
            plusText("Permanently delete this iCloud item?", "حذف هذا العنصر من iCloud نهائيًا؟"),
            isPresented: Binding(get: { deleteEntry != nil }, set: { if !$0 { deleteEntry = nil } }),
            titleVisibility: .visible, presenting: deleteEntry
        ) { entry in
            Button(plusText("Delete from iCloud", "حذف من iCloud"), role: .destructive) {
                perform { try await workspace.delete(entry) }
            }
        } message: { _ in
            Text(plusText("It will be removed on your devices and become unavailable to any participants.",
                          "سيُحذف من أجهزتك ولن يعود متاحًا للمشاركين."))
        }
        .modifier(CloudPrivacyCover())
    }

    private var localPicker: some View {
        NavigationStack {
            List(local.notebook.filtered(view: "all", query: "")) { note in
                Button(note.displayTitle) { copiedNote = note; pickLocal = false }
            }
            .navigationTitle(plusText("Choose a local note", "اختر ملاحظة محلية"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(plusText("Cancel", "إلغاء")) { pickLocal = false }
                }
            }
        }
        .modifier(CloudPrivacyCover())
    }

    private func entrySection(_ title: String, shared: Bool) -> some View {
        Section(title) {
            let entries = workspace.entries.filter { $0.isSharedWithMe == shared }
            if entries.isEmpty {
                Text(plusText("No items yet", "لا توجد عناصر بعد")).foregroundStyle(.secondary)
            }
            ForEach(entries) { entry in
                HStack {
                    Button { draft = CloudDraft(content: entry.content, existing: entry) } label: {
                        Label(entry.content.displayTitle,
                              systemImage: entry.content.isChecklist ? "checklist" : "note.text")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.borderless)
                    if !shared && entry.content.isChecklist && (subscription.isActive || entry.hasShare) {
                        Button { shareEntry = entry } label: {
                            Image(systemName: "person.crop.circle.badge.plus")
                                .accessibilityLabel(plusText("Invite or manage people", "دعوة الأشخاص أو إدارتهم"))
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .contextMenu {
                    if !shared {
                        Button(plusText("Delete from iCloud", "حذف من iCloud"), systemImage: "trash", role: .destructive) {
                            deleteEntry = entry
                        }
                    }
                }
            }
        }
        .disabled(operationInProgress || workspace.busy)
    }

    private func perform(_ operation: @escaping @MainActor () async throws -> Void) {
        guard !operationInProgress else { return }
        operationInProgress = true
        workspace.error = nil
        Task {
            defer { operationInProgress = false }
            do { try await operation() }
            catch { workspace.error = error.localizedDescription }
        }
    }
}

private struct CloudEntryEditor: View {
    @EnvironmentObject private var subscription: PlusSubscription
    @EnvironmentObject private var local: NotebookStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var workspace: CloudWorkspace
    let existing: CloudEntry?
    private let draftID: UUID
    @ViewState private var content: CloudContent
    @ViewState private var newTask = ""
    @ViewState private var error: String?
    @ViewState private var saving = false
    @ViewState private var copied = false
    @ViewState private var discard = false

    init(workspace: CloudWorkspace, draft: CloudDraft) {
        self.workspace = workspace
        existing = draft.existing
        draftID = draft.id
        _content = ViewState(initialValue: draft.content)
        original = draft.content
    }

    private let original: CloudContent
    private var canEdit: Bool { subscription.isActive || existing?.isSharedWithMe == true }
    private var hasContent: Bool {
        !(content.title + content.body).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    private var lines: [String] { content.body.components(separatedBy: "\n") }
    private var dirty: Bool { content != original || !newTask.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(plusText("Title (optional)", "العنوان (اختياري)"), text: $content.title)
                        .disabled(!canEdit || saving)
                    if content.isChecklist {
                        checklist
                    } else {
                        TextEditor(text: $content.body)
                            .frame(minHeight: 220)
                            .accessibilityLabel(plusText("Note text", "نص الملاحظة"))
                            .disabled(!canEdit || saving)
                    }
                } footer: {
                    Text(plusText("Save sends this item to iCloud.", "يرسل الحفظ هذا العنصر إلى iCloud."))
                }
                if let error { Text(error).foregroundStyle(.red) }
                if saving { ProgressView() }
                if hasContent || !newTask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button(plusText("Save a copy on this iPhone", "حفظ نسخة على هذا الآيفون")) {
                        do {
                            let pending = contentAddingPendingTask()
                            _ = try local.merge(Notebook(notes: [Note(title: pending.title, body: pending.body)]))
                            copied = true
                        } catch { self.error = error.localizedDescription }
                    }
                    .disabled(saving)
                }
            }
            .navigationTitle(content.isChecklist ? plusText("iCloud checklist", "قائمة iCloud") : plusText("iCloud note", "ملاحظة iCloud"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(plusText("Close", "إغلاق")) {
                        if dirty { discard = true } else { dismiss() }
                    }.disabled(saving)
                }
                if canEdit {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(plusText("Save", "حفظ")) { save() }
                            .disabled(saving || (!hasContent && newTask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
                    }
                }
            }
            .alert(plusText("Saved on this iPhone", "حُفظت على هذا الآيفون"), isPresented: $copied) {
                Button(plusText("OK", "حسنًا")) {}
            }
            .confirmationDialog(plusText("Discard this draft?", "تجاهل هذه المسودة؟"), isPresented: $discard, titleVisibility: .visible) {
                Button(plusText("Discard draft", "تجاهل المسودة"), role: .destructive) { dismiss() }
            }
        }
        .interactiveDismissDisabled(saving || dirty)
        .modifier(CloudPrivacyCover())
    }

    @ViewBuilder private var checklist: some View {
        ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
            if let task = MarkdownTaskLine(line) {
                Button {
                    var changed = lines
                    changed[index] = task.settingChecked(!task.isChecked)
                    content.body = changed.joined(separator: "\n")
                } label: {
                    Label(task.text, systemImage: task.isChecked ? "checkmark.circle.fill" : "circle")
                }
                .accessibilityAddTraits(task.isChecked ? .isSelected : [])
                .disabled(!canEdit || saving)
                .swipeActions(allowsFullSwipe: false) {
                    if canEdit {
                        Button(role: .destructive) {
                            var changed = lines
                            changed.remove(at: index)
                            content.body = changed.joined(separator: "\n")
                        } label: {
                            Label(plusText("Remove", "إزالة"), systemImage: "trash")
                        }
                    }
                }
            } else if !line.isEmpty {
                Text(line)
            }
        }
        if canEdit {
            HStack {
                TextField(plusText("New item", "عنصر جديد"), text: $newTask)
                    .onSubmit(addTask)
                Button(action: addTask) {
                    Image(systemName: "plus.circle").accessibilityLabel(plusText("Add item", "إضافة عنصر"))
                }
                .buttonStyle(.borderless)
                .disabled(newTask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }.disabled(saving)
        }
    }

    private func contentAddingPendingTask() -> CloudContent {
        var updated = content
        let item = newTask.trimmingCharacters(in: .whitespacesAndNewlines)
        if content.isChecklist && !item.isEmpty {
            let singleLine = item.components(separatedBy: .newlines).joined(separator: " ")
            if !updated.body.isEmpty { updated.body += "\n" }
            updated.body += "- [ ] " + singleLine
        }
        return updated
    }

    private func addTask() {
        content = contentAddingPendingTask()
        newTask = ""
    }

    private func save() {
        addTask()
        saving = true
        error = nil
        Task {
            defer { saving = false }
            do {
                try await workspace.save(content, replacing: existing, draftID: draftID, subscription: subscription)
                dismiss()
            } catch { self.error = error.localizedDescription }
        }
    }
}

private struct CloudPrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content.privacySensitive().overlay {
            if phase != .active {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                    .accessibilityHidden(true)
            }
        }
    }
}

private struct PrivateChecklistSharing: UIViewControllerRepresentable {
    let item: CloudSharePresentation
    let onError: (Error) -> Void

    func makeUIViewController(context: Context) -> UICloudSharingController {
        let controller = UICloudSharingController(share: item.share, container: item.container)
        controller.availablePermissions = [.allowPrivate, .allowReadOnly, .allowReadWrite]
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UICloudSharingController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onError: onError) }

    final class Coordinator: NSObject, UICloudSharingControllerDelegate {
        let onError: (Error) -> Void

        init(onError: @escaping (Error) -> Void) { self.onError = onError }

        func itemTitle(for csc: UICloudSharingController) -> String? { "Thought Meadow" }

        func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {
            onError(error)
        }
    }
}
