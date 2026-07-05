import SwiftUI

struct DiarioView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @State private var selectedCategory: CareCategory?
    @State private var draft = ""
    @State private var selectedNote: CareNote?
    @State private var editingNote: CareNote?
    @State private var noteToDelete: CareNote?
    @State private var selectedAttachment: DiaryAttachment?
    @State private var topDestination: ComposerDestination?

    private var todayNotes: [CareNote] {
        store.notes.filter(Self.isTodayNote)
    }

    private var recentNotes: [CareNote] {
        store.notes.filter { !Self.isTodayNote($0) }
    }

    private var attachmentCount: Int {
        store.notes.filter { $0.attachmentName != nil }.count
    }

    nonisolated private static func isTodayNote(_ note: CareNote) -> Bool {
        if let createdAt = note.createdAt {
            return Calendar.current.isDateInToday(createdAt)
        }
        let dateText = note.dateText.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return dateText.contains("oggi") || dateText.contains("ora")
    }

    var body: some View {
        FiloScreen(
            title: "Bacheca",
            subtitle: "Aggiornamenti di famiglia",
            trailing: AnyView(
                HStack(spacing: 10) {
                    HeaderIconButton(symbol: "plus") {
                        topDestination = .note
                    }
                    VStack(spacing: 6) {
                        FCIconBubble(symbol: "figure.and.child.holdinghands", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 54)
                        Text(store.person.relationName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(FCTheme.text)
                    }
                }
            ),
            showsAreaSwitcher: true
        ) {
            BachecaIntroCard(
                todayCount: todayNotes.count,
                attachmentCount: attachmentCount,
                unreadCount: store.unreadNotificationCount
            )

            MeasurementsCard()

            if store.notes.isEmpty {
                FirstUseTipCard(
                    title: "Lascia il primo aggiornamento",
                    detail: "Usa la bacheca per note veloci, foto e aggiornamenti che la famiglia deve vedere.",
                    symbol: "rectangle.stack.fill",
                    tint: FCTheme.teal,
                    actionTitle: "Aggiungi nota",
                    action: {
                        topDestination = .note
                    }
                )
            } else {
                VStack(spacing: 18) {
                    BachecaSection(
                        title: "Oggi",
                        notes: todayNotes,
                        emptyText: "Nessun aggiornamento oggi.",
                        selectedNote: $selectedNote,
                        editingNote: $editingNote,
                        noteToDelete: $noteToDelete,
                        selectedAttachment: $selectedAttachment
                    )

                    if !recentNotes.isEmpty {
                        BachecaSection(
                            title: "Recenti",
                            notes: Array(recentNotes.prefix(6)),
                            emptyText: "Nessun aggiornamento precedente.",
                            selectedNote: $selectedNote,
                            editingNote: $editingNote,
                            noteToDelete: $noteToDelete,
                            selectedAttachment: $selectedAttachment
                        )
                    }
                }
            }

            ComposerCard(draft: $draft, selectedCategory: $selectedCategory)
        }
        .sheet(item: $selectedNote) { note in
            DiaryNoteDetailSheet(note: note)
                .environmentObject(store)
        }
        .sheet(item: $editingNote) { note in
            DiaryNoteEditorSheet(note: note)
                .environmentObject(store)
        }
        .sheet(item: $selectedAttachment) { attachment in
            DiaryAttachmentSheet(attachment: attachment)
        }
        .sheet(item: $topDestination) { destination in
            ComposerDestinationSheet(destination: destination, selectedCategory: selectedCategory)
                .environmentObject(store)
        }
        .confirmationDialog("Eliminare questa nota?", isPresented: Binding(get: { noteToDelete != nil }, set: { if !$0 { noteToDelete = nil } }), titleVisibility: .visible) {
            Button("Elimina nota", role: .destructive) {
                if let noteToDelete {
                    store.deleteCareNote(noteToDelete)
                }
                noteToDelete = nil
            }
            Button("Annulla", role: .cancel) {
                noteToDelete = nil
            }
        } message: {
            Text("La nota verra rimossa dalla bacheca.")
        }
    }
}

