import SwiftUI
import UniformTypeIdentifiers

struct DashboardView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Binding var selectedTab: AppTab
    let openAddHub: () -> Void
    @AppStorage(FiloFirstRunKeys.homeGuideDismissed) private var homeGuideDismissed = false
    @State private var showNotifications = false
    @State private var selectedNote: CareNote?

    var body: some View {
        FiloScreen(
            title: "FiloCura",
            trailing: AnyView(
                HStack(spacing: 10) {
                    HeaderIconButton(symbol: "plus") {
                        openAddHub()
                    }
                    HeaderIconButton(symbol: "bell", badge: store.unreadNotificationCount) {
                        showNotifications = true
                    }
                    HeaderIconButton(symbol: "person.2.fill") {
                        selectedTab = .members
                    }
                }
            ),
            usesBrandLogo: true
        ) {
            HStack(alignment: .firstTextBaseline) {
                Text("Oggi")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Spacer()
                Button {
                    selectedTab = .agenda
                } label: {
                    Label("Vedi calendario", systemImage: "calendar")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(FCTheme.teal)
                }
            }

            if shouldShowSetupGuide {
                HomeSetupGuideCard(items: setupGuideItems) { item in
                    selectedTab = item.tab
                } dismiss: {
                    homeGuideDismissed = true
                }
            }

            VStack(spacing: 14) {
                if !store.todayMedications.isEmpty {
                    DashboardMedicationPriorityCard {
                        selectedTab = .medications
                    }
                }

                if let nextAppointment = firstAppointmentToday {
                    DashboardEventCard(event: nextAppointment) {
                        selectedTab = .agenda
                    }
                }

                if !sortedTodayOpenTasks.isEmpty {
                    DashboardTasksTodayCard(tasks: sortedTodayOpenTasks) { task in
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                            store.markTaskDone(task)
                        }
                    } openTasks: {
                        selectedTab = .tasks
                    }
                }

                if let note = store.notes.first {
                    DashboardNoteCard(note: note) {
                        selectedTab = .diary
                    }
                }

                DashboardExpensesCard {
                    selectedTab = .expenses
                }
            }

            SectionTitle(title: "Ultime note", actionTitle: "Apri diario") {
                selectedTab = .diary
            }

            VStack(spacing: 12) {
                if store.notes.isEmpty {
                    FirstUseTipCard(
                        title: "Il diario e ancora vuoto",
                        detail: "Quando qualcuno aggiunge una nota, una foto o completa un compito, gli aggiornamenti appariranno qui.",
                        symbol: "text.bubble",
                        tint: FCTheme.teal,
                        actionTitle: "Apri diario",
                        action: {
                            selectedTab = .diary
                        }
                    )
                } else {
                    ForEach(store.notes.prefix(3)) { note in
                        MiniActivityRow(note: note) {
                            selectedNote = note
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showNotifications) {
            NotificationsSheet(selectedTab: $selectedTab)
                .environmentObject(store)
        }
        .sheet(item: $selectedNote) { note in
            CareNoteDetailSheet(note: note)
                .environmentObject(store)
        }
    }

    private var setupGuideItems: [HomeSetupGuideItem] {
        [
            HomeSetupGuideItem(
                title: "Completa profilo",
                detail: store.person.name == "Persona assistita" ? "Aggiungi nome, eta e dati essenziali." : store.person.name,
                symbol: "person.text.rectangle",
                tint: FCTheme.teal,
                isDone: store.person.name != "Persona assistita",
                tab: .members
            ),
            HomeSetupGuideItem(
                title: "Aggiungi farmaco",
                detail: "Inserisci terapia, frequenza e orari.",
                symbol: "pills.fill",
                tint: FCTheme.coral,
                isDone: !store.medications.isEmpty,
                tab: .medications
            ),
            HomeSetupGuideItem(
                title: "Prima visita",
                detail: "Salva il prossimo appuntamento importante.",
                symbol: "calendar",
                tint: FCTheme.amber,
                isDone: !AgendaCalendar.visibleEvents(store.events).isEmpty,
                tab: .agenda
            ),
            HomeSetupGuideItem(
                title: "Carica documento",
                detail: "Foto, PDF, ricette o referti nel Fascicolo.",
                symbol: "folder.fill",
                tint: FCTheme.blue,
                isDone: !store.doctorDocuments.isEmpty || !store.personDocuments.isEmpty,
                tab: .folder
            ),
            HomeSetupGuideItem(
                title: "Invita famiglia",
                detail: "Aggiungi chi ti aiuta nella cura.",
                symbol: "person.2.fill",
                tint: FCTheme.green,
                isDone: store.members.count > 1,
                tab: .members
            )
        ]
    }

    private var shouldShowSetupGuide: Bool {
        !homeGuideDismissed && setupGuideItems.contains { !$0.isDone }
    }

    private var firstAppointmentToday: CareEvent? {
        AgendaCalendar
            .events(AgendaCalendar.visibleEvents(store.events), on: AgendaCalendar.referenceDate)
            .sorted { lhs, rhs in
                if lhs.timeText != rhs.timeText {
                    return lhs.timeText < rhs.timeText
                }
                return lhs.title < rhs.title
            }
            .first
    }

    private var todayOpenTasks: [CareTask] {
        store.openTasks.filter(isDueToday)
    }

    private var sortedTodayOpenTasks: [CareTask] {
        todayOpenTasks
            .sorted { lhs, rhs in
                if priorityRank(lhs.priority) != priorityRank(rhs.priority) {
                    return priorityRank(lhs.priority) < priorityRank(rhs.priority)
                }
                if statusRank(lhs.status) != statusRank(rhs.status) {
                    return statusRank(lhs.status) < statusRank(rhs.status)
                }
                return lhs.title < rhs.title
            }
    }

    private func isDueToday(_ task: CareTask) -> Bool {
        if let dueDate = task.dueDate {
            return Calendar.current.isDateInToday(dueDate)
        }

        let dueText = task.dueText.lowercased()
        let todayWords = [
            "oggi",
            "stamattina",
            "stasera",
            "questo pomeriggio",
            "questa sera"
        ]
        return todayWords.contains { dueText.localizedCaseInsensitiveContains($0) }
    }

    private func priorityRank(_ priority: TaskPriority) -> Int {
        switch priority {
        case .high: 0
        case .medium: 1
        case .low: 2
        }
    }

    private func statusRank(_ status: TaskStatus) -> Int {
        switch status {
        case .inProgress: 0
        case .open: 1
        case .done: 2
        }
    }
}

private struct HomeSetupGuideItem: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
    let symbol: String
    let tint: Color
    let isDone: Bool
    let tab: AppTab
}

private struct HomeSetupGuideCard: View {
    let items: [HomeSetupGuideItem]
    let open: (HomeSetupGuideItem) -> Void
    let dismiss: () -> Void

    private var completedCount: Int {
        items.filter(\.isDone).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                FCIconBubble(symbol: "sparkles", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Primi passi")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("\(completedCount)/\(items.count) completati. Parti dalle cose piu urgenti, il resto puo aspettare.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button(action: dismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(FCTheme.mutedText)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(FCTheme.surface))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Nascondi primi passi")
            }

            VStack(spacing: 8) {
                ForEach(items) { item in
                    Button {
                        open(item)
                    } label: {
                        HStack(spacing: 11) {
                            Image(systemName: item.isDone ? "checkmark.circle.fill" : item.symbol)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(item.isDone ? FCTheme.green : item.tint)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill((item.isDone ? FCTheme.green : item.tint).opacity(0.13)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.text)
                                Text(item.detail)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(FCTheme.mutedText)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(item.isDone ? FCTheme.greenSoft.opacity(0.45) : FCTheme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke((item.isDone ? FCTheme.green : FCTheme.border).opacity(0.28), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(17)
        .fcCard(radius: 22)
    }
}

private struct DashboardEventCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let event: CareEvent
    let openAgenda: () -> Void

    var body: some View {
        Button(action: openAgenda) {
            HStack(spacing: 16) {
                FCIconBubble(symbol: event.category.symbol, tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 64)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Primo appuntamento")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.teal)
                    Text(event.title)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(event.category.rawValue)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(FCTheme.text)
                    DetailLine(symbol: "clock", text: "\(event.dateText), \(event.timeText)")
                    DetailLine(symbol: "mappin.and.ellipse", text: event.location)
                    StatusChip(title: "\(event.priority.rawValue) priorita", tint: FCTheme.taskTint(event.priority), symbol: "flag.fill")
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
            }
            .padding(18)
            .fcCard()
        }
        .buttonStyle(.plain)
    }
}

private struct DashboardMedicationPriorityCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let openFarmaci: () -> Void

    private var medications: [Medication] {
        store.todayMedications.sorted { lhs, rhs in
            let lhsPriority = priority(for: lhs.todayStatus)
            let rhsPriority = priority(for: rhs.todayStatus)

            if lhsPriority != rhsPriority {
                return lhsPriority < rhsPriority
            }

            if lhs.timeText != rhs.timeText {
                return lhs.timeText < rhs.timeText
            }

            return lhs.name < rhs.name
        }
    }

    private var leadingMedicationID: UUID? {
        medications.first?.id
    }

    private var attentionCount: Int {
        pendingCount + missedCount
    }

    private var pendingCount: Int {
        store.todayMedications.filter { $0.todayStatus == .pending }.count
    }

    private var missedCount: Int {
        store.todayMedications.filter { $0.todayStatus == .missed }.count
    }

    private var takenCount: Int {
        store.todayMedications.filter { $0.todayStatus == .taken }.count
    }

    private var nextMedication: Medication? {
        let pending = medications.first { $0.todayStatus == .pending }
        return pending ?? medications.first { $0.todayStatus == .missed }
    }

    private var headlineText: String {
        if attentionCount == 0 {
            return "Tutto preso"
        }
        return "\(attentionCount) da prendere"
    }

    private var detailText: String {
        if let nextMedication {
            return "Prossimo: \(nextMedication.name) · \(nextMedication.timeText)"
        }
        return "\(takenCount) \(takenCount == 1 ? "dose presa" : "dosi prese") oggi"
    }

    private var summaryTint: Color {
        if missedCount > 0 { return FCTheme.teal }
        if pendingCount > 0 { return FCTheme.teal }
        return FCTheme.green
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Farmaci di oggi")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Spacer()
                Button("Vedi tutti", action: openFarmaci)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
            }

            Button(action: openFarmaci) {
                HStack(spacing: 14) {
                    FCIconBubble(symbol: "pills", tint: summaryTint, softTint: FCTheme.tealSoft, size: 52)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(headlineText)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(summaryTint)
                        Text(detailText)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    .layoutPriority(1)

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(FCTheme.mutedText)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(Array(medications.enumerated()), id: \.element.id) { index, medication in
                            DashboardMedicationDoseTile(
                                medication: medication,
                                index: index,
                                count: medications.count
                            )
                            .environmentObject(store)
                            .id(medication.id)
                        }
                    }
                    .padding(.vertical, 2)
                    .padding(.trailing, 2)
                    .animation(.spring(response: 0.34, dampingFraction: 0.86), value: medications.map(\.id))
                }
                .onChange(of: leadingMedicationID) { _, newValue in
                    guard let newValue else { return }
                    DispatchQueue.main.async {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                            proxy.scrollTo(newValue, anchor: .leading)
                        }
                    }
                }
            }
        }
        .padding(18)
        .fcCard(radius: 22)
    }

    private func priority(for status: MedicationDoseStatus) -> Int {
        switch status {
        case .pending: 0
        case .missed: 1
        case .taken: 2
        }
    }
}

private struct DashboardMedicationDoseTile: View {
    @EnvironmentObject private var store: FiloCuraStore
    let medication: Medication
    let index: Int
    let count: Int

    private var tint: Color {
        switch medication.todayStatus {
        case .pending: FCTheme.amber
        case .taken: FCTheme.green
        case .missed: FCTheme.coral
        }
    }

    private var softTint: Color {
        switch medication.todayStatus {
        case .pending: FCTheme.amberSoft
        case .taken: FCTheme.tealSoft
        case .missed: FCTheme.coralSoft
        }
    }

    private var periodSymbol: String {
        guard let hour = Int(medication.timeText.prefix(2)) else { return "sun.max" }
        return hour >= 19 ? "moon" : "sun.max"
    }

    private var isHighlighted: Bool {
        medication.todayStatus == .pending || medication.todayStatus == .missed
    }

    private var statusIcon: String {
        switch medication.todayStatus {
        case .pending: "circle"
        case .taken: "checkmark.circle.fill"
        case .missed: "exclamationmark.triangle.fill"
        }
    }

    private var statusTitle: String {
        switch medication.todayStatus {
        case .pending: "Segna"
        case .taken: "Presa"
        case .missed: "Segna"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            DoseRailSegment(
                tint: tint,
                isCompleted: medication.todayStatus == .taken,
                showLeft: index > 0,
                showRight: index < count - 1
            )

            HStack(spacing: 6) {
                Text(medication.timeText)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                Image(systemName: periodSymbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(periodSymbol == "moon" ? FCTheme.mutedText : FCTheme.amber)
            }

            Text(medication.name)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            Text(medication.dosage)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(FCTheme.mutedText)
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            Spacer(minLength: 0)

            Button {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    store.toggleMedication(medication)
                }
            } label: {
                if medication.todayStatus == .pending {
                    Image(systemName: statusIcon)
                        .font(.system(size: 25, weight: .semibold))
                        .foregroundStyle(FCTheme.border)
                        .frame(width: 44, height: 38, alignment: .leading)
                } else {
                    Label(statusTitle, systemImage: medication.todayStatus == .taken ? "checkmark" : "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(medication.todayStatus == .taken ? .white : FCTheme.coral)
                        .padding(.horizontal, medication.todayStatus == .taken ? 14 : 11)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(medication.todayStatus == .taken ? FCTheme.teal : FCTheme.coralSoft))
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(medication.name), \(medication.todayStatus.rawValue)")
        }
        .padding(12)
        .frame(width: 136, height: 168, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isHighlighted ? softTint.opacity(0.66) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isHighlighted ? tint.opacity(0.16) : Color.clear, lineWidth: 1)
        )
    }
}

private struct DoseRailSegment: View {
    let tint: Color
    let isCompleted: Bool
    let showLeft: Bool
    let showRight: Bool

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(showLeft ? tint.opacity(isCompleted ? 0.75 : 0.35) : Color.clear)
                .frame(height: 2)
            ZStack {
                Circle()
                    .fill(FCTheme.surface)
                    .frame(width: 20, height: 20)
                    .overlay(Circle().stroke(tint.opacity(0.35), lineWidth: 2))
                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 15, height: 15)
                        .background(Circle().fill(tint))
                } else {
                    Circle()
                        .fill(tint)
                        .frame(width: 8, height: 8)
                }
            }
            Rectangle()
                .fill(showRight ? FCTheme.border.opacity(0.75) : Color.clear)
                .frame(height: 2)
        }
        .frame(height: 22)
    }
}

