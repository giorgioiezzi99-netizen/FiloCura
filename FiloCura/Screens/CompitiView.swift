import SwiftUI

struct CompitiView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @State private var filter: TaskFilter = .today
    @State private var showNewTask = false
    @State private var selectedTask: CareTask?

    private var filteredTasks: [CareTask] {
        switch filter {
        case .today:
            store.openTasks.filter { TaskDueDateText.isDueToday($0) }
        case .open:
            store.tasks.filter { $0.status != .done }
        case .mine:
            store.tasks.filter { $0.assignedTo == store.currentUserID && $0.status != .done }
        case .done:
            store.tasks.filter { $0.status == .done }
        }
    }

    var body: some View {
        FiloScreen(
            title: "Compiti",
            subtitle: "Chi fa cosa, entro quando",
            trailing: AnyView(HeaderIconButton(symbol: "plus") { showNewTask = true }),
            showsAreaSwitcher: true
        ) {
            HStack(spacing: 12) {
                MetricCard(title: "Oggi", value: "\(store.openTasks.filter { TaskDueDateText.isDueToday($0) }.count)", symbol: "calendar.badge.clock", tint: FCTheme.teal)
                MetricCard(title: "Aperti", value: "\(store.openTasks.count)", symbol: "checklist", tint: FCTheme.coral)
                MetricCard(title: "Alta priorità", value: "\(store.openTasks.filter { $0.priority == .high }.count)", symbol: "flag.fill", tint: FCTheme.amber)
            }

            if store.tasks.isEmpty {
                FirstUseTipCard(
                    title: "Crea il primo compito",
                    detail: "Assegna cosa fare, a chi, entro quando e con quale priorità. Home mostrera solo quelli di oggi.",
                    symbol: "checklist",
                    tint: FCTheme.amber,
                    actionTitle: "Aggiungi compito",
                    action: {
                    showNewTask = true
                    }
                )
            }

            FiloSegmentedControl(options: TaskFilter.allCases, selection: $filter) { $0.rawValue }

            VStack(spacing: 14) {
                if filteredTasks.isEmpty {
                    EmptyTaskList(filter: filter)
                } else {
                    ForEach(filteredTasks) { task in
                        TaskDetailCard(task: task) {
                            selectedTask = task
                        }
                    }
                }
            }

            SectionTitle(title: "Attività sui compiti")
            VStack(spacing: 12) {
                if taskActivityNotes.isEmpty {
                    EmptyTaskActivity()
                } else {
                    ForEach(taskActivityNotes) { note in
                        MiniTaskActivity(note: note)
                    }
                }
            }
        }
        .sheet(isPresented: $showNewTask) {
            NewTaskSheet()
                .environmentObject(store)
        }
        .sheet(item: $selectedTask) { task in
            CompitiTaskDetailSheet(task: task)
                .environmentObject(store)
        }
    }

    private var taskActivityNotes: [CareNote] {
        Array(store.notes
            .filter { $0.message.localizedCaseInsensitiveContains("compito") || $0.relatedTaskID != nil }
            .prefix(3))
    }
}

private enum TaskFilter: String, CaseIterable, Identifiable {
    case today = "Oggi"
    case open = "Aperti"
    case mine = "Assegnati a me"
    case done = "Completati"
    var id: String { rawValue }
}

private struct EmptyTaskList: View {
    let filter: TaskFilter

    private var title: String {
        switch filter {
        case .today: "Nessun compito oggi"
        case .open: "Nessun compito aperto"
        case .mine: "Nessun compito assegnato a te"
        case .done: "Nessun compito completato"
        }
    }