private struct DiaryAttachment: Identifiable {
    let id = UUID()
    let name: String
    let category: CareCategory
    let fileURL: URL?
    let imageData: Data?

    init(name: String, category: CareCategory, fileURL: URL? = nil, imageData: Data? = nil) {
        self.name = name
        self.category = category
        self.fileURL = fileURL
        self.imageData = imageData
    }

    init(note: CareNote, fallbackName: String) {
        self.name = note.attachmentName ?? fallbackName
        self.category = note.category
        self.fileURL = note.attachmentFileURL
        self.imageData = note.attachmentImageData
    }
}

private struct BachecaIntroCard: View {
    let todayCount: Int
    let attachmentCount: Int
    let unreadCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                FCIconBubble(symbol: "rectangle.stack.fill", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 56)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Cosa e successo oggi")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("Un posto leggero per lasciare aggiornamenti, foto e cose viste dalla famiglia.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .layoutPriority(1)
            }

            HStack(spacing: 10) {
                BachecaMiniMetric(title: "Oggi", value: "\(todayCount)", tint: FCTheme.teal)
                BachecaMiniMetric(title: "Foto e file", value: "\(attachmentCount)", tint: FCTheme.green)
                BachecaMiniMetric(title: "Avvisi", value: "\(unreadCount)", tint: unreadCount == 0 ? FCTheme.green : FCTheme.coral)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [FCTheme.tealSoft, FCTheme.surface], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(FCTheme.teal.opacity(0.16), lineWidth: 1))
    }
}

private struct BachecaMiniMetric: View {
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface.opacity(0.88)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
    }
}

private struct BachecaSection: View {
    let title: String
    let notes: [CareNote]
    let emptyText: String
    @Binding var selectedNote: CareNote?
    @Binding var editingNote: CareNote?
    @Binding var noteToDelete: CareNote?
    @Binding var selectedAttachment: DiaryAttachment?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.tealDark)

            if notes.isEmpty {
                HStack(spacing: 12) {
                    FCIconBubble(symbol: "checkmark.circle.fill", tint: FCTheme.green, softTint: FCTheme.greenSoft, size: 44)
                    Text(emptyText)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(FCTheme.mutedText)
                    Spacer(minLength: 0)
                }
                .padding(14)
                .fcCard(radius: 18)
            } else {
                VStack(spacing: 0) {
                    ForEach(notes) { note in
                        DiaryTimelineRow(
                            note: note,
                            openNote: {
                                selectedNote = note
                            },
                            openAttachment: { attachment in
                                selectedAttachment = DiaryAttachment(note: note, fallbackName: attachment)
                            },
                            editNote: {
                                editingNote = note
                            },
                            deleteNote: {
                                noteToDelete = note
                            }
                        )
                    }
                }
                .padding(16)
                .fcCard(radius: 22)
            }
        }
    }
}

private struct DiaryOverviewStrip: View {
    let noteCount: Int
    let taskCount: Int
    let attachmentCount: Int

    var body: some View {
        HStack(spacing: 10) {
            DiaryMetricTile(title: "Note", value: "\(noteCount)", symbol: "text.bubble.fill", tint: FCTheme.teal)
            DiaryMetricTile(title: "Compiti", value: "\(taskCount)", symbol: "checklist", tint: FCTheme.amber)
            DiaryMetricTile(title: "Allegati", value: "\(attachmentCount)", symbol: "paperclip", tint: FCTheme.green)
        }
    }
}

private struct DiaryMetricTile: View {
    let title: String
    let value: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(Circle().fill(tint.opacity(0.13)))
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.text)
                .lineLimit(1)
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fcCard(radius: 16)
    }
}