private struct DashboardTasksTodayCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let tasks: [CareTask]
    let complete: (CareTask) -> Void
    let openTasks: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Button(action: openTasks) {
                HStack(spacing: 12) {
                    FCIconBubble(symbol: "checklist", tint: FCTheme.amber, softTint: FCTheme.amberSoft, size: 52)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Da fare oggi")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.amber)
                        Text("\(tasks.count) \(tasks.count == 1 ? "compito" : "compiti") da completare")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(FCTheme.mutedText)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(FCTheme.amber)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(FCTheme.amberSoft))
                }
            }
            .buttonStyle(.plain)

            VStack(spacing: 10) {
                ForEach(tasks) { task in
                    DashboardTodayTaskRow(task: task) {
                        complete(task)
                    } openTasks: {
                        openTasks()
                    }
                    if task.id != tasks.last?.id {
                        Divider()
                            .overlay(FCTheme.border.opacity(0.45))
                    }
                }
            }
        }
        .padding(18)
        .fcCard()
    }
}

private struct DashboardTodayTaskRow: View {
    @EnvironmentObject private var store: FiloCuraStore
    let task: CareTask
    let complete: () -> Void
    let openTasks: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Button(action: openTasks) {
                HStack(alignment: .top, spacing: 11) {
                    ZStack {
                        Circle()
                            .fill(FCTheme.taskTint(task.priority).opacity(0.13))
                        Image(systemName: taskIcon)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(FCTheme.taskTint(task.priority))
                    }
                    .frame(width: 38, height: 38)

                    VStack(alignment: .leading, spacing: 7) {
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Text(task.title)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            PriorityBadge(priority: task.priority)
                        }

                        HStack(spacing: 8) {
                            Label(task.dueText, systemImage: "clock")
                            Label(store.memberName(for: task.assignedTo), systemImage: "person.fill")
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(FCTheme.mutedText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    }
                }
            }
            .buttonStyle(.plain)

            Button(action: complete) {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(FCTheme.green)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(FCTheme.greenSoft))
                    .overlay(Circle().stroke(FCTheme.green.opacity(0.18), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Completa \(task.title)")
        }
        .padding(.vertical, 2)
    }

    private var taskIcon: String {
        switch task.priority {
        case .high: "exclamationmark"
        case .medium: "checklist"
        case .low: "checkmark"
        }
    }
}

private struct DashboardNoteCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let note: CareNote
    let openDiary: () -> Void