    private var detail: String {
        switch filter {
        case .today:
            "I compiti di domani o dei prossimi giorni restano nella lista Aperti."
        default:
            "Quando aggiungi un compito, puoi seguirlo per priorità, responsabile e scadenza."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            FCIconBubble(symbol: "checklist", tint: FCTheme.mutedText, softTint: FCTheme.surface, size: 48)
            Text(title)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.text)
            Text(detail)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(FCTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .fcCard(radius: 18)
    }
}

private struct EmptyTaskActivity: View {
    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            FCIconBubble(symbol: "bubble.left.and.text.bubble.right", tint: FCTheme.mutedText, softTint: FCTheme.surface, size: 46)
            VStack(alignment: .leading, spacing: 5) {
                Text("Nessuna attività sui compiti")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("Quando crei, commenti o completi un compito, gli aggiornamenti appariranno qui.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fcCard(radius: 18)
    }
}

private struct TaskDetailCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let task: CareTask
    let open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                FCIconBubble(
                    symbol: task.relatedCategory.symbol,
                    tint: FCTheme.tint(for: task.relatedCategory),
                    softTint: FCTheme.softTint(for: task.relatedCategory),
                    size: 56
                )
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .top) {
                        Text(task.title)
                            .font(.system(size: 21, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .layoutPriority(1)
                        Spacer()
                        StatusChip(title: task.status.rawValue, tint: task.status == .done ? FCTheme.green : FCTheme.taskTint(task.priority), symbol: task.status == .done ? "checkmark.circle" : "clock")
                        Button(action: open) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(FCTheme.teal)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(FCTheme.tealSoft))
                        }
                        .buttonStyle(.plain)
                    }
                    DetailLine(symbol: "calendar", text: TaskDueDateText.string(for: task))
                    DetailLine(symbol: "person", text: "Assegnato a \(store.memberName(for: task.assignedTo))")
                    HStack(spacing: 8) {
                        StatusChip(title: "\(task.priority.rawValue) priorità", tint: FCTheme.taskTint(task.priority), symbol: "flag")
                        StatusChip(title: "\(task.comments.count) commenti", tint: FCTheme.teal, symbol: "bubble.left")
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !task.comments.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(task.comments.prefix(2), id: \.self) { comment in
                        Text(comment)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(FCTheme.surface))
                    }
                }
            }

            HStack {
                MemberStack(members: store.members.filter { $0.id == task.assignedTo }, maxVisible: 1)
                Spacer()
                Button(action: open) {
                    Label("Dettaglio", systemImage: "rectangle.and.text.magnifyingglass")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(FCTheme.tealDark)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(FCTheme.tealSoft))
                }
                .buttonStyle(.plain)
                if task.status != .done {
                    Button {
                        store.markTaskDone(task)
                    } label: {
                        Label("Completa", systemImage: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(FCTheme.teal))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .fcCard()
    }
}

private struct CompitiTaskDetailSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let task: CareTask
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var currentTask: CareTask? {
        store.tasks.first { $0.id == task.id }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    if let currentTask {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(alignment: .top, spacing: 14) {
                                FCIconBubble(
                                    symbol: currentTask.relatedCategory.symbol,
                                    tint: FCTheme.tint(for: currentTask.relatedCategory),
                                    softTint: FCTheme.softTint(for: currentTask.relatedCategory),
                                    size: 62
                                )
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(currentTask.title)
                                        .font(.system(size: 25, weight: .bold, design: .rounded))
                                        .foregroundStyle(FCTheme.text)
                                        .fixedSize(horizontal: false, vertical: true)
                                    HStack(spacing: 8) {
                                        StatusChip(title: currentTask.status.rawValue, tint: currentTask.status == .done ? FCTheme.green : FCTheme.taskTint(currentTask.priority), symbol: currentTask.status == .done ? "checkmark.circle" : "clock")
                                        StatusChip(title: "\(currentTask.priority.rawValue) priorità", tint: FCTheme.taskTint(currentTask.priority), symbol: "flag")
                                    }
                                }
                                Spacer()
                            }

                            DetailLine(symbol: "calendar", text: TaskDueDateText.string(for: currentTask))
                            DetailLine(symbol: "person", text: "Assegnato a \(store.memberName(for: currentTask.assignedTo))")
                            DetailLine(symbol: "tag", text: currentTask.relatedCategory.rawValue)

                            if !currentTask.comments.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Commenti")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                        .foregroundStyle(FCTheme.text)
                                    ForEach(currentTask.comments, id: \.self) { comment in
                                        Text(comment)
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundStyle(FCTheme.mutedText)
                                            .padding(12)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(FCTheme.background))
                                    }
                                }
                            }
                        }
                        .padding(18)
                        .fcCard()

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Azioni")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)

                            if currentTask.status != .done {
                                Button {
                                    store.markTaskDone(currentTask)
                                } label: {
                                    Label("Completa compito", systemImage: "checkmark.circle.fill")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(Capsule().fill(FCTheme.teal))
                                }
                                .buttonStyle(.plain)
                            }

                            HStack(spacing: 10) {
                                Button {
                                    showEdit = true
                                } label: {
                                    Label("Modifica", systemImage: "pencil")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(FCTheme.tealDark)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(Capsule().fill(FCTheme.tealSoft))
                                }
                                .buttonStyle(.plain)

                                Button(role: .destructive) {
                                    showDeleteConfirm = true
                                } label: {
                                    Label("Elimina", systemImage: "trash")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(FCTheme.coral)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(Capsule().fill(FCTheme.coral.opacity(0.12)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(18)
                        .fcCard()
                    } else {
                        HStack(spacing: 12) {
                            FCIconBubble(symbol: "tray", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 48)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Compito non trovato")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.text)
                                Text("Potrebbe essere stato eliminato.")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(FCTheme.mutedText)
                            }
                        }
                        .padding(18)
                        .fcCard()
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Dettaglio compito")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            if let currentTask {
                CompitiTaskEditorSheet(task: currentTask)
                    .environmentObject(store)
            }
        }
        .confirmationDialog("Eliminare questo compito?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            if let currentTask {
                Button("Elimina compito", role: .destructive) {
                    store.deleteCareTask(currentTask)
                    dismiss()
                }
            }
            Button("Annulla", role: .cancel) {}
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(FCTheme.background)
    }
}

