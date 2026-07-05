import SwiftUI
import UniformTypeIdentifiers

struct DashboardView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Binding var selectedTab: AppTab
    let openAddHub: () -> Void
    @AppStorage(FiloFirstRunKeys.homeGuideDismissed) private var homeGuideDismissed = false
    @AppStorage(FiloFirstRunKeys.focusAreas) private var savedFocusAreas = ""
    @State private var showNotifications = false
    @State private var selectedNote: CareNote?
    @State private var activeSetupAction: HomeSetupAction?

    var body: some View {
        FiloScreen(
            title: "FiloCura",
            trailing: AnyView(
                HStack(spacing: 10) {
                    HeaderIconButton(symbol: "plus") {
                        openAddHub()
                    }
                    HeaderIconButton(symbol: "bell", badge: store.actionNowCount()) {
                        showNotifications = true
                    }
                    HeaderIconButton(symbol: "person.2.fill") {
                        selectedTab = .members
                    }
                }
            ),
            usesBrandLogo: true,
            showsAreaSwitcher: false
        ) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Oggi")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    FiloAreaSwitcherPlacement()
                }
                Spacer()
                Button {
                    selectedTab = .agenda
                } label: {
                    Label("Vedi calendario", systemImage: "calendar")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(FCTheme.teal)
                }
                .padding(.top, 18)
            }

            if shouldShowSetupGuide {
                HomeSetupGuideCard(items: setupGuideItems, canDismiss: setupCompletedCount >= 2) { item in
                    if item.isDone {
                        selectedTab = item.tab
                    } else {
                        activeSetupAction = item.action
                    }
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
                } else {
                    DashboardEmptyTodayCard(
                        symbol: "calendar.badge.checkmark",
                        title: "Nessun appuntamento oggi",
                        detail: "Visite ed eventi futuri restano in Agenda.",
                        actionTitle: "Apri agenda",
                        tint: FCTheme.green
                    ) {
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
                } else {
                    DashboardEmptyTodayCard(
                        symbol: "checklist.checked",
                        title: "Nessun compito oggi",
                        detail: "Qui vedrai solo le cose da fare entro oggi.",
                        actionTitle: "Apri compiti",
                        tint: FCTheme.green
                    ) {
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

            SectionTitle(title: "Bacheca", actionTitle: "Apri") {
                selectedTab = .diary
            }

            VStack(spacing: 12) {
                if store.notes.isEmpty {
                    FirstUseTipCard(
                        title: "La bacheca e ancora vuota",
                        detail: "Quando qualcuno aggiunge una nota o una foto, gli aggiornamenti appariranno qui.",
                        symbol: "rectangle.stack",
                        tint: FCTheme.teal,
                        actionTitle: "Apri bacheca",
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
            ActionNowSheet(selectedTab: $selectedTab)
                .environmentObject(store)
        }
        .sheet(item: $selectedNote) { note in
            CareNoteDetailSheet(note: note)
                .environmentObject(store)
        }
        .sheet(item: $activeSetupAction) { action in
            setupSheet(for: action)
        }
    }

    private var setupGuideItems: [HomeSetupGuideItem] {
        let isHousehold = store.currentArea.kind == .household
        let includesMedications = store.spaceProfile.includesMedicationSetupGuide

        return prioritizedSetupItems([
            HomeSetupGuideItem(
                title: isHousehold ? "Persone di casa" : "Completa profilo",
                detail: profileIsReady ? store.person.name : (isHousehold ? "Nome, citta e riferimento principale." : "Nome, eta e dati essenziali."),
                symbol: "person.text.rectangle",
                tint: FCTheme.teal,
                isDone: profileIsReady,
                tab: .members,
                action: .profile,
                focus: nil,
                order: 0
            ),
            HomeSetupGuideItem(
                title: "Aggiungi farmaco",
                detail: "Inserisci terapia, frequenza e orari.",
                symbol: "pills.fill",
                tint: FCTheme.coral,
                isDone: !store.medications.isEmpty,
                tab: .medications,
                action: .medication,
                focus: .medicines,
                order: 1
            ),
            HomeSetupGuideItem(
                title: isHousehold ? "Primo appuntamento" : "Prima visita",
                detail: isHousehold ? "Scuola, medico, casa o famiglia." : "Salva il prossimo appuntamento importante.",
                symbol: "calendar",
                tint: FCTheme.amber,
                isDone: !AgendaCalendar.visibleEvents(store.events).isEmpty,
                tab: .agenda,
                action: .appointment,
                focus: .appointments,
                order: 2
            ),
            HomeSetupGuideItem(
                title: "Prima spesa",
                detail: isHousehold ? "Salva un costo della casa o famiglia." : "Salva un costo con importo e ricevuta.",
                symbol: "wallet.pass.fill",
                tint: FCTheme.green,
                isDone: !store.expenses.isEmpty,
                tab: .expenses,
                action: .expense,
                focus: .expenses,
                order: 4
            ),
            HomeSetupGuideItem(
                title: "Primo compito",
                detail: isHousehold ? "Una cosa da fare e chi la segue." : "Scegli cosa fare oggi e chi lo segue.",
                symbol: "checklist",
                tint: FCTheme.amber,
                isDone: !store.tasks.isEmpty,
                tab: .tasks,
                action: .task,
                focus: .tasks,
                order: 5
            ),
            HomeSetupGuideItem(
                title: isHousehold ? "Invita in casa" : "Invita famiglia",
                detail: isHousehold ? "Aggiungi solo chi deve vedere La mia casa." : "Aggiungi chi ti aiuta nella cura.",
                symbol: "person.2.fill",
                tint: FCTheme.green,
                isDone: store.members.count > 1,
                tab: .members,
                action: .member,
                focus: nil,
                order: 7
            )
        ].filter { includesMedications || $0.action != .medication })
    }

    private var shouldShowSetupGuide: Bool {
        setupGuideItems.contains { !$0.isDone } && (!homeGuideDismissed || setupCompletedCount < 2)
    }

    private var setupCompletedCount: Int {
        setupGuideItems.filter(\.isDone).count
    }

    private var profileIsReady: Bool {
        let hasName = store.person.name != "Persona assistita" &&
            store.person.name != "La mia casa" &&
            !store.person.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasCity = store.person.city != "Citta da completare" &&
            !store.person.city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        if store.currentArea.kind == .household {
            return hasName && hasCity
        }

        return hasName &&
            hasCity &&
            store.person.age > 0
    }

    private var selectedFocusOrder: [OnboardingFocus] {
        savedFocusAreas
            .split(separator: ",")
            .compactMap { value in
                OnboardingFocus(rawValue: String(value)) ?? (value == "Diario" ? .diary : nil)
            }
    }

    private func prioritizedSetupItems(_ items: [HomeSetupGuideItem]) -> [HomeSetupGuideItem] {
        items.sorted { lhs, rhs in
            if lhs.action == .profile || rhs.action == .profile {
                return lhs.action == .profile
            }

            if lhs.isDone != rhs.isDone {
                return !lhs.isDone
            }

            let lhsFocusIndex = lhs.focus.flatMap { selectedFocusOrder.firstIndex(of: $0) } ?? Int.max
            let rhsFocusIndex = rhs.focus.flatMap { selectedFocusOrder.firstIndex(of: $0) } ?? Int.max
            if lhsFocusIndex != rhsFocusIndex {
                return lhsFocusIndex < rhsFocusIndex
            }

            return lhs.order < rhs.order
        }
    }

    @ViewBuilder
    private func setupSheet(for action: HomeSetupAction) -> some View {
        switch action {
        case .profile:
            StarterProfileSheet()
                .environmentObject(store)
        case .medication:
            StarterMedicationSheet()
                .environmentObject(store)
        case .appointment:
            QuickAgendaForm(initialDate: AgendaCalendar.referenceDate) { _ in
                selectedTab = .agenda
            }
            .environmentObject(store)
        case .document:
            StarterDocumentSheet()
                .environmentObject(store)
        case .expense:
            QuickActionSheet(action: .expense)
                .environmentObject(store)
        case .task:
            QuickActionSheet(action: .task)
                .environmentObject(store)
        case .note:
            QuickActionSheet(action: .note)
                .environmentObject(store)
        case .member:
            StarterMemberSheet()
                .environmentObject(store)
        }
    }

    private var firstAppointmentToday: CareEvent? {
        AgendaCalendar
            .events(AgendaCalendar.visibleEvents(store.events), on: AgendaCalendar.referenceDate)
            .filter { $0.status != .completed }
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
        TaskDueDateText.isDueToday(task)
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

private struct DashboardEmptyTodayCard: View {
    let symbol: String
    let title: String
    let detail: String
    let actionTitle: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                FCIconBubble(symbol: symbol, tint: tint, softTint: tint.opacity(0.13), size: 56)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(detail)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .layoutPriority(1)
                Spacer(minLength: 12)
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(tint.opacity(0.12)))
            }
            .padding(18)
            .fcCard()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title). \(detail). \(actionTitle)")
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
    @State private var pendingEarlyDoseMedication: Medication?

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
                toggleMedication()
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
        .medicationEarlyDoseConfirmation(pendingMedication: $pendingEarlyDoseMedication) { medication in
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                store.setMedicationStatus(medicationID: medication.id, status: .taken)
            }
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

    private func toggleMedication() {
        if let _ = store.earlyDoseWarning(for: medication) {
            pendingEarlyDoseMedication = medication
            return
        }

        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            store.toggleMedication(medication)
        }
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
                            Label(TaskDueDateText.string(for: task), systemImage: "clock")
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
                        Text("Bacheca")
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
                    Text(note.displayDateText)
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
                            Text(note.displayDateText)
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
                            Text(note.displayDateText)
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