    var body: some View {
        Button(action: openDiary) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    FCIconBubble(
                        symbol: note.category.symbol,
                        tint: FCTheme.tint(for: note.category),
                        softTint: FCTheme.softTint(for: note.category),
                        size: 52
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Ultima nota")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.tint(for: note.category))
                        Text(note.category.rawValue)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(FCTheme.mutedText)
                    }
                    Spacer()
                    HStack(spacing: 5) {
                        Text("Diario")
                            .font(.system(size: 14, weight: .bold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(FCTheme.teal)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(FCTheme.tealSoft))
                }

                Text(note.message)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    AvatarView(name: store.memberName(for: note.authorID), seed: store.members.first(where: { $0.id == note.authorID })?.avatarSeed ?? "family", size: 32)
                    Text(store.memberName(for: note.authorID))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(FCTheme.text)
                    Text(note.dateText)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(FCTheme.mutedText)
                    Spacer()
                    if let attachment = note.attachmentName {
                        Image(systemName: "paperclip")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.tint(for: note.category))
                            .accessibilityLabel("Allegato: \(attachment)")
                    }
                }
            }
            .padding(18)
            .fcCard()
        }
        .buttonStyle(.plain)
    }
}

private struct DashboardExpensesCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let openExpenses: () -> Void

    var body: some View {
        Button(action: openExpenses) {
            HStack(spacing: 16) {
                FCIconBubble(symbol: "wallet.pass.fill", tint: FCTheme.green, softTint: FCTheme.greenSoft, size: 64)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Spese del mese")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.green)
                    Text(store.monthlyTotal.euro)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("Da rimborsare: \(store.pendingReimbursementTotal.euro)")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
                Spacer()
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach([0.45, 0.62, 0.80, 1.0], id: \.self) { height in
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(FCTheme.green.opacity(0.38 + height * 0.35))
                            .frame(width: 14, height: CGFloat(54 * height))
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(FCTheme.green)
            }
            .padding(18)
            .fcCard()
        }
        .buttonStyle(.plain)
    }
}