private struct MiniTaskActivity: View {
    @EnvironmentObject private var store: FiloCuraStore
    let note: CareNote

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarView(name: store.memberName(for: note.authorID), seed: store.members.first(where: { $0.id == note.authorID })?.avatarSeed ?? "family", size: 42)
            VStack(alignment: .leading, spacing: 4) {
                Text(store.memberName(for: note.authorID))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                Text(note.message)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FCTheme.text)
                Text(note.dateText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
            }
            Spacer()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
    }
}

private struct NewTaskSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var dueDate = TaskDueDateText.defaultDate()
    @State private var assignee = FiloCuraSeed.marcoID
    @State private var priority: TaskPriority = .medium
    @State private var category: CareCategory = .casa

    var body: some View {
        NavigationStack {
            Form {
                TaskTitleEditor(text: $title, placeholder: "Es. Prenotare visita cardiologica")
                TaskSchedulePicker(selection: $dueDate)
                Picker("Assegnato a", selection: $assignee) {
                    ForEach(store.members) { member in
                        Text(member.name).tag(member.id)
                    }
                }
                Picker("Priorità", selection: $priority) {
                    ForEach(TaskPriority.allCases, id: \.self) { priority in
                        Text(priority.rawValue).tag(priority)
                    }
                }
                Picker("Area", selection: $category) {
                    ForEach(store.spaceProfile.noteCategories(including: category)) { category in
                        Label(category.rawValue, systemImage: category.symbol).tag(category)
                    }
                }
            }
            .fcKeyboardDismissal()
            .onAppear {
                assignee = store.members.first { $0.id == store.currentUserID }?.id ?? store.members.first?.id ?? assignee
            }
            .navigationTitle("Nuovo compito")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.addQuickTask(title: cleanedTitle.isEmpty ? "Nuovo compito" : cleanedTitle, assignee: assignee, dueText: TaskDueDateText.string(from: dueDate), dueDate: dueDate, relatedCategory: category, priority: priority)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.large])
    }
}

private struct CompitiTaskEditorSheet: View {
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
            Form {
                TaskTitleEditor(text: $title, placeholder: "Titolo compito")
                TaskSchedulePicker(selection: $dueDate)
                Picker("Assegnato a", selection: $assignee) {
                    ForEach(store.members) { member in
                        Text(member.name).tag(member.id)
                    }
                }
                Picker("Priorità", selection: $priority) {
                    ForEach(TaskPriority.allCases, id: \.self) { priority in
                        Text(priority.rawValue).tag(priority)
                    }
                }
                Picker("Stato", selection: $status) {
                    ForEach(TaskStatus.allCases, id: \.self) { status in
                        Text(status.rawValue).tag(status)
                    }
                }
                Picker("Area", selection: $category) {
                    ForEach(store.spaceProfile.noteCategories(including: category)) { category in
                        Label(category.rawValue, systemImage: category.symbol).tag(category)
                    }
                }
            }
            .fcKeyboardDismissal()
            .navigationTitle("Modifica compito")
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
        .presentationDetents([.medium, .large])
    }
}

private struct TaskTitleEditor: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Compito", systemImage: "checklist")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.text)

            TextField(placeholder, text: $text, axis: .vertical)
                .font(.system(size: 21, weight: .semibold, design: .rounded))
                .foregroundStyle(FCTheme.text)
                .lineLimit(1...3)
                .textInputAutocapitalization(.sentences)
                .submitLabel(.done)
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.65), lineWidth: 1))
        }
        .padding(.vertical, 4)
    }
}