private struct EmptyDiaryState: View {
    var body: some View {
        HStack(spacing: 14) {
            FCIconBubble(symbol: "tray", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text("Nessun aggiornamento")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("Non ci sono note in questa categoria.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .fcCard(radius: 18)
    }
}

private struct HighlightedDiaryTask: View {
    @EnvironmentObject private var store: FiloCuraStore
    let task: CareTask
    @State private var showTaskDetail = false
    @State private var notificationsEnabled = true

    private var compactDueText: String {
        TaskDueDateText.string(for: task)
            .replacingOccurrences(of: "Oggi, entro le ", with: "Oggi ")
            .replacingOccurrences(of: "Domani, entro le ", with: "Domani ")
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Compito in evidenza", systemImage: "pin.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(FCTheme.amber)
                    Spacer()
                    Button {
                        showTaskDetail = true
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Apri dettagli compito")
                }
                Button {
                    showTaskDetail = true
                } label: {
                    HStack(alignment: .top, spacing: 14) {
                        FCIconBubble(symbol: task.relatedCategory.symbol, tint: FCTheme.amber, softTint: FCTheme.amberSoft, size: 54)
                        Text(task.title)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Assegnato a")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                        AvatarView(name: store.memberName(for: task.assignedTo), seed: store.members.first(where: { $0.id == task.assignedTo })?.avatarSeed ?? "family", size: 30)
                        Text(store.memberName(for: task.assignedTo).components(separatedBy: " ").first ?? "")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(FCTheme.text)
                            .lineLimit(1)
                        Spacer()
                    }
                    StatusChip(title: compactDueText, tint: FCTheme.amber, symbol: "clock")
                }
            }
            .padding(16)

            Divider().overlay(FCTheme.amber.opacity(0.18))

            HStack(spacing: 12) {
                Button {
                    showTaskDetail = true
                } label: {
                    Label("\(task.comments.count) commenti", systemImage: "bubble.left")
                }
                .buttonStyle(.plain)
                Spacer()
                Text("Notifiche attive")
                Toggle("", isOn: $notificationsEnabled)
                    .labelsHidden()
                    .tint(FCTheme.teal)
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(FCTheme.mutedText)
            .padding(14)
        }
        .background(RoundedRectangle(cornerRadius: FCTheme.cardRadius, style: .continuous).fill(FCTheme.amberSoft))
        .overlay(RoundedRectangle(cornerRadius: FCTheme.cardRadius, style: .continuous).stroke(FCTheme.amber.opacity(0.28), lineWidth: 1))
        .sheet(isPresented: $showTaskDetail) {
            DiaryTaskDetailSheet(taskID: task.id, notificationsEnabled: $notificationsEnabled)
                .environmentObject(store)
        }
    }
}

private struct DiaryTimelineRow: View {
    @EnvironmentObject private var store: FiloCuraStore
    let note: CareNote
    let openNote: () -> Void
    let openAttachment: (String) -> Void
    let editNote: () -> Void
    let deleteNote: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                FCIconBubble(
                    symbol: note.category.symbol,
                    tint: FCTheme.tint(for: note.category),
                    softTint: FCTheme.softTint(for: note.category),
                    size: 42
                )
                Rectangle()
                    .fill(FCTheme.border.opacity(0.65))
                    .frame(width: 1)
                    .frame(minHeight: 70)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    AvatarView(name: store.memberName(for: note.authorID), seed: store.members.first(where: { $0.id == note.authorID })?.avatarSeed ?? "family", size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.memberName(for: note.authorID))
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.tealDark)
                        Text(note.message)
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(FCTheme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture(perform: openNote)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(note.displayDateText)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                        Menu {
                            Button("Apri dettaglio", action: openNote)
                            Button("Modifica nota", action: editNote)
                            if let attachment = note.attachmentName {
                                Button("Apri allegato") {
                                    openAttachment(attachment)
                                }
                            }
                            Button("Elimina nota", role: .destructive, action: deleteNote)
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                                .frame(width: 34, height: 28)
                        }
                    }
                }
                Button(action: openNote) {
                    StatusChip(title: note.category.rawValue, tint: FCTheme.tint(for: note.category), symbol: note.category.symbol)
                }
                .buttonStyle(.plain)
                if let attachment = note.attachmentName {
                    Button {
                        openAttachment(attachment)
                    } label: {
                        DocumentPill(name: attachment, tint: FCTheme.tint(for: note.category))
                    }
                    .buttonStyle(.plain)
                }
                Divider().overlay(FCTheme.border.opacity(0.45))
            }
            .padding(.bottom, 16)
        }
    }
}