private struct MiniActivityRow: View {
    @EnvironmentObject private var store: FiloCuraStore
    let note: CareNote
    let openNote: () -> Void

    var body: some View {
        Button(action: openNote) {
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(FCTheme.tint(for: note.category))
                    .frame(width: 4)
                    .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 8) {
                        AvatarView(name: store.memberName(for: note.authorID), seed: store.members.first(where: { $0.id == note.authorID })?.avatarSeed ?? "family", size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.memberName(for: note.authorID))
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            Text(note.dateText)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(FCTheme.mutedText)
                        }
                        Spacer()
                        StatusChip(title: note.category.rawValue, tint: FCTheme.tint(for: note.category), symbol: nil)
                    }

                    Text(note.message)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)

                    if let attachment = note.attachmentName {
                        HStack(spacing: 6) {
                            Image(systemName: "paperclip")
                                .font(.system(size: 13, weight: .bold))
                            Text(attachment)
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(FCTheme.tint(for: note.category))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(FCTheme.softTint(for: note.category)))
                    }
                }
            }
            .padding(15)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Apri nota di \(store.memberName(for: note.authorID))")
    }
}

private struct PriorityBadge: View {
    let priority: TaskPriority

    var body: some View {
        Text(priority.rawValue)
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(FCTheme.taskTint(priority))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Capsule().fill(FCTheme.taskTint(priority).opacity(0.12)))
            .overlay(Capsule().stroke(FCTheme.taskTint(priority).opacity(0.24), lineWidth: 1))
    }
}