private struct DiaryNoteDetailSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let note: CareNote
    @State private var selectedAttachment: DiaryAttachment?
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var currentNote: CareNote {
        store.notes.first { $0.id == note.id } ?? note
    }

    private var relatedTask: CareTask? {
        guard let relatedTaskID = currentNote.relatedTaskID else { return nil }
        return store.tasks.first { $0.id == relatedTaskID }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 14) {
                        FCIconBubble(
                            symbol: currentNote.category.symbol,
                            tint: FCTheme.tint(for: currentNote.category),
                            softTint: FCTheme.softTint(for: currentNote.category),
                            size: 58
                        )
                        VStack(alignment: .leading, spacing: 5) {
                            Text(currentNote.category.rawValue)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.tint(for: currentNote.category))
                            Text(store.memberName(for: currentNote.authorID))
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            Text(currentNote.displayDateText)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(FCTheme.mutedText)
                        }
                    }

                    Text(currentNote.message)
                        .font(.system(size: 21, weight: .semibold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fcCard(radius: 18)

                    VStack(spacing: 10) {
                        Button {
                            showEdit = true
                        } label: {
                            Label("Modifica nota", systemImage: "pencil")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(FCTheme.teal))
                        }
                        .buttonStyle(.plain)

                        Button {
                            showDeleteConfirm = true
                        } label: {
                            Label("Elimina nota", systemImage: "trash")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.coral)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                                .overlay(Capsule().stroke(FCTheme.coral.opacity(0.24), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(16)
                    .fcCard(radius: 18)

                    if let attachment = currentNote.attachmentName {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Allegato")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.tealDark)
                            Button {
                                selectedAttachment = DiaryAttachment(note: currentNote, fallbackName: attachment)
                            } label: {
                                DocumentPill(name: attachment, tint: FCTheme.tint(for: currentNote.category))
                            }
                            .buttonStyle(.plain)

                            FiloDocumentPreviewCard(
                                name: attachment,
                                detail: currentNote.message,
                                fileURL: currentNote.attachmentFileURL,
                                imageData: currentNote.attachmentImageData,
                                tint: FCTheme.tint(for: currentNote.category)
                            )
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if let relatedTask {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Compito collegato")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.tealDark)
                            DetailLine(symbol: "checklist", text: relatedTask.title)
                            DetailLine(symbol: "calendar", text: TaskDueDateText.string(for: relatedTask))
                            StatusChip(
                                title: relatedTask.status.rawValue,
                                tint: relatedTask.status == .done ? FCTheme.green : FCTheme.taskTint(relatedTask.priority),
                                symbol: relatedTask.status == .done ? "checkmark.circle" : "clock"
                            )
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fcCard(radius: 18)
                    }
                }
                .padding(20)
                .padding(.bottom, 28)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Nota di cura")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(FCTheme.background)
        .sheet(item: $selectedAttachment) { attachment in
            DiaryAttachmentSheet(attachment: attachment)
        }
        .sheet(isPresented: $showEdit) {
            DiaryNoteEditorSheet(note: currentNote)
                .environmentObject(store)
        }
        .confirmationDialog("Eliminare questa nota?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina nota", role: .destructive) {
                store.deleteCareNote(currentNote)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("La nota verra rimossa dalla bacheca.")
        }
    }
}

private struct DiaryNoteEditorSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let note: CareNote
    @State private var message: String
    @State private var category: CareCategory
    @State private var attachmentName: String

    init(note: CareNote) {
        self.note = note
        _message = State(initialValue: note.message)
        _category = State(initialValue: note.category)
        _attachmentName = State(initialValue: note.attachmentName ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        FCIconBubble(symbol: category.symbol, tint: FCTheme.tint(for: category), softTint: FCTheme.softTint(for: category), size: 56)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Modifica nota")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            Text("Sistema testo, categoria e allegato.")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(FCTheme.mutedText)
                        }
                    }

                    TextField("Aggiornamento", text: $message, axis: .vertical)
                        .font(.system(size: 17, weight: .medium))
                        .fcInputText()
                        .lineLimit(4...8)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))

                    Picker("Categoria", selection: $category) {
                        ForEach(store.spaceProfile.noteCategories(including: category).filter { $0 != .altro }) { category in
                            Label(category.rawValue, systemImage: category.symbol).tag(category)
                        }
                    }
                    .tint(FCTheme.teal)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))

                    TextField("Nome allegato", text: $attachmentName)
                        .font(.system(size: 16, weight: .medium))
                        .fcInputText()
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Modifica nota")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.updateCareNote(
                            noteID: note.id,
                            message: message,
                            category: category,
                            attachmentName: attachmentName
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }
}

private struct DiaryAttachmentSheet: View {
    @Environment(\.dismiss) private var dismiss
    let attachment: DiaryAttachment

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 14) {
                        FCIconBubble(
                            symbol: attachment.name.lowercased().contains("pdf") ? "doc.richtext" : "photo",
                            tint: FCTheme.tint(for: attachment.category),
                            softTint: FCTheme.softTint(for: attachment.category),
                            size: 62
                        )
                        VStack(alignment: .leading, spacing: 6) {
                            Text(attachment.name)
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(attachment.category.rawValue)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(FCTheme.tint(for: attachment.category))
                        }
                    }

                    FiloDocumentPreviewCard(
                        name: attachment.name,
                        detail: "Allegato collegato alla bacheca.",
                        fileURL: attachment.fileURL,
                        imageData: attachment.imageData,
                        tint: FCTheme.tint(for: attachment.category)
                    )
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Allegato")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }
}

private struct DiaryTaskDetailSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let taskID: UUID
    @Binding var notificationsEnabled: Bool
    @State private var comment = ""
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var task: CareTask? {
        store.tasks.first { $0.id == taskID }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                if let task {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .top, spacing: 14) {
                            FCIconBubble(
                                symbol: task.relatedCategory.symbol,
                                tint: FCTheme.tint(for: task.relatedCategory),
                                softTint: FCTheme.softTint(for: task.relatedCategory),
                                size: 58
                            )
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Compito")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.tint(for: task.relatedCategory))
                                Text(task.title)
                                    .font(.system(size: 25, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.text)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            DetailLine(symbol: "calendar", text: TaskDueDateText.string(for: task))
                            DetailLine(symbol: "person", text: "Assegnato a \(store.memberName(for: task.assignedTo))")
                            HStack(spacing: 8) {
                                StatusChip(title: task.status.rawValue, tint: task.status == .done ? FCTheme.green : FCTheme.taskTint(task.priority), symbol: task.status == .done ? "checkmark.circle" : "clock")
                                StatusChip(title: "\(task.priority.rawValue) priorità", tint: FCTheme.taskTint(task.priority), symbol: "flag")
                            }
                        }
                        .padding(16)
                        .fcCard(radius: 18)

                        Toggle("Notifiche attive", isOn: $notificationsEnabled)
                            .font(.system(size: 16, weight: .semibold))
                            .tint(FCTheme.teal)
                            .padding(16)
                            .fcCard(radius: 18)

                        VStack(spacing: 10) {
                            Button {
                                showEdit = true
                            } label: {
                                Label("Modifica compito", systemImage: "pencil")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(Capsule().fill(FCTheme.teal))
                            }
                            .buttonStyle(.plain)

                            Button {
                                showDeleteConfirm = true
                            } label: {
                                Label("Elimina compito", systemImage: "trash")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.coral)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                                    .overlay(Capsule().stroke(FCTheme.coral.opacity(0.24), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(16)
                        .fcCard(radius: 18)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Commenti")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.tealDark)

                            if task.comments.isEmpty {
                                Text("Nessun commento.")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(FCTheme.mutedText)
                            } else {
                                ForEach(task.comments, id: \.self) { comment in
                                    Text(comment)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(FCTheme.text)
                                        .padding(12)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(FCTheme.surface))
                                }
                            }

                            HStack(spacing: 10) {
                                TextField("Aggiungi commento", text: $comment)
                                    .font(.system(size: 16, weight: .medium))
                                    .fcInputText()
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FCTheme.surface))
                                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
                                Button {
                                    store.addTaskComment(task, comment: comment)
                                    comment = ""
                                } label: {
                                    Image(systemName: "paperplane.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 42, height: 42)
                                        .background(Circle().fill(FCTheme.teal))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                        .fcCard(radius: 18)

                        if task.status != .done {
                            Button {
                                store.markTaskDone(task)
                                dismiss()
                            } label: {
                                Label("Completa compito", systemImage: "checkmark")
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .background(Capsule().fill(FCTheme.teal))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 28)
                } else {
                    EmptyDiaryState()
                        .padding(20)
                }
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Dettaglio compito")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(FCTheme.background)
        .sheet(isPresented: $showEdit) {
            if let task {
                DiaryTaskEditorSheet(task: task)
                    .environmentObject(store)
            }
        }
        .confirmationDialog("Eliminare questo compito?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            if let task {
                Button("Elimina compito", role: .destructive) {
                    store.deleteCareTask(task)
                    dismiss()
                }
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Il compito verra rimosso dalla bacheca.")
        }
    }
}

private struct DiaryTaskEditorSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let task: CareTask
    @State private var title: String
    @State private var dueDate: Date
    @State private var assignee: UUID
    @State private var priority: TaskPriority
    @State private var status: TaskStatus
    @State private var category: CareCategory

    init(task: CareTask) {
        self.task = task
        _title = State(initialValue: task.title)
        _dueDate = State(initialValue: task.dueDate ?? TaskDueDateText.date(from: task.dueText))
        _assignee = State(initialValue: task.assignedTo)
        _priority = State(initialValue: task.priority)
        _status = State(initialValue: task.status)
        _category = State(initialValue: task.relatedCategory)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        FCIconBubble(symbol: category.symbol, tint: FCTheme.tint(for: category), softTint: FCTheme.softTint(for: category), size: 56)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Modifica compito")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            Text("Aggiorna responsabile, priorità e stato.")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(FCTheme.mutedText)
                        }
                    }

                    TextField("Titolo compito", text: $title, axis: .vertical)
                        .font(.system(size: 17, weight: .medium))
                        .fcInputText()
                        .lineLimit(2...5)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))

                    VStack(spacing: 14) {
                        HStack {
                            Label("Responsabile", systemImage: "person")
                            Spacer()
                            Picker("Responsabile", selection: $assignee) {
                                ForEach(store.members) { member in
                                    Text(member.name).tag(member.id)
                                }
                            }
                            .labelsHidden()
                            .tint(FCTheme.teal)
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        TaskSchedulePicker(selection: $dueDate)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Priorità", selection: $priority) {
                            ForEach(TaskPriority.allCases, id: \.self) { priority in
                                Text(priority.rawValue).tag(priority)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Stato", selection: $status) {
                            ForEach(TaskStatus.allCases, id: \.self) { status in
                                Text(status.rawValue).tag(status)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Categoria", selection: $category) {
                            ForEach(store.spaceProfile.noteCategories(including: category).filter { $0 != .altro }) { category in
                                Label(category.rawValue, systemImage: category.symbol).tag(category)
                            }
                        }
                        .tint(FCTheme.teal)
                    }
                    .font(.system(size: 16, weight: .medium))
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Modifica compito")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.updateCareTask(
                            taskID: task.id,
                            title: title,
                            dueText: TaskDueDateText.string(from: dueDate),
                            dueDate: dueDate,
                            assignedTo: assignee,
                            priority: priority,
                            status: status,
                            relatedCategory: category
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }
}