private struct CompactInfoPill: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.76)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(FCTheme.mutedText)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Capsule().fill(FCTheme.background))
        .overlay(Capsule().stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
    }
}

private struct CareNoteDetailSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let note: CareNote

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 14) {
                        FCIconBubble(
                            symbol: note.category.symbol,
                            tint: FCTheme.tint(for: note.category),
                            softTint: FCTheme.softTint(for: note.category),
                            size: 58
                        )
                        VStack(alignment: .leading, spacing: 5) {
                            Text(note.category.rawValue)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.tint(for: note.category))
                            Text(store.memberName(for: note.authorID))
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            Text(note.dateText)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(FCTheme.mutedText)
                        }
                    }

                    Text(note.message)
                        .font(.system(size: 21, weight: .semibold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fcCard(radius: 18)

                    if let attachment = note.attachmentName {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Allegato")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.tealDark)
                            DocumentPill(name: attachment, tint: FCTheme.tint(for: note.category))

                            FiloDocumentPreviewCard(
                                name: attachment,
                                detail: note.message,
                                fileURL: note.attachmentFileURL,
                                imageData: note.attachmentImageData,
                                tint: FCTheme.tint(for: note.category)
                            )
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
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
    }
}

struct QuickActionSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let action: QuickAction

    @State private var title = ""
    @State private var detail = ""
    @State private var amount = "38,90"
    @State private var expenseDate = AgendaCalendar.referenceDate
    @State private var taskDueDate = TaskDueDateText.defaultDate()
    @State private var receiptOption: ExpenseReceiptOption = .scan
    @State private var receiptName = ""
    @State private var receiptFileURL: URL?
    @State private var receiptImageData: Data?
    @State private var showReceiptCamera = false
    @State private var showReceiptScanner = false
    @State private var showReceiptPDFImporter = false
    @State private var selectedMember = FiloCuraSeed.annaID
    @State private var selectedCategory: CareCategory = .salute

    init(action: QuickAction) {
        self.action = action
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    QuickFormSection {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(fieldTitle)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                            TextField(placeholderTitle, text: $title, axis: action == .note ? .vertical : .horizontal)
                                .font(.system(size: 17, weight: .semibold))
                                .fcInputText()
                                .lineLimit(action == .note ? 2...4 : 1...1)
                        }

                        if action == .expense {
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            HStack {
                                Label("Importo", systemImage: "eurosign.circle")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(FCTheme.text)
                                Spacer()
                                TextField("0,00", text: $amount)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .font(.system(size: 20, weight: .bold, design: .rounded))
                                    .fcInputText()
                                    .frame(width: 120)
                            }
                        } else if action != .note && action != .task {
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            VStack(alignment: .leading, spacing: 8) {
                                Text(detailTitle)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(FCTheme.mutedText)
                                TextField(placeholderDetail, text: $detail, axis: .vertical)
                                    .font(.system(size: 16, weight: .medium))
                                    .fcInputText()
                                    .lineLimit(2...4)
                            }
                        }
                    }

                    if action == .task {
                        QuickFormSection {
                            TaskSchedulePicker(selection: $taskDueDate)
                        }
                    }

                    if action == .expense {
                        QuickFormSection {
                            DatePicker("Data spesa", selection: $expenseDate, displayedComponents: [.date])
                                .environment(\.locale, Locale(identifier: "it_IT"))
                                .tint(FCTheme.teal)
                        }

                        ReceiptPickerSection(
                            selectedOption: $receiptOption,
                            receiptName: receiptName,
                            hasAttachment: receiptFileURL != nil || receiptImageData != nil,
                            openCamera: {
                                showReceiptCamera = true
                            },
                            openScanner: {
                                showReceiptScanner = true
                            },
                            openPDF: {
                                showReceiptPDFImporter = true
                            }
                        )
                    }

                    if action == .note {
                        QuickFormSection {
                            Picker("Categoria", selection: $selectedCategory) {
                                ForEach(CareCategory.allCases) { category in
                                    Label(category.rawValue, systemImage: category.symbol).tag(category)
                                }
                            }
                        }
                    }

                    QuickFormSection {
                        HStack {
                            Label(action == .expense ? "Pagato da" : "Responsabile", systemImage: "person.circle")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(FCTheme.text)
                            Spacer()
                            Picker(action == .expense ? "Pagato da" : "Responsabile", selection: $selectedMember) {
                                ForEach(store.members) { member in
                                    Text(member.name).tag(member.id)
                                }
                            }
                            .labelsHidden()
                            .tint(FCTheme.teal)
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, formBottomPadding)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Aggiungi \(action.rawValue.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        save()
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents(sheetDetents)
        .presentationBackground(FCTheme.background)
        .fullScreenCover(isPresented: $showReceiptCamera) {
            FiloCameraCaptureView { image in
                attachPhotoReceipt(image)
                receiptOption = .photo
            } onCancel: {
                showReceiptCamera = false
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showReceiptPDFImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            handleReceiptPDFImport(result)
        }
        .sheet(isPresented: $showReceiptScanner) {
            receiptScannerSheet
        }
        .onAppear {
            if title.isEmpty {
                title = defaultTitle
                detail = defaultDetail
            }
        }
    }

    @ViewBuilder
    private var receiptScannerSheet: some View {
        #if canImport(VisionKit)
        if FiloCameraTools.isDocumentScannerAvailable {
            FiloDocumentScannerView { scan in
                attachScannedReceipt(scan)
                receiptOption = .scan
            } onCancel: {
                showReceiptScanner = false
            }
            .ignoresSafeArea()
        } else {
            FiloScannerUnavailableSheet {
                receiptName = "Scansione ricevuta demo.pdf"
                receiptFileURL = nil
                receiptImageData = nil
                receiptOption = .scan
                showReceiptScanner = false
            } onCancel: {
                showReceiptScanner = false
            }
        }
        #else
        FiloScannerUnavailableSheet {
            receiptName = "Scansione ricevuta demo.pdf"
            receiptFileURL = nil
            receiptImageData = nil
            receiptOption = .scan
            showReceiptScanner = false
        } onCancel: {
            showReceiptScanner = false
        }
        #endif
    }

    private var sheetDetents: Set<PresentationDetent> {
        switch action {
        case .expense:
            [.large]
        case .note:
            [.height(430), .large]
        case .task:
            [.large]
        case .appointment:
            [.height(430), .large]
        }
    }

    private var formBottomPadding: CGFloat {
        action == .expense ? 78 : 28
    }

    private var fieldTitle: String {
        switch action {
        case .appointment: "Titolo"
        case .expense: "Descrizione"
        case .note: "Messaggio"
        case .task: "Compito"
        }
    }

    private var detailTitle: String {
        switch action {
        case .appointment: "Ora e luogo"
        case .expense: "Note"
        case .note: "Dettaglio"
        case .task: "Scadenza"
        }
    }

    private var placeholderTitle: String {
        switch action {
        case .appointment: "Titolo visita"
        case .expense: "Descrizione spesa"
        case .note: "Aggiornamento"
        case .task: "Titolo compito"
        }
    }

    private var placeholderDetail: String {
        switch action {
        case .appointment: "Ora e luogo"
        case .expense: "Note"
        case .note: "Scrivi una nota per la famiglia"
        case .task: "Scadenza o commento"
        }
    }

    private var defaultTitle: String {
        switch action {
        case .appointment: "Controllo cardiologico"
        case .expense: "Farmacia Centrale"
        case .note: "Visitata oggi, pressione ok."
        case .task: "Ritirare farmaci"
        }
    }

    private var defaultDetail: String {
        switch action {
        case .appointment: "11:30"
        case .expense: ""
        case .note: "Aggiornamento condiviso con Anna, Luca e Marco."
        case .task: "Domani, 09:00"
        }
    }

    private func save() {
        switch action {
        case .appointment:
            store.addQuickAppointment(title: title, timeText: detail.isEmpty ? "11:30" : detail, assignedTo: selectedMember)
        case .expense:
            let normalized = amount.replacingOccurrences(of: ",", with: ".")
            store.addQuickExpense(
                title: title,
                amount: Double(normalized) ?? 38.90,
                paidBy: selectedMember,
                dateText: expenseDateText,
                receiptName: resolvedReceiptName,
                receiptFileURL: receiptFileURL,
                receiptImageData: receiptImageData
            )
        case .note:
            store.addQuickNote(message: title, category: selectedCategory)
        case .task:
            store.addQuickTask(title: title, assignee: selectedMember, dueText: TaskDueDateText.string(from: taskDueDate), dueDate: taskDueDate)
        }
    }

    private var expenseDateText: String {
        Self.expenseDateFormatter.string(from: expenseDate)
    }

    private var resolvedReceiptName: String {
        if !receiptName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return receiptName
        }
        return receiptOption.fileName
    }

    private var receiptBaseName: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedTitle.isEmpty ? "Ricevuta spesa" : "Ricevuta \(trimmedTitle)"
    }

    #if canImport(UIKit)
    private func attachPhotoReceipt(_ image: UIImage) {
        let fileName = "\(receiptBaseName).jpg"
        let saved = FiloDocumentStorage.saveImage(image, preferredName: fileName)
        receiptName = fileName
        receiptFileURL = saved.fileURL
        receiptImageData = saved.imageData
        showReceiptCamera = false
    }
    #endif

    private func handleReceiptPDFImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        let copiedURL = FiloDocumentStorage.copyImportedFile(url)
        receiptName = copiedURL?.lastPathComponent ?? url.lastPathComponent
        receiptFileURL = copiedURL ?? url
        receiptImageData = nil
        receiptOption = .pdf
    }

    private func attachScannedReceipt(_ scan: FiloScannedDocument) {
        receiptName = scan.fileURL?.lastPathComponent ?? "Scansione ricevuta.pdf"
        receiptFileURL = scan.fileURL
        receiptImageData = nil
        showReceiptScanner = false
    }

    private static let expenseDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()
}

private struct QuickFormSection<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            content
                .font(.system(size: 16, weight: .medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
    }
}

private struct ReceiptPickerSection: View {
    @Binding var selectedOption: ExpenseReceiptOption
    let receiptName: String
    let hasAttachment: Bool
    let openCamera: () -> Void
    let openScanner: () -> Void
    let openPDF: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ricevuta")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)

            VStack(spacing: 10) {
                ForEach(ExpenseReceiptOption.allCases) { option in
                    Button {
                        selectedOption = option
                        switch option {
                        case .scan:
                            openScanner()
                        case .photo:
                            openCamera()
                        case .pdf:
                            openPDF()
                        }
                    } label: {
                        HStack(spacing: 12) {
                            FCIconBubble(symbol: option.symbol, tint: option.tint, softTint: option.tint.opacity(0.14), size: 42)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(option.title)
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.text)
                                Text(option.detail)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(FCTheme.mutedText)
                            }
                            Spacer()
                            Image(systemName: selectedOption == option ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(selectedOption == option ? FCTheme.teal : FCTheme.border)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selectedOption == option ? FCTheme.teal.opacity(0.35) : FCTheme.border.opacity(0.45), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            if hasAttachment {
                Label(receiptName.isEmpty ? "Ricevuta pronta" : receiptName, systemImage: "paperclip")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(FCTheme.tealSoft.opacity(0.75)))
            }
        }
        .padding(16)
        .fcCard(radius: 18)
    }
}