private struct ComposerCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Binding var draft: String
    @Binding var selectedCategory: CareCategory?
    @State private var destination: ComposerDestination?
    @State private var showPhotoCamera = false

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                TextField("Scrivi aggiornamento...", text: $draft, axis: .vertical)
                    .font(.system(size: 17, weight: .medium))
                    .fcInputText()
                    .lineLimit(1...3)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.6), lineWidth: 1))
                Button {
                    let message = draft.isEmpty ? "Visitata oggi, pressione ok." : draft
                    store.addQuickNote(message: message, category: selectedCategory ?? .salute)
                    draft = ""
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(FCTheme.teal))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 0) {
                ComposerButton(title: "Nota", symbol: "note.text", tint: FCTheme.teal) {
                    destination = .note
                }
                Divider().frame(height: 26)
                ComposerButton(title: "Foto", symbol: "camera", tint: FCTheme.green) {
                    showPhotoCamera = true
                }
            }
        }
        .padding(16)
        .fcCard()
        .sheet(item: $destination) { destination in
            ComposerDestinationSheet(destination: destination, selectedCategory: selectedCategory)
                .environmentObject(store)
        }
        .fullScreenCover(isPresented: $showPhotoCamera) {
            FiloCameraCaptureView { image in
                let message = draft.isEmpty ? "Foto aggiunta alla bacheca." : draft
                let fileName = "foto-bacheca.jpg"
                let saved = FiloDocumentStorage.saveImage(image, preferredName: fileName)
                store.addQuickNote(
                    message: message,
                    category: selectedCategory ?? .casa,
                    attachmentName: fileName,
                    attachmentFileURL: saved.fileURL,
                    attachmentImageData: saved.imageData
                )
                draft = ""
                showPhotoCamera = false
            } onCancel: {
                showPhotoCamera = false
            }
            .ignoresSafeArea()
        }
    }
}