private enum ExpenseReceiptOption: String, CaseIterable, Identifiable {
    case scan
    case photo
    case pdf

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scan: "Scansiona scontrino"
        case .photo: "Scatta foto"
        case .pdf: "Carica PDF"
        }
    }

    var detail: String {
        switch self {
        case .scan: "Per farmacia, visite o ricevute cartacee"
        case .photo: "Per una foto rapida della ricevuta"
        case .pdf: "Per fatture e documenti digitali"
        }
    }

    var symbol: String {
        switch self {
        case .scan: "doc.viewfinder"
        case .photo: "camera.fill"
        case .pdf: "doc.richtext.fill"
        }
    }

    var tint: Color {
        switch self {
        case .scan: FCTheme.teal
        case .photo: FCTheme.amber
        case .pdf: FCTheme.coral
        }
    }

    var fileName: String {
        switch self {
        case .scan: "scontrino-scansionato.jpg"
        case .photo: "foto-ricevuta.jpg"
        case .pdf: "ricevuta-spesa.pdf"
        }
    }
}

private struct NotificationsSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedTab: AppTab

    private var unreadNotifications: [NotificationItem] {
        store.notifications.filter { !$0.isRead }
    }

    private var readNotifications: [NotificationItem] {
        store.notifications.filter(\.isRead)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    NotificationsSummaryCard(
                        unreadCount: store.unreadNotificationCount,
                        totalCount: store.notifications.count
                    )

                    if !unreadNotifications.isEmpty {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Da leggere")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.tealDark)
                            Spacer()
                            Button("Segna tutte") {
                                store.markAllNotificationsRead()
                            }
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(FCTheme.teal)
                        }

                        VStack(spacing: 12) {
                            ForEach(unreadNotifications) { notification in
                                NotificationCard(notification: notification) {
                                    open(notification)
                                }
                            }
                        }
                    }

                    if !readNotifications.isEmpty {
                        SectionTitle(title: unreadNotifications.isEmpty ? "Aggiornamenti" : "Gia lette")
                        VStack(spacing: 12) {
                            ForEach(readNotifications) { notification in
                                NotificationCard(notification: notification) {
                                    open(notification)
                                }
                            }
                        }
                    }

                    NotificationsQuietRulesCard()
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Notifiche")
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

    private func open(_ notification: NotificationItem) {
        store.markNotificationRead(notification)
        selectedTab = notification.kind.destinationTab
        dismiss()
    }
}