private struct ComposerButton: View {
    let title: String
    let symbol: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
    }
}

private enum ComposerDestination: String, Identifiable {
    case note
    case photo
    case task

    var id: String { rawValue }
}

private struct ComposerDestinationSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let destination: ComposerDestination
    private let didPickCategory: Bool
    @State private var text = ""
    @State private var category: CareCategory
    @State private var assignee = FiloCuraSeed.annaID
    @State private var dueDate = TaskDueDateText.defaultDate()
    @State private var priority: TaskPriority = .medium
    @State private var showPhotoCamera = false
    @State private var capturedPhotoName = ""
    @State private var capturedPhotoURL: URL?
    @State private var capturedPhotoData: Data?

    init(destination: ComposerDestination, selectedCategory: CareCategory?) {
        self.destination = destination
        didPickCategory = selectedCategory != nil
        _category = State(initialValue: selectedCategory ?? .salute)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    FCIconBubble(symbol: symbol, tint: tint, softTint: tint.opacity(0.14), size: 56)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text(detail)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }
                }

                TextField(fieldPlaceholder, text: $text, axis: .vertical)
                    .font(.system(size: 16, weight: .medium))
                    .fcInputText()
                    .lineLimit(3...6)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.6), lineWidth: 1))

                if destination != .task {
                    Picker("Categoria", selection: $category) {
                        ForEach(store.spaceProfile.noteCategories(including: category).filter { $0 != .altro }) { category in
                            Label(category.rawValue, systemImage: category.symbol).tag(category)
                        }
                    }
                    .tint(FCTheme.teal)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
                }

                if destination == .task {
                    VStack(spacing: 14) {
                        HStack {
                            Label("Responsabile", systemImage: "person")
                            Spacer()
                            Picker("Responsabile", selection: $assignee) {
                                ForEach(store.members) { member in
                                    Text(member.name).tag(member.id)
                                }
                            }
                            .labelsHidden()
                            .tint(FCTheme.teal)
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        TaskSchedulePicker(selection: $dueDate)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Priorità", selection: $priority) {
                            ForEach(TaskPriority.allCases, id: \.self) { priority in
                                Text(priority.rawValue).tag(priority)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Categoria", selection: $category) {
                            ForEach(store.spaceProfile.noteCategories(including: category).filter { $0 != .altro }) { category in
                                Label(category.rawValue, systemImage: category.symbol).tag(category)
                            }
                        }
                        .tint(FCTheme.teal)
                    }
                    .font(.system(size: 16, weight: .medium))
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
                }

                if destination == .photo {
                    VStack(alignment: .leading, spacing: 10) {
                        Button {
                            showPhotoCamera = true
                        } label: {
                            Label(capturedPhotoData == nil ? "Scatta foto" : "Rifai foto", systemImage: "camera.fill")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(FCTheme.green))
                        }
                        .buttonStyle(.plain)

                        if capturedPhotoData != nil || capturedPhotoURL != nil {
                            FiloDocumentPreviewCard(
                                name: capturedPhotoName.isEmpty ? "foto-bacheca.jpg" : capturedPhotoName,
                                detail: "Foto pronta per la bacheca.",
                                fileURL: capturedPhotoURL,
                                imageData: capturedPhotoData,
                                tint: FCTheme.green
                            )
                        }
                    }
                }

                Button {
                    save()
                } label: {
                    Label(primaryAction, systemImage: "checkmark")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Capsule().fill(FCTheme.teal))
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(20)
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
            .onAppear {
                if text.isEmpty {
                    text = defaultText
                    if !didPickCategory {
                        category = store.spaceProfile.defaultNoteCategory
                    }
                    assignee = store.members.first { $0.id == store.currentUserID }?.id ?? store.members.first?.id ?? assignee
                }
            }
        }
        .presentationDetents([.medium, .large])
        .fullScreenCover(isPresented: $showPhotoCamera) {
            FiloCameraCaptureView { image in
                let fileName = "foto-bacheca.jpg"
                let saved = FiloDocumentStorage.saveImage(image, preferredName: fileName)
                capturedPhotoName = fileName
                capturedPhotoURL = saved.fileURL
                capturedPhotoData = saved.imageData
                showPhotoCamera = false
            } onCancel: {
                showPhotoCamera = false
            }
            .ignoresSafeArea()
        }
    }

    private var title: String {
        switch destination {
        case .note: "Nuova nota"
        case .photo: "Aggiungi foto"
        case .task: "Nuovo compito"
        }
    }

    private var detail: String {
        switch destination {
        case .note: "Scrivi un aggiornamento ordinato per la famiglia."
        case .photo: "Aggiungi una foto a supporto della bacheca."
        case .task: "Trasforma un aggiornamento in qualcosa da fare."
        }
    }

    private var fieldPlaceholder: String {
        switch destination {
        case .note: "Aggiornamento"
        case .photo: "Descrizione foto"
        case .task: "Titolo compito"
        }
    }

    private var primaryAction: String {
        switch destination {
        case .note: "Salva nota"
        case .photo: "Allega foto"
        case .task: "Crea compito"
        }
    }

    private var defaultText: String {
        switch destination {
        case .note: "Visitata oggi, pressione ok."
        case .photo: "Foto ricevuta da Olena."
        case .task: "Comprare farmaco terminato"
        }
    }

    private var symbol: String {
        switch destination {
        case .note: "note.text"
        case .photo: "camera.fill"
        case .task: "checkmark.circle"
        }
    }

    private var tint: Color {
        switch destination {
        case .note: FCTheme.teal
        case .photo: FCTheme.green
        case .task: FCTheme.amber
        }
    }

    private func save() {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? defaultText : text
        switch destination {
        case .note:
            store.addQuickNote(message: value, category: category)
        case .photo:
            store.addQuickNote(
                message: value,
                category: category,
                attachmentName: capturedPhotoName.isEmpty ? "foto-bacheca.jpg" : capturedPhotoName,
                attachmentFileURL: capturedPhotoURL,
                attachmentImageData: capturedPhotoData
            )
        case .task:
            store.addQuickTask(
                title: value,
                assignee: assignee,
                dueText: TaskDueDateText.string(from: dueDate),
                dueDate: dueDate,
                relatedCategory: category,
                priority: priority
            )
        }
        dismiss()
    }
}