private struct NotificationsSummaryCard: View {
    let unreadCount: Int
    let totalCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                ZStack(alignment: .topTrailing) {
                    FCIconBubble(symbol: "bell.badge.fill", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 62)
                    if unreadCount > 0 {
                        Text("\(unreadCount)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(minWidth: 24, minHeight: 24)
                            .background(Circle().fill(FCTheme.coral))
                            .offset(x: 4, y: -5)
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(unreadCount == 0 ? "Tutto sotto controllo" : "Serve attenzione")
                        .font(.system(size: 25, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(2)
                    Text("Avvisi essenziali per visite, farmaci, compiti e spese della famiglia.")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .layoutPriority(1)
            }

            HStack(spacing: 10) {
                NotificationMiniMetric(title: "Da leggere", value: "\(unreadCount)", tint: unreadCount == 0 ? FCTheme.green : FCTheme.coral)
                NotificationMiniMetric(title: "Totali", value: "\(totalCount)", tint: FCTheme.teal)
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [FCTheme.tealSoft, FCTheme.surface], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(FCTheme.teal.opacity(0.18), lineWidth: 1))
        .shadow(color: FCTheme.teal.opacity(0.10), radius: 22, x: 0, y: 10)
    }
}

private struct NotificationMiniMetric: View {
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
            Text(value)
                .font(.system(size: 23, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
    }
}

private struct NotificationCard: View {
    let notification: NotificationItem
    let open: () -> Void

    private var tint: Color {
        notification.isRead ? FCTheme.mutedText : notification.kind.tint
    }

    var body: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: 13) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(notification.isRead ? FCTheme.border : notification.kind.tint)
                    .frame(width: 4)

                FCIconBubble(
                    symbol: notification.kind.symbol,
                    tint: tint,
                    softTint: notification.isRead ? FCTheme.surface : notification.kind.softTint,
                    size: 48
                )

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(notification.kind.rawValue)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(notification.kind.tint)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(notification.kind.softTint))

                        Text(notification.timeText)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(FCTheme.mutedText)

                        Spacer(minLength: 0)

                        if !notification.isRead {
                            Circle()
                                .fill(FCTheme.coral)
                                .frame(width: 8, height: 8)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(notification.title)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                            .lineLimit(2)
                        Text(notification.detail)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 8) {
                        Label(notification.kind.actionTitle, systemImage: "arrow.right")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(notification.kind.tint)
                        Spacer()
                        Text(notification.isRead ? "Letta" : "Da leggere")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(notification.isRead ? FCTheme.mutedText : FCTheme.coral)
                    }
                }
                .layoutPriority(1)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(FCTheme.surface))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(FCTheme.border.opacity(0.52), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(notification.kind.rawValue), \(notification.title)")
    }
}

private struct NotificationsQuietRulesCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 12) {
                FCIconBubble(symbol: "moon.zzz.fill", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Notifiche calme")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("Pensate per coordinarsi senza rumore.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
            }

            VStack(spacing: 9) {
                NotificationRuleRow(symbol: "bell.slash", text: "Di notte solo farmaci saltati o appuntamenti imminenti")
                NotificationRuleRow(symbol: "person.2", text: "Ogni familiare puo scegliere cosa ricevere")
                NotificationRuleRow(symbol: "lock.shield", text: "Dati sanitari visibili solo alla cerchia invitata")
            }
        }
        .padding(16)
        .fcCard(radius: 22)
    }
}

private struct NotificationRuleRow: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .frame(width: 22)
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(FCTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

private extension NotificationKind {
    var tint: Color {
        switch self {
        case .appointment: FCTheme.blue
        case .medication: FCTheme.coral
        case .task: FCTheme.amber
        case .doctorNote: FCTheme.teal
        case .expense: FCTheme.green
        }
    }

    var softTint: Color {
        switch self {
        case .appointment: FCTheme.blueSoft
        case .medication: FCTheme.coralSoft
        case .task: FCTheme.amberSoft
        case .doctorNote: FCTheme.tealSoft
        case .expense: FCTheme.greenSoft
        }
    }

    var destinationTab: AppTab {
        switch self {
        case .appointment: .agenda
        case .medication: .medications
        case .task: .tasks
        case .doctorNote: .folder
        case .expense: .expenses
        }
    }

    var actionTitle: String {
        switch self {
        case .appointment: "Apri agenda"
        case .medication: "Apri farmaci"
        case .task: "Apri compiti"
        case .doctorNote: "Apri fascicolo"
        case .expense: "Apri spese"
        }
    }
}
