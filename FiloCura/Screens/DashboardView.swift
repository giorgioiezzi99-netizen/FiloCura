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
                    HeaderIconButton(symbol: "bell", badge: store.unreadNotificationCount) {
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
            NotificationsSheet(selectedTab: $selectedTab)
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

struct AreaSwitcherButton: View {
    let area: CareArea
    let canAddHousehold: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: area.kind.symbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(FCTheme.tealSoft))
                Text(area.name)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                if canAddHousehold {
                    Circle()
                        .fill(FCTheme.coral)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                }
            }
            .padding(.leading, 8)
            .padding(.trailing, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(FCTheme.surface))
            .overlay(Capsule().stroke(FCTheme.border.opacity(0.65), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.035), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cambia gestione: \(area.name)")
    }
}

struct AreaSwitcherSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage(FiloFirstRunKeys.spaceCreationOnboardingSeen) private var didSeeSpaceCreationOnboarding = false
    @State private var isEditing = false
    @State private var showAddArea = false
    @State private var showSpaceCreationOnboarding = false
    @State private var openAddAreaAfterOnboarding = false
    @State private var areaToRename: CareArea?
    @State private var draggedAreaID: UUID?
    @State private var dragTranslation: CGFloat = 0
    @State private var rowFrames: [UUID: CGRect] = [:]
    @State private var dragStartAreaIDs: [UUID] = []
    @State private var projectedAreaIDs: [UUID] = []
    @State private var dragStartFrames: [UUID: CGRect] = [:]
    @State private var reorderFeedbackToken = 0

    private let reorderAnimation = Animation.interactiveSpring(response: 0.34, dampingFraction: 0.86, blendDuration: 0.1)

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Cura e casa")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text("Vedi solo le gestioni a cui partecipi. Ogni nuova gestione resta privata finche non inviti qualcuno.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(spacing: 10) {
                        let areas = store.visibleCareAreas
                        ForEach(areas) { area in
                            AreaRow(
                                area: area,
                                isSelected: area.id == store.selectedAreaID,
                                isEditing: isEditing,
                                canRename: store.canManageArea(id: area.id),
                                isBeingDragged: draggedAreaID == area.id,
                                select: {
                                    guard !isEditing else { return }
                                    store.selectArea(area)
                                    dismiss()
                                },
                                rename: {
                                    areaToRename = area
                                }
                            )
                            .background(rowFrameReader(for: area.id))
                            .offset(y: rowOffset(for: area.id))
                            .scaleEffect(draggedAreaID == area.id ? 1.025 : 1)
                            .shadow(
                                color: draggedAreaID == area.id ? Color.black.opacity(0.16) : Color.clear,
                                radius: draggedAreaID == area.id ? 22 : 0,
                                x: 0,
                                y: draggedAreaID == area.id ? 14 : 0
                            )
                            .zIndex(draggedAreaID == area.id ? 10 : 0)
                            .animation(draggedAreaID == area.id ? nil : reorderAnimation, value: projectedAreaIDs)
                            .simultaneousGesture(reorderDragGesture(for: area.id), including: isEditing ? .all : .none)
                            .areaReorderAccessibility(isEnabled: isEditing) {
                                moveArea(area.id, direction: .up)
                            } moveDown: {
                                moveArea(area.id, direction: .down)
                            }
                        }
                    }
                    .coordinateSpace(name: "AreaList")
                    .onPreferenceChange(AreaRowFramePreferenceKey.self) { frames in
                        rowFrames = frames
                    }
                    .animation(reorderAnimation, value: store.visibleCareAreas.map(\.id))

                    if store.canCreateMoreAreas {
                        AddAreaCard {
                            startAddAreaFlow()
                        }
                    }

                    if !store.canCreateMoreAreas {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(FCTheme.teal)
                            Text("Per ora puoi tenere attive fino a 3 gestioni per account.")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(FCTheme.mutedText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.tealSoft.opacity(0.7)))
                    }
                }
                .padding(20)
                .padding(.bottom, 22)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Cura e casa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Chiudi") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Fine" : "Modifica") {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.88)) {
                            if isEditing {
                                resetReorderState()
                            }
                            isEditing.toggle()
                        }
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showAddArea) {
                AddAreaSheet()
                    .environmentObject(store)
            }
            .fullScreenCover(isPresented: $showSpaceCreationOnboarding, onDismiss: {
                guard openAddAreaAfterOnboarding else { return }
                openAddAreaAfterOnboarding = false
                showAddArea = true
            }) {
                SpaceCreationOnboardingView {
                    didSeeSpaceCreationOnboarding = true
                    openAddAreaAfterOnboarding = true
                    showSpaceCreationOnboarding = false
                }
            }
            .sheet(item: $areaToRename) { area in
                RenameAreaSheet(area: area)
                    .environmentObject(store)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(FCTheme.background)
        .sensoryFeedback(.selection, trigger: reorderFeedbackToken)
    }

    private func startAddAreaFlow() {
        showSpaceCreationOnboarding = true
    }

    private func rowFrameReader(for areaID: UUID) -> some View {
        GeometryReader { proxy in
            Color.clear.preference(
                key: AreaRowFramePreferenceKey.self,
                value: [areaID: proxy.frame(in: .named("AreaList"))]
            )
        }
    }

    private func reorderDragGesture(for areaID: UUID) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named("AreaList"))
            .onChanged { value in
                startReorderIfNeeded(areaID)
                guard draggedAreaID == areaID else { return }

                dragTranslation = value.translation.height
                updateProjectedOrder(for: areaID)
            }
            .onEnded { _ in
                finishReorder()
            }
    }

    private func startReorderIfNeeded(_ areaID: UUID) {
        guard draggedAreaID == nil else { return }

        draggedAreaID = areaID
        dragTranslation = 0
        dragStartAreaIDs = store.visibleCareAreas.map(\.id)
        projectedAreaIDs = dragStartAreaIDs
        dragStartFrames = rowFrames
        reorderFeedbackToken += 1
    }

    private func updateProjectedOrder(for areaID: UUID) {
        guard let draggedFrame = dragStartFrames[areaID] else { return }

        let sourceIDs = dragStartAreaIDs.isEmpty ? store.visibleCareAreas.map(\.id) : dragStartAreaIDs
        let remainingIDs = sourceIDs.filter { $0 != areaID }
        let currentCenterY = draggedFrame.midY + dragTranslation
        let insertionIndex = remainingIDs.reduce(0) { partialResult, nextID in
            guard let frame = dragStartFrames[nextID], currentCenterY > frame.midY else {
                return partialResult
            }
            return partialResult + 1
        }

        var nextIDs = remainingIDs
        nextIDs.insert(areaID, at: min(insertionIndex, remainingIDs.count))

        guard nextIDs != projectedAreaIDs else { return }

        withAnimation(reorderAnimation) {
            projectedAreaIDs = nextIDs
        }
        reorderFeedbackToken += 1
    }

    private func finishReorder() {
        let finalIDs = projectedAreaIDs.isEmpty ? dragStartAreaIDs : projectedAreaIDs

        withAnimation(reorderAnimation) {
            if !finalIDs.isEmpty {
                store.reorderVisibleAreas(finalIDs)
            }
            resetReorderState()
        }
    }

    private func resetReorderState() {
        draggedAreaID = nil
        dragTranslation = 0
        dragStartAreaIDs = []
        projectedAreaIDs = []
        dragStartFrames = [:]
    }

    private func rowOffset(for areaID: UUID) -> CGFloat {
        guard let draggedAreaID else { return 0 }
        if areaID == draggedAreaID {
            return dragTranslation
        }

        let activeIDs = projectedAreaIDs.isEmpty ? dragStartAreaIDs : projectedAreaIDs
        guard let targetIndex = activeIDs.firstIndex(of: areaID),
              let startFrame = dragStartFrames[areaID] else {
            return 0
        }

        let slotOrigins = dragStartAreaIDs.compactMap { dragStartFrames[$0]?.minY }.sorted()
        guard slotOrigins.indices.contains(targetIndex) else { return 0 }

        return slotOrigins[targetIndex] - startFrame.minY
    }

    private func moveArea(_ areaID: UUID, direction: AreaMoveDirection) {
        guard isEditing else { return }

        withAnimation(reorderAnimation) {
            store.moveVisibleArea(id: areaID, direction: direction)
        }
        reorderFeedbackToken += 1
    }
}

struct AreaRow: View {
    let area: CareArea
    let isSelected: Bool
    let isEditing: Bool
    let canRename: Bool
    let isBeingDragged: Bool
    let select: () -> Void
    let rename: () -> Void

    var body: some View {
        if isEditing {
            rowContent
                .padding(16)
                .contentShape(Rectangle())
                .fcCard(radius: 18)
                .opacity(isBeingDragged ? 0.98 : 1)
                .animation(.interactiveSpring(response: 0.26, dampingFraction: 0.86), value: isBeingDragged)
                .accessibilityElement(children: .contain)
        } else {
            Button(action: select) {
                rowContent
                    .padding(16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fcCard(radius: 18)
            .accessibilityLabel(area.name)
        }
    }

    private var rowContent: some View {
        HStack(spacing: 14) {
            FCIconBubble(symbol: area.kind.symbol, tint: tint, softTint: tint.opacity(0.14), size: 52)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(area.name)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    if isSelected {
                        StatusChip(title: "Attiva", tint: FCTheme.teal, symbol: "checkmark")
                    }
                }
                Text(detail)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)

            if isEditing {
                HStack(spacing: 8) {
                    if canRename {
                        Button(action: rename) {
                            Image(systemName: "pencil")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(FCTheme.teal)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(FCTheme.tealSoft))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Rinomina \(area.name)")
                    } else {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText.opacity(0.55))
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(FCTheme.border.opacity(0.22)))
                            .accessibilityLabel("\(area.name) in sola lettura")
                    }
                }
            } else {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "chevron.right")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(isSelected ? FCTheme.teal : FCTheme.mutedText.opacity(0.7))
            }
        }
    }

    private var tint: Color {
        switch area.kind {
        case .primaryCare: FCTheme.teal
        case .household: FCTheme.green
        case .careCircle: FCTheme.blue
        }
    }

    private var detail: String {
        switch area.kind {
        case .primaryCare:
            "Cura, farmaci, appuntamenti, documenti e note condivise."
        case .household:
            "Famiglia, scuola, casa, documenti e promemoria privati."
        case .careCircle:
            "Un'altra situazione di cura, separata dalle altre."
        }
    }
}

private struct AreaRowFramePreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]

    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private extension View {
    @ViewBuilder
    func areaReorderAccessibility(isEnabled: Bool, moveUp: @escaping () -> Void, moveDown: @escaping () -> Void) -> some View {
        if isEnabled {
            self
                .accessibilityHint("Trascina su o giu per cambiare ordine.")
                .accessibilityAction(named: "Sposta su", moveUp)
                .accessibilityAction(named: "Sposta giu", moveDown)
        } else {
            self
        }
    }
}

struct AddAreaCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                FCIconBubble(symbol: "plus", tint: FCTheme.green, softTint: FCTheme.greenSoft, size: 52)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Aggiungi gestione")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("Crea La mia casa o un'altra cura privata.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(FCTheme.green)
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fcCard(radius: 18)
        .accessibilityLabel("Aggiungi gestione")
    }
}

private let spaceOnboardingTitleColor = Color(red: 0.025, green: 0.105, blue: 0.145)
private let spaceOnboardingBodyColor = Color(red: 0.250, green: 0.290, blue: 0.350)

private struct SpaceCreationOnboardingView: View {
    let finish: () -> Void
    @State private var step = 0

    private let pages = SpaceCreationOnboardingPage.pages

    var body: some View {
        VStack(spacing: 0) {
            SpaceCreationProgressDots(current: step, total: pages.count)
                .padding(.top, 56)
                .padding(.bottom, 24)

            TabView(selection: $step) {
                ForEach(pages) { page in
                    SpaceCreationOnboardingSlide(page: page) {
                        continueFrom(page)
                    }
                    .tag(page.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .padding(.horizontal, 28)
        .background(Color.white.ignoresSafeArea())
    }

    private func continueFrom(_ page: SpaceCreationOnboardingPage) {
        guard page.id < pages.count - 1 else {
            finish()
            return
        }

        withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) {
            step = min(step + 1, pages.count - 1)
        }
    }
}

private struct SpaceCreationOnboardingPage: Identifiable {
    let id: Int
    let title: String
    let subtitle: String
    let imageName: String
    let footer: String

    static let pages = [
        SpaceCreationOnboardingPage(
            id: 0,
            title: "Ogni cura\nha il suo spazio",
            subtitle: "Tieni separati farmaci, visite, casa e documenti per ogni persona o famiglia.",
            imageName: "SpaceCreationOnboarding1",
            footer: "Tutto ordinato, senza mescolare le informazioni"
        ),
        SpaceCreationOnboardingPage(
            id: 1,
            title: "Invita la tua\nfamiglia",
            subtitle: "Scegli chi partecipa a ogni spazio e cosa può vedere o gestire.",
            imageName: "SpaceCreationOnboarding2",
            footer: "Ogni persona riceve solo ciò che serve"
        ),
        SpaceCreationOnboardingPage(
            id: 2,
            title: "Passa da una\ngestione all'altra",
            subtitle: "Con un tocco scegli Maria, la casa o un'altra cura senza confondere dati e promemoria.",
            imageName: "SpaceCreationOnboarding3",
            footer: "Ogni spazio resta privato finche non inviti qualcuno"
        ),
        SpaceCreationOnboardingPage(
            id: 3,
            title: "Famiglia e spazi\npronti",
            subtitle: "Prima di creare, controlla chi partecipa e quali gestioni sono attive.",
            imageName: "SpaceCreationOnboarding4",
            footer: "Puoi modificare tutto dalla sezione Membri"
        )
    ]
}

private struct SpaceCreationProgressDots: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<total, id: \.self) { index in
                ZStack {
                    Circle()
                        .fill(dotColor(for: index))

                    if index < current {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: dotSize(for: index), height: dotSize(for: index))
                .animation(.spring(response: 0.28, dampingFraction: 0.82), value: current)

                if index < total - 1 {
                    Rectangle()
                        .fill(index < current ? FCTheme.teal : Color(red: 0.855, green: 0.865, blue: 0.870))
                        .frame(width: 44, height: 2)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Passaggio \(current + 1) di \(total)")
    }

    private func dotSize(for index: Int) -> CGFloat {
        if index == current { return 22 }
        if index < current { return 18 }
        return 15
    }

    private func dotColor(for index: Int) -> Color {
        if index <= current { return FCTheme.teal }
        return Color(red: 0.855, green: 0.865, blue: 0.870)
    }
}

private struct SpaceCreationOnboardingSlide: View {
    let page: SpaceCreationOnboardingPage
    let continueAction: () -> Void

    private var buttonTitle: String {
        page.id == SpaceCreationOnboardingPage.pages.count - 1 ? "Crea gestione" : "Continua"
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Text(page.title)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(spaceOnboardingTitleColor)
                    .multilineTextAlignment(.center)
                    .lineSpacing(7)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 3)

                Text(page.subtitle)
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(spaceOnboardingBodyColor)
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(.bottom, 20)

            Image(page.imageName)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(height: 350)
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            Button(action: continueAction) {
                Text(buttonTitle)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FCTheme.teal))
            }
            .buttonStyle(.plain)

            Text(page.footer)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(spaceOnboardingBodyColor)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .padding(.top, 14)
        }
        .frame(maxHeight: .infinity)
    }
}

struct AddAreaSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedKind: NewAreaKind = .careCircle
    @State private var name = ""

    private var availableKinds: [NewAreaKind] {
        guard store.canCreateMoreAreas else { return [] }
        var kinds: [NewAreaKind] = []
        if store.canCreateHouseholdArea {
            kinds.append(.household)
        }
        kinds.append(.careCircle)
        return kinds
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if availableKinds.count > 1 {
                    Picker("Tipo gestione", selection: $selectedKind) {
                        ForEach(availableKinds) { kind in
                            Text(kind.title).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                QuickFormSection {
                    VStack(alignment: .leading, spacing: 8) {
                        StarterFieldTitle("Nome gestione")
                        TextField(selectedKind.placeholder, text: $name)
                            .font(.system(size: 18, weight: .semibold))
                            .fcInputText()
                    }

                    Divider().overlay(FCTheme.border.opacity(0.45))

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(FCTheme.teal)
                        Text("La nuova gestione resta privata finche non inviti qualcuno.")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer()
            }
            .padding(20)
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Aggiungi gestione")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Crea") {
                        createArea()
                    }
                    .fontWeight(.bold)
                    .disabled(!store.canCreateMoreAreas)
                }
            }
            .onAppear {
                if let first = availableKinds.first {
                    selectedKind = first
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(FCTheme.background)
    }

    private func createArea() {
        let areaName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let didCreate: Bool

        switch selectedKind {
        case .household:
            didCreate = store.createHouseholdArea(name: areaName.isEmpty ? "La mia casa" : areaName)
        case .careCircle:
            didCreate = store.createCareCircleArea(name: areaName.isEmpty ? "Altra cura" : areaName)
        }

        if didCreate {
            dismiss()
        }
    }
}

private enum NewAreaKind: String, Identifiable {
    case household
    case careCircle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .household: "Casa"
        case .careCircle: "Cura"
        }
    }

    var placeholder: String {
        switch self {
        case .household: "La mia casa"
        case .careCircle: "Cura dei nonni"
        }
    }
}

struct RenameAreaSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let area: CareArea
    @State private var name = ""

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                QuickFormSection {
                    VStack(alignment: .leading, spacing: 8) {
                        StarterFieldTitle("Nome gestione")
                        TextField("Es. Mamma, La mia casa", text: $name)
                            .font(.system(size: 18, weight: .semibold))
                            .fcInputText()
                    }
                }

                Spacer()
            }
            .padding(20)
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Rinomina")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.renameArea(id: area.id, name: trimmedName)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(trimmedName.isEmpty)
                }
            }
            .onAppear {
                name = area.name
            }
        }
        .presentationDetents([.height(260)])
        .presentationBackground(FCTheme.background)
    }
}

private enum HomeSetupAction: String, Identifiable {
    case profile
    case medication
    case appointment
    case document
    case expense
    case task
    case note
    case member

    var id: String { rawValue }
}

private struct HomeSetupGuideItem: Identifiable {
    var id: String { action.rawValue }
    let title: String
    let detail: String
    let symbol: String
    let tint: Color
    let isDone: Bool
    let tab: AppTab
    let action: HomeSetupAction
    let focus: OnboardingFocus?
    let order: Int

    init(title: String, detail: String, symbol: String, tint: Color, isDone: Bool, tab: AppTab, action: HomeSetupAction, focus: OnboardingFocus?, order: Int) {
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self.tint = tint
        self.isDone = isDone
        self.tab = tab
        self.action = action
        self.focus = focus
        self.order = order
    }
}

private struct HomeSetupGuideCard: View {
    let items: [HomeSetupGuideItem]
    let canDismiss: Bool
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
                    Text("\(completedCount)/\(items.count) completati. Una cosa alla volta: salva un dato reale e FiloCura prende forma.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if canDismiss {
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
                                    .lineLimit(2)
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

private struct StarterProfileSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var didLoad = false
    @State private var name = ""
    @State private var ageText = ""
    @State private var relationName = ""
    @State private var city = ""
    @State private var summary = ""

    private var isHousehold: Bool {
        store.currentArea.kind == .household
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    QuickFormSection {
                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle(isHousehold ? "Nome casa o famiglia" : "Nome assistito")
                            TextField(isHousehold ? "Es. Famiglia Rossi" : "Es. Maria Rossi", text: $name)
                                .font(.system(size: 18, weight: .semibold))
                                .fcInputText()
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 8) {
                                StarterFieldTitle(isHousehold ? "Eta opz." : "Eta")
                                TextField(isHousehold ? "Facoltativa" : "82", text: $ageText)
                                    .keyboardType(.numberPad)
                                    .font(.system(size: 18, weight: .semibold))
                                    .fcInputText()
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                StarterFieldTitle(isHousehold ? "Tipo" : "Relazione")
                                TextField(isHousehold ? "Famiglia" : "Mamma", text: $relationName)
                                    .font(.system(size: 18, weight: .semibold))
                                    .fcInputText()
                            }
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Citta")
                            TextField("Milano", text: $city)
                                .font(.system(size: 18, weight: .semibold))
                                .fcInputText()
                        }
                    }

                    QuickFormSection {
                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Nota utile")
                            TextField(isHousehold ? "Es. Scuola, sport, documenti e appuntamenti di famiglia." : "Es. Vive da sola, preferisce chiamate al mattino.", text: $summary, axis: .vertical)
                                .font(.system(size: 16, weight: .medium))
                                .fcInputText()
                                .lineLimit(3...5)
                        }
                    }
                }
                .padding(20)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle(isHousehold ? "La mia casa" : "Profilo base")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.updatePerson(
                            name: name,
                            ageText: ageText,
                            relationName: relationName,
                            city: city,
                            summary: summary,
                            fiscalCode: store.person.fiscalCode,
                            identityDocumentNumber: store.person.identityDocumentNumber,
                            disabilityInfo: store.person.disabilityInfo,
                            parkingPermitInfo: store.person.parkingPermitInfo
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
        .onAppear(perform: loadCurrentProfile)
    }

    private func loadCurrentProfile() {
        guard !didLoad else { return }
        didLoad = true
        name = store.person.name == "Persona assistita" ? "" : store.person.name
        ageText = store.person.age > 0 ? "\(store.person.age)" : ""
        relationName = store.person.relationName
        city = store.person.city == "Citta da completare" ? "" : store.person.city
        summary = store.person.summary
    }
}

private struct StarterMedicationSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var dosage = ""
    @State private var frequency = "Ogni giorno"
    @State private var doseTime = AgendaCalendar.settingTime(hour: 8, minute: 0, on: AgendaCalendar.referenceDate)
    @State private var doctorID = FiloCuraSeed.ferriID
    @State private var notes = ""

    private let frequencies = ["Ogni giorno", "Ogni mattina", "Ogni sera", "2 volte al giorno", "A giorni alterni", "Solo al bisogno"]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    QuickFormSection {
                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Farmaco")
                            TextField("Es. Cardioaspirina", text: $name)
                                .font(.system(size: 18, weight: .semibold))
                                .fcInputText()
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Dosaggio")
                            TextField("Es. 1 compressa", text: $dosage)
                                .font(.system(size: 18, weight: .semibold))
                                .fcInputText()
                        }
                    }

                    QuickFormSection {
                        Picker("Frequenza", selection: $frequency) {
                            ForEach(frequencies, id: \.self) { value in
                                Text(value).tag(value)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        HStack {
                            Label("Orario", systemImage: "clock")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            Spacer()
                            DatePicker("Orario", selection: $doseTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .environment(\.locale, Locale(identifier: "it_IT"))
                                .tint(FCTheme.teal)
                        }
                    }

                    if !store.doctors.isEmpty {
                        QuickFormSection {
                            Picker("Prescritta da", selection: $doctorID) {
                                ForEach(store.doctors) { doctor in
                                    Text(doctor.name).tag(doctor.id)
                                }
                            }
                            .tint(FCTheme.teal)
                        }
                    }

                    QuickFormSection {
                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Note")
                            TextField("Es. Dopo colazione.", text: $notes, axis: .vertical)
                                .font(.system(size: 16, weight: .medium))
                                .fcInputText()
                                .lineLimit(2...4)
                        }
                    }
                }
                .padding(20)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Primo farmaco")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.addMedication(
                            name: name,
                            dosage: dosage,
                            frequency: frequency,
                            timeText: AgendaCalendar.timeText(for: doseTime),
                            prescribingDoctorID: doctorID,
                            notes: notes
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
        .onAppear {
            doctorID = store.doctors.first?.id ?? FiloCuraSeed.ferriID
        }
    }
}

private struct StarterDocumentSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var detail = ""
    @State private var kind: PersonDocumentKind = .identity

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    QuickFormSection {
                        Picker("Tipo", selection: $kind) {
                            ForEach(PersonDocumentKind.allCases) { documentKind in
                                Label(documentKind.rawValue, systemImage: documentKind.symbol).tag(documentKind)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Nome documento")
                            TextField("Es. Carta identita", text: $name)
                                .font(.system(size: 18, weight: .semibold))
                                .fcInputText()
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Info")
                            TextField("Es. Scade nel 2028, originale nel cassetto.", text: $detail, axis: .vertical)
                                .font(.system(size: 16, weight: .medium))
                                .fcInputText()
                                .lineLimit(2...4)
                        }
                    }
                }
                .padding(20)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Primo documento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        let resolvedName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? kind.rawValue : name
                        store.addPersonDocument(
                            name: resolvedName,
                            detail: detail,
                            kind: kind,
                            sourceKind: .pdf,
                            tags: DocumentTag.suggested(for: "\(resolvedName) \(detail)", kind: .pdf)
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(FCTheme.background)
    }
}

private struct StarterMemberSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var relation = ""
    @State private var role: MemberRole = .familiare
    @State private var phone = ""
    @State private var email = ""

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    QuickFormSection {
                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Nome")
                            TextField("Es. Luca Rossi", text: $name)
                                .font(.system(size: 18, weight: .semibold))
                                .fcInputText()
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Relazione")
                            TextField("Es. Figlio", text: $relation)
                                .font(.system(size: 18, weight: .semibold))
                                .fcInputText()
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Ruolo", selection: $role) {
                            ForEach(MemberRole.allCases, id: \.self) { role in
                                Text(role.rawValue).tag(role)
                            }
                        }
                        .tint(FCTheme.teal)
                    }

                    QuickFormSection {
                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Telefono")
                            TextField("+39", text: $phone)
                                .keyboardType(.phonePad)
                                .font(.system(size: 17, weight: .semibold))
                                .fcInputText()
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        VStack(alignment: .leading, spacing: 8) {
                            StarterFieldTitle("Email")
                            TextField("nome@email.it", text: $email)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .font(.system(size: 17, weight: .semibold))
                                .fcInputText()
                        }
                    }
                }
                .padding(20)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Aggiungi persona")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.addMember(name: name, relation: relation, role: role, phone: phone, email: email)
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

private struct StarterFieldTitle: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(FCTheme.mutedText)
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

struct QuickActionSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let action: QuickAction

    @State private var title = ""
    @State private var detail = ""
    @State private var amount = ""
    @State private var appointmentDate = FiloDateText.date(Date(), settingHour: 11, minute: 30)
    @State private var expenseDate = Date()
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
    @State private var selectedPriority: TaskPriority = .medium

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

                    if action == .appointment {
                        QuickFormSection {
                            FiloCalendarPicker(
                                title: "Data visita",
                                selection: $appointmentDate,
                                displayedComponents: [.date, .hourAndMinute],
                                summary: FiloDateText.dateTimeString(from: appointmentDate)
                            )
                        }
                    }

                    if action == .task || action == .appointment {
                        QuickFormSection {
                            QuickPrioritySelector(selection: $selectedPriority)
                        }
                    }

                    if action == .expense {
                        QuickFormSection {
                            FiloCalendarPicker(
                                title: "Data spesa",
                                selection: $expenseDate,
                                displayedComponents: [.date],
                                summary: FiloDateText.dateString(from: expenseDate)
                            )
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
                                ForEach(store.spaceProfile.noteCategories(including: selectedCategory)) { category in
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
                    .disabled(!canSave)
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
                selectedCategory = store.spaceProfile.defaultNoteCategory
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
                showReceiptScanner = false
            } onCancel: {
                showReceiptScanner = false
            }
        }
        #else
        FiloScannerUnavailableSheet {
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
            [.large]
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
        case .appointment: "Luogo"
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
        case .appointment: "Studio, ospedale, indirizzo"
        case .expense: "Note"
        case .note: "Scrivi una nota per la famiglia"
        case .task: "Scadenza o commento"
        }
    }

    private var defaultTitle: String {
        switch action {
        case .appointment: ""
        case .expense: ""
        case .note: ""
        case .task: ""
        }
    }

    private var defaultDetail: String {
        switch action {
        case .appointment: ""
        case .expense: ""
        case .note: ""
        case .task: ""
        }
    }

    private func save() {
        switch action {
        case .appointment:
            store.addQuickAppointment(title: title, date: appointmentDate, location: detail, assignedTo: selectedMember, priority: selectedPriority)
        case .expense:
            let normalized = amount.replacingOccurrences(of: ",", with: ".")
            guard let parsedAmount = Double(normalized), parsedAmount > 0 else { return }
            store.addQuickExpense(
                title: title,
                amount: parsedAmount,
                paidBy: selectedMember,
                dateText: expenseDateText,
                date: expenseDate,
                receiptName: resolvedReceiptName,
                receiptFileURL: receiptFileURL,
                receiptImageData: receiptImageData
            )
        case .note:
            store.addQuickNote(message: title, category: selectedCategory)
        case .task:
            store.addQuickTask(title: title, assignee: selectedMember, dueText: TaskDueDateText.string(from: taskDueDate), dueDate: taskDueDate, priority: selectedPriority)
        }
    }

    private var canSave: Bool {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        switch action {
        case .expense:
            guard !trimmedTitle.isEmpty else { return false }
            let normalized = amount.replacingOccurrences(of: ",", with: ".")
            guard let parsedAmount = Double(normalized) else { return false }
            return parsedAmount > 0
        default:
            return !trimmedTitle.isEmpty
        }
    }

    private var expenseDateText: String {
        FiloDateText.dateString(from: expenseDate)
    }

    private var resolvedReceiptName: String {
        guard receiptFileURL != nil || receiptImageData != nil else { return "" }
        let trimmed = receiptName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? receiptOption.fileName : trimmed
    }

    private var receiptBaseName: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedTitle.isEmpty ? "Ricevuta spesa" : "Ricevuta \(trimmedTitle)"
    }

    #if canImport(UIKit)
    private func attachPhotoReceipt(_ image: UIImage) {
        let fileName = "\(receiptBaseName).jpg"
        let saved = FiloDocumentStorage.saveImage(image, preferredName: fileName)
        guard let fileURL = saved.fileURL else {
            showReceiptCamera = false
            return
        }
        receiptName = fileName
        receiptFileURL = fileURL
        receiptImageData = saved.imageData
        showReceiptCamera = false
    }
    #endif

    private func handleReceiptPDFImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        guard let copiedURL = FiloDocumentStorage.copyImportedFile(url) else { return }
        receiptName = copiedURL.lastPathComponent
        receiptFileURL = copiedURL
        receiptImageData = nil
        receiptOption = .pdf
    }

    private func attachScannedReceipt(_ scan: FiloScannedDocument) {
        guard let fileURL = scan.fileURL else {
            showReceiptScanner = false
            return
        }
        receiptName = fileURL.lastPathComponent
        receiptFileURL = fileURL
        receiptImageData = nil
        showReceiptScanner = false
    }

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

private struct QuickPrioritySelector: View {
    @Binding var selection: TaskPriority

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Priorita", systemImage: "flag.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(FCTheme.text)

            HStack(spacing: 8) {
                ForEach(TaskPriority.allCases, id: \.self) { option in
                    Button {
                        selection = option
                    } label: {
                        Text(option.rawValue)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(option == selection ? .white : FCTheme.taskTint(option))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(option == selection ? FCTheme.taskTint(option) : FCTheme.taskTint(option).opacity(0.12)))
                            .overlay(Capsule().stroke(FCTheme.taskTint(option).opacity(option == selection ? 0 : 0.26), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Priorita \(option.rawValue)")
                }
            }
        }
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
    @State private var selectedFilter: NotificationFilter = .all
    @State private var actionMessage: String?
    @State private var undoReadNotification: NotificationItem?
    @State private var pendingActionID: String?
    @State private var readArchiveExpanded = false

    private var actionItems: [NotificationActionItem] {
        let pendingMedications = store.todayMedications
            .filter { $0.todayStatus == .pending || $0.todayStatus == .missed }
            .map(NotificationActionItem.medication)

        let todayEvents = AgendaCalendar
            .events(AgendaCalendar.visibleEvents(store.events), on: AgendaCalendar.referenceDate)
            .filter { $0.status != .completed }
            .sorted { eventSortValue($0) < eventSortValue($1) }
            .map(NotificationActionItem.event)

        let dueTasks = store.openTasks
            .filter(shouldShowTask)
            .sorted(by: sortTasks)
            .map { NotificationActionItem.task($0, isOverdue: isOverdue($0)) }

        let pendingReimbursements = store.reimbursements
            .filter { !$0.isPaid }
            .map(NotificationActionItem.reimbursement)

        let pendingExpenseIDs = Set(store.reimbursements.compactMap(\.sourceExpenseID))
        let supplementalNotifications = store.notifications
            .filter { notification in
                guard !notification.isRead else { return false }
                if notification.kind == .doctorNote { return true }
                if notification.kind == .expense {
                    guard let relatedItemID = notification.relatedItemID else { return true }
                    return !pendingExpenseIDs.contains(relatedItemID)
                }
                return false
            }
            .map(NotificationActionItem.notification)

        return pendingMedications + todayEvents + dueTasks + pendingReimbursements + supplementalNotifications
    }

    private var filteredActionItems: [NotificationActionItem] {
        actionItems.filter { selectedFilter == .all || $0.filter == selectedFilter }
    }

    private var filteredNotifications: [NotificationItem] {
        store.notifications.filter { selectedFilter.includes($0.kind) }
    }

    private var unreadNotifications: [NotificationItem] {
        filteredNotifications.filter { !$0.isRead }
    }

    private var recentUnreadNotifications: [NotificationItem] {
        let relatedActionIDs = Set(actionItems.compactMap(\.relatedItemID))
        let actionNotificationIDs = Set(actionItems.compactMap(\.notificationID))
        return unreadNotifications.filter { notification in
            if actionNotificationIDs.contains(notification.id) { return false }
            if let relatedItemID = notification.relatedItemID, relatedActionIDs.contains(relatedItemID) {
                return false
            }
            return true
        }
    }

    private var readNotifications: [NotificationItem] {
        filteredNotifications.filter(\.isRead)
    }

    private var todayMedicationAlertCount: Int {
        store.todayMedications.filter { $0.todayStatus == .pending || $0.todayStatus == .missed }.count
    }

    private var todayEventCount: Int {
        AgendaCalendar
            .events(AgendaCalendar.visibleEvents(store.events), on: AgendaCalendar.referenceDate)
            .filter { $0.status != .completed }
            .count
    }

    private var todayTaskCount: Int {
        store.openTasks.filter(isDueToday).count
    }

    private var nextTodayItemTitle: String? {
        if let medication = store.todayMedications.first(where: { $0.todayStatus == .pending || $0.todayStatus == .missed }) {
            return "\(medication.timeText) · \(medication.name)"
        }

        if let event = AgendaCalendar
            .events(AgendaCalendar.visibleEvents(store.events), on: AgendaCalendar.referenceDate)
            .filter({ $0.status != .completed })
            .sorted(by: { $0.timeText < $1.timeText })
            .first {
            return "\(event.timeText) · \(event.title)"
        }

        if let task = store.openTasks.first(where: isDueToday) {
            return task.title
        }

        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    ActionCenterSummaryCard(
                        actionCount: actionItems.count,
                        filteredCount: filteredActionItems.count,
                        unreadCount: store.unreadNotificationCount,
                        filterTitle: selectedFilter.title
                    )

                    NotificationFilterBar(
                        selection: $selectedFilter,
                        count: actionCount(for:)
                    )

                    NotificationsTodayCard(
                        medicationCount: todayMedicationAlertCount,
                        eventCount: todayEventCount,
                        taskCount: todayTaskCount,
                        nextTitle: nextTodayItemTitle,
                        selectedFilter: $selectedFilter
                    )

                    if let actionMessage {
                        NotificationInlineFeedback(
                            message: actionMessage,
                            actionTitle: undoReadNotification == nil ? nil : "Annulla"
                        ) {
                            if let undoReadNotification {
                                store.markNotificationUnread(undoReadNotification)
                                self.undoReadNotification = nil
                                self.actionMessage = "Ripristinata tra le notifiche da leggere."
                            }
                        }
                    }

                    if filteredActionItems.isEmpty {
                        ActionCenterEmptyCard(filter: selectedFilter)
                    } else {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Richiede attenzione")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.tealDark)
                            Spacer()
                            Text("\(filteredActionItems.count)")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(FCTheme.coral))
                        }

                        VStack(spacing: 12) {
                            ForEach(filteredActionItems) { item in
                                ActionCenterCard(
                                    item: item,
                                    detail: item.detail(store: store),
                                    metaText: item.metaText(store: store),
                                    primaryTitle: item.primaryTitle,
                                    confirmationText: confirmationText(for: item),
                                    isConfirming: pendingActionID == item.id,
                                    cancelConfirmation: {
                                        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                                            pendingActionID = nil
                                        }
                                    },
                                    primaryAction: {
                                        performPrimaryAction(item)
                                    },
                                    openAction: {
                                        open(item)
                                    }
                                )
                            }
                        }
                    }

                    if !recentUnreadNotifications.isEmpty {
                        NotificationsRecentSection(
                            notifications: recentUnreadNotifications,
                            markRead: markRead,
                            markAllRead: markAllVisibleRead
                        )
                    }

                    if !readNotifications.isEmpty {
                        NotificationsReadArchiveSection(
                            notifications: readNotifications,
                            expanded: $readArchiveExpanded
                        )
                    }

                    NotificationsQuietRulesCard()
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Centro avvisi")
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

    private func actionCount(for filter: NotificationFilter) -> Int {
        actionItems.filter { filter == .all || $0.filter == filter }.count
    }

    private func markRead(_ notification: NotificationItem) {
        store.markNotificationRead(notification)
        undoReadNotification = notification
        actionMessage = "Spostata tra le lette."
        pendingActionID = nil
    }

    private func markAllVisibleRead() {
        for notification in recentUnreadNotifications {
            store.markNotificationRead(notification)
        }
        undoReadNotification = nil
        let subject = selectedFilter == .all ? "Gli aggiornamenti" : "Gli aggiornamenti \(selectedFilter.title.lowercased())"
        actionMessage = "\(subject) sono stati segnati come letti."
        pendingActionID = nil
    }

    private func performPrimaryAction(_ item: NotificationActionItem) {
        if item.requiresConfirmation, pendingActionID != item.id {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                pendingActionID = item.id
                actionMessage = nil
                undoReadNotification = nil
            }
            return
        }

        switch item {
        case .medication(let medication):
            store.setMedicationStatus(medicationID: medication.id, status: .taken)
            actionMessage = "\(medication.name) segnata come presa."
        case .event(let event):
            store.markCalendarEventCompleted(event)
            actionMessage = "\(event.title) segnato come completato."
        case .task(let task, _):
            store.markTaskDone(task)
            actionMessage = "\(task.title) completato."
        case .reimbursement(let reimbursement):
            store.toggleReimbursementPaid(reimbursement)
            actionMessage = "Rimborso di \(reimbursement.amount.euro) segnato come pagato."
        case .notification(let notification):
            store.markNotificationRead(notification)
            undoReadNotification = notification
            actionMessage = "Aggiornamento spostato nello storico."
            pendingActionID = nil
            return
        }

        undoReadNotification = nil
        pendingActionID = nil
    }

    private func confirmationText(for item: NotificationActionItem) -> String {
        if case .medication(let medication) = item,
           let warning = store.earlyDoseWarning(for: medication) {
            return warning.message
        }

        return item.confirmationText
    }

    private func open(_ item: NotificationActionItem) {
        selectedTab = item.targetTab
        dismiss()
    }

    private func isDueToday(_ task: CareTask) -> Bool {
        TaskDueDateText.isDueToday(task)
    }

    private func shouldShowTask(_ task: CareTask) -> Bool {
        isDueToday(task) || isOverdue(task)
    }

    private func isOverdue(_ task: CareTask) -> Bool {
        if let dueDate = task.dueDate {
            return dueDate < AgendaCalendar.calendar.startOfDay(for: AgendaCalendar.referenceDate)
        }

        let dueText = task.dueText.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return dueText.localizedCaseInsensitiveContains("ieri") || dueText.localizedCaseInsensitiveContains("scad")
    }

    private func sortTasks(_ lhs: CareTask, _ rhs: CareTask) -> Bool {
        if isOverdue(lhs) != isOverdue(rhs) {
            return isOverdue(lhs)
        }
        if lhs.priority != rhs.priority {
            return lhs.priority.sortRank > rhs.priority.sortRank
        }
        return (lhs.dueDate ?? .distantFuture) < (rhs.dueDate ?? .distantFuture)
    }

    private func eventSortValue(_ event: CareEvent) -> Date {
        if let scheduledDate = event.scheduledDate {
            return scheduledDate
        }
        return AgendaCalendar.eventDate(for: event) ?? .distantFuture
    }
}

private enum NotificationFilter: String, CaseIterable, Identifiable {
    case all
    case medications
    case agenda
    case tasks
    case board
    case expenses

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "Tutte"
        case .medications: "Farmaci"
        case .agenda: "Agenda"
        case .tasks: "Compiti"
        case .board: "Bacheca"
        case .expenses: "Spese"
        }
    }

    var symbol: String {
        switch self {
        case .all: "bell"
        case .medications: "pills"
        case .agenda: "calendar"
        case .tasks: "checklist"
        case .board: "rectangle.stack"
        case .expenses: "eurosign.circle"
        }
    }

    func includes(_ kind: NotificationKind) -> Bool {
        switch self {
        case .all:
            true
        case .medications:
            kind == .medication
        case .agenda:
            kind == .appointment
        case .tasks:
            kind == .task
        case .board:
            kind == .doctorNote
        case .expenses:
            kind == .expense
        }
    }
}

private extension NotificationItem {
    var requiresConfirmation: Bool {
        kind == .medication || kind == .task
    }
}

private enum NotificationActionItem: Identifiable {
    case medication(Medication)
    case event(CareEvent)
    case task(CareTask, isOverdue: Bool)
    case reimbursement(Reimbursement)
    case notification(NotificationItem)

    var id: String {
        switch self {
        case .medication(let medication):
            "medication-\(medication.id.uuidString)"
        case .event(let event):
            "event-\(event.id.uuidString)"
        case .task(let task, _):
            "task-\(task.id.uuidString)"
        case .reimbursement(let reimbursement):
            "reimbursement-\(reimbursement.id.uuidString)"
        case .notification(let notification):
            "notification-\(notification.id.uuidString)"
        }
    }

    var relatedItemID: UUID? {
        switch self {
        case .medication(let medication):
            medication.id
        case .event(let event):
            event.id
        case .task(let task, _):
            task.id
        case .reimbursement(let reimbursement):
            reimbursement.sourceExpenseID
        case .notification(let notification):
            notification.relatedItemID
        }
    }

    var notificationID: UUID? {
        if case .notification(let notification) = self {
            return notification.id
        }
        return nil
    }

    var filter: NotificationFilter {
        switch self {
        case .medication:
            .medications
        case .event:
            .agenda
        case .task:
            .tasks
        case .reimbursement:
            .expenses
        case .notification(let notification):
            notification.kind == .expense ? .expenses : .board
        }
    }

    var title: String {
        switch self {
        case .medication(let medication):
            medication.name
        case .event(let event):
            event.title
        case .task(let task, _):
            task.title
        case .reimbursement(let reimbursement):
            reimbursement.note
        case .notification(let notification):
            notification.title
        }
    }

    var kindLabel: String {
        switch self {
        case .medication:
            "Farmaco"
        case .event:
            "Agenda"
        case .task:
            "Compito"
        case .reimbursement:
            "Spese"
        case .notification(let notification):
            notification.kind.notificationLabel.capitalized
        }
    }

    var badgeText: String {
        switch self {
        case .medication(let medication):
            medication.todayStatus == .missed ? "Saltato" : "Da prendere"
        case .event(let event):
            "\(event.priority.rawValue) priorita"
        case .task(let task, let isOverdue):
            isOverdue ? "In ritardo" : "\(task.priority.rawValue) priorita"
        case .reimbursement:
            "Da saldare"
        case .notification:
            "Nuovo"
        }
    }

    var symbol: String {
        switch self {
        case .medication:
            "pills.fill"
        case .event(let event):
            event.category.symbol
        case .task:
            "checklist"
        case .reimbursement:
            "arrow.clockwise.circle.fill"
        case .notification(let notification):
            notification.kind.symbol
        }
    }

    var tint: Color {
        switch self {
        case .medication(let medication):
            medication.todayStatus == .missed ? FCTheme.coral : FCTheme.teal
        case .event(let event):
            FCTheme.taskTint(event.priority)
        case .task(let task, let isOverdue):
            isOverdue ? FCTheme.coral : FCTheme.taskTint(task.priority)
        case .reimbursement:
            FCTheme.amber
        case .notification(let notification):
            notification.kind.tint
        }
    }

    var softTint: Color {
        switch self {
        case .medication(let medication):
            medication.todayStatus == .missed ? FCTheme.coralSoft : FCTheme.tealSoft
        case .event(let event):
            FCTheme.taskTint(event.priority).opacity(0.14)
        case .task(let task, let isOverdue):
            (isOverdue ? FCTheme.coral : FCTheme.taskTint(task.priority)).opacity(0.14)
        case .reimbursement:
            FCTheme.amberSoft
        case .notification(let notification):
            notification.kind.softTint
        }
    }

    var primaryTitle: String? {
        switch self {
        case .medication:
            "Segna presa"
        case .event:
            "Completa"
        case .task:
            "Completa"
        case .reimbursement:
            "Segna pagato"
        case .notification:
            "Segna letta"
        }
    }

    var openTitle: String {
        switch self {
        case .medication:
            "Apri farmaci"
        case .event:
            "Apri agenda"
        case .task:
            "Apri compiti"
        case .reimbursement:
            "Apri spese"
        case .notification:
            "Apri"
        }
    }

    var requiresConfirmation: Bool {
        switch self {
        case .medication, .event, .task, .reimbursement:
            true
        case .notification:
            false
        }
    }

    var confirmationText: String {
        switch self {
        case .medication:
            "Confermi che e stata presa?"
        case .event:
            "Segnare l'evento come completato?"
        case .task:
            "Confermi il compito completato?"
        case .reimbursement:
            "Confermi il rimborso pagato?"
        case .notification:
            "Segnare come letta?"
        }
    }

    var targetTab: AppTab {
        switch self {
        case .medication:
            .medications
        case .event:
            .agenda
        case .task:
            .tasks
        case .reimbursement:
            .expenses
        case .notification(let notification):
            notification.kind == .doctorNote ? .diary : .expenses
        }
    }

    func detail(store: FiloCuraStore) -> String {
        switch self {
        case .medication(let medication):
            return "\(medication.dosage) · \(medication.frequency)"
        case .event(let event):
            let place = event.location.trimmingCharacters(in: .whitespacesAndNewlines)
            return place.isEmpty ? event.category.rawValue : "\(event.category.rawValue) · \(place)"
        case .task(let task, let isOverdue):
            let prefix = isOverdue ? "Scaduto" : "Scadenza"
            return "\(prefix): \(TaskDueDateText.string(for: task))"
        case .reimbursement(let reimbursement):
            return "\(store.memberName(for: reimbursement.debtor)) deve \(reimbursement.amount.euro) a \(store.memberName(for: reimbursement.creditor))"
        case .notification(let notification):
            return notification.detail
        }
    }

    func metaText(store: FiloCuraStore) -> String {
        switch self {
        case .medication(let medication):
            return "Ore \(medication.timeText)"
        case .event(let event):
            return "\(event.timeText) · \(store.memberName(for: event.assignedTo))"
        case .task(let task, _):
            return "Assegnato a \(store.memberName(for: task.assignedTo))"
        case .reimbursement:
            return "Rimborso familiare"
        case .notification(let notification):
            return notification.timeText
        }
    }
}

private extension TaskPriority {
    var sortRank: Int {
        switch self {
        case .low: 0
        case .medium: 1
        case .high: 2
        }
    }
}

private struct ActionCenterSummaryCard: View {
    let actionCount: Int
    let filteredCount: Int
    let unreadCount: Int
    let filterTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ZStack(alignment: .topTrailing) {
                    FCIconBubble(symbol: actionCount == 0 ? "checkmark.seal.fill" : "bell.badge.fill", tint: actionCount == 0 ? FCTheme.green : FCTheme.coral, softTint: actionCount == 0 ? FCTheme.greenSoft : FCTheme.coralSoft, size: 58)
                    if actionCount > 0 {
                        Text("\(actionCount)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(minWidth: 24, minHeight: 24)
                            .background(Circle().fill(FCTheme.coral))
                            .offset(x: 4, y: -5)
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(actionCount == 0 ? "Tutto sotto controllo" : "Richiede attenzione")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(2)
                    Text(filterTitle == "Tutte" ? "Azioni vere da gestire oggi: farmaci, agenda, compiti e rimborsi." : "Filtro attivo: \(filterTitle).")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .layoutPriority(1)
            }

            HStack(spacing: 10) {
                NotificationMiniMetric(title: "Azioni", value: "\(actionCount)", tint: actionCount == 0 ? FCTheme.green : FCTheme.coral)
                NotificationMiniMetric(title: "Nel filtro", value: "\(filteredCount)", tint: FCTheme.teal)
                NotificationMiniMetric(title: "Non lette", value: "\(unreadCount)", tint: unreadCount == 0 ? FCTheme.green : FCTheme.amber)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [actionCount == 0 ? FCTheme.greenSoft : FCTheme.coralSoft, FCTheme.surface], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke((actionCount == 0 ? FCTheme.green : FCTheme.coral).opacity(0.18), lineWidth: 1))
        .shadow(color: (actionCount == 0 ? FCTheme.green : FCTheme.coral).opacity(0.10), radius: 22, x: 0, y: 10)
    }
}

private struct ActionCenterCard: View {
    let item: NotificationActionItem
    let detail: String
    let metaText: String
    let primaryTitle: String?
    let confirmationText: String
    let isConfirming: Bool
    let cancelConfirmation: () -> Void
    let primaryAction: () -> Void
    let openAction: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.symbol)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(item.tint)
                .frame(width: 52, height: 52)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(item.softTint))

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    Text(item.kindLabel)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(item.tint)
                    Text(item.badgeText)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(item.tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(item.softTint))
                    Spacer(minLength: 0)
                    Text(metaText)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(FCTheme.mutedText)
                        .lineLimit(1)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(2)
                    Text(detail)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if isConfirming {
                    HStack(spacing: 8) {
                        Text(confirmationText)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(item.tint)
                            .lineLimit(2)
                            .minimumScaleFactor(0.78)
                        Spacer(minLength: 0)
                        Button("Annulla", action: cancelConfirmation)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        Button("Conferma", action: primaryAction)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(item.tint))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(item.softTint))
                } else {
                    HStack(spacing: 8) {
                        if let primaryTitle {
                            Button(action: primaryAction) {
                                NotificationActionPill(title: primaryTitle, tint: item.tint, filled: true)
                            }
                            .buttonStyle(.plain)
                        }

                        Button(action: openAction) {
                            NotificationActionPill(title: item.openTitle, tint: FCTheme.teal, filled: false)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .layoutPriority(1)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(item.tint.opacity(0.16), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.055), radius: 15, x: 0, y: 7)
    }
}

private struct ActionCenterEmptyCard: View {
    let filter: NotificationFilter

    var body: some View {
        HStack(spacing: 13) {
            FCIconBubble(symbol: "checkmark.seal.fill", tint: FCTheme.green, softTint: FCTheme.greenSoft, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(filter == .all ? "Nessuna azione aperta" : "Niente in \(filter.title.lowercased())")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("Quando qualcosa richiede una scelta o una conferma, apparira qui.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(15)
        .fcCard(radius: 20)
    }
}

private struct NotificationsRecentSection: View {
    let notifications: [NotificationItem]
    let markRead: (NotificationItem) -> Void
    let markAllRead: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Aggiornamenti")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.tealDark)
                    Text("Informazioni utili, senza azione urgente.")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(FCTheme.mutedText)
                }
                Spacer()
                Button("Segna letti", action: markAllRead)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
            }

            VStack(spacing: 8) {
                ForEach(notifications) { notification in
                    NotificationRecentActionRow(notification: notification) {
                        markRead(notification)
                    }
                }
            }
        }
    }
}

private struct NotificationRecentActionRow: View {
    let notification: NotificationItem
    let markRead: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: notification.kind.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(notification.kind.tint)
                .frame(width: 32, height: 32)
                .background(Circle().fill(notification.kind.softTint))

            VStack(alignment: .leading, spacing: 2) {
                Text(notification.title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                Text(notification.detail)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button("Letta", action: markRead)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(FCTheme.teal)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Capsule().fill(FCTheme.tealSoft))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
    }
}

private struct NotificationsSummaryCard: View {
    let unreadCount: Int
    let totalCount: Int
    let filterTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ZStack(alignment: .topTrailing) {
                    FCIconBubble(symbol: unreadCount == 0 ? "bell.badge" : "bell.badge.fill", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 58)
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
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(2)
                    Text(filterTitle == "Tutte" ? "Avvisi essenziali per visite, farmaci, compiti e spese." : "Filtro attivo: \(filterTitle).")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .layoutPriority(1)
            }

            HStack(spacing: 10) {
                NotificationMiniMetric(title: "Da leggere", value: "\(unreadCount)", tint: unreadCount == 0 ? FCTheme.green : FCTheme.coral)
                NotificationMiniMetric(title: "Nel filtro", value: "\(totalCount)", tint: FCTheme.teal)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [FCTheme.tealSoft, FCTheme.surface], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(FCTheme.teal.opacity(0.18), lineWidth: 1))
        .shadow(color: FCTheme.teal.opacity(0.10), radius: 22, x: 0, y: 10)
    }
}

private struct NotificationFilterBar: View {
    @Binding var selection: NotificationFilter
    let count: (NotificationFilter) -> Int

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(NotificationFilter.allCases) { filter in
                    let isSelected = filter == selection
                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                            selection = filter
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: filter.symbol)
                                .font(.system(size: 13, weight: .bold))
                            Text(filter.title)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                            Text("\(count(filter))")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(isSelected ? FCTheme.tealDark : FCTheme.mutedText)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(isSelected ? Color.white.opacity(0.72) : FCTheme.surface))
                        }
                        .foregroundStyle(isSelected ? .white : FCTheme.tealDark)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(isSelected ? FCTheme.teal : FCTheme.surface))
                        .overlay(Capsule().stroke(isSelected ? FCTheme.teal : FCTheme.border.opacity(0.65), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 1)
        }
    }
}

private struct NotificationsTodayCard: View {
    let medicationCount: Int
    let eventCount: Int
    let taskCount: Int
    let nextTitle: String?
    @Binding var selectedFilter: NotificationFilter

    private var hasDayItems: Bool {
        medicationCount + eventCount + taskCount > 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                FCIconBubble(symbol: "sun.max.fill", tint: FCTheme.amber, softTint: FCTheme.amberSoft, size: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text("La giornata")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(hasDayItems ? "Cose da seguire oggi." : "Nessuna urgenza prevista oggi.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 9) {
                NotificationsDayMetric(
                    title: "Farmaci",
                    value: "\(medicationCount)",
                    symbol: "pills.fill",
                    tint: medicationCount == 0 ? FCTheme.green : FCTheme.coral,
                    isSelected: selectedFilter == .medications
                ) {
                    selectedFilter = selectedFilter == .medications ? .all : .medications
                }
                NotificationsDayMetric(
                    title: "Agenda",
                    value: "\(eventCount)",
                    symbol: "calendar",
                    tint: FCTheme.blue,
                    isSelected: selectedFilter == .agenda
                ) {
                    selectedFilter = selectedFilter == .agenda ? .all : .agenda
                }
                NotificationsDayMetric(
                    title: "Compiti",
                    value: "\(taskCount)",
                    symbol: "checklist",
                    tint: taskCount == 0 ? FCTheme.green : FCTheme.amber,
                    isSelected: selectedFilter == .tasks
                ) {
                    selectedFilter = selectedFilter == .tasks ? .all : .tasks
                }
            }

            if let nextTitle {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.forward.circle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(FCTheme.teal)
                    Text("Prossimo: \(nextTitle)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(FCTheme.tealDark)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Capsule().fill(FCTheme.tealSoft))
            }
        }
        .padding(16)
        .fcCard(radius: 22)
    }
}

private struct NotificationInlineFeedback: View {
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(FCTheme.green)
            Text(message)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(FCTheme.tealDark)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.greenSoft))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.green.opacity(0.18), lineWidth: 1))
    }
}

private struct NotificationsDayMetric: View {
    let title: String
    let value: String
    let symbol: String
    let tint: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(tint.opacity(isSelected ? 0.22 : 0.13)))
                Text(value)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(isSelected ? tint.opacity(0.08) : FCTheme.surface))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(isSelected ? tint.opacity(0.55) : FCTheme.border.opacity(0.45), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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

private struct NotificationEmptyInboxCard: View {
    let filter: NotificationFilter

    var body: some View {
        HStack(spacing: 13) {
            FCIconBubble(symbol: "checkmark.seal.fill", tint: FCTheme.green, softTint: FCTheme.greenSoft, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(filter == .all ? "Niente da leggere" : "Niente in \(filter.title.lowercased())")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("Le notifiche già gestite restano sotto, compatte, senza occupare spazio.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(15)
        .fcCard(radius: 20)
    }
}

private struct NotificationsReadArchiveSection: View {
    let notifications: [NotificationItem]
    @Binding var expanded: Bool

    private var visibleNotifications: [NotificationItem] {
        expanded ? notifications : Array(notifications.prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lette")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.tealDark)
                    Text("\(notifications.count) archiviate")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(FCTheme.mutedText)
                }
                Spacer()
                if notifications.count > 3 {
                    Button(expanded ? "Comprimi" : "Mostra") {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                            expanded.toggle()
                        }
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
                }
            }

            VStack(spacing: 7) {
                ForEach(visibleNotifications) { notification in
                    NotificationCompactRow(notification: notification)
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface.opacity(0.72)))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
        }
    }
}

private struct NotificationCompactRow: View {
    let notification: NotificationItem

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: notification.kind.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(notification.kind.tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(notification.kind.softTint))

            VStack(alignment: .leading, spacing: 2) {
                Text(notification.title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                Text(notification.detail)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(notification.timeText.lowercased() == "ora" ? "ora" : notification.timeText)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(FCTheme.background.opacity(0.45)))
    }
}

private struct NotificationCard: View {
    let notification: NotificationItem
    let primaryTitle: String
    let primaryFilled: Bool
    let isConfirming: Bool
    let markRead: () -> Void
    let cancelConfirmation: () -> Void
    let primaryAction: () -> Void

    private var tint: Color {
        notification.isRead ? FCTheme.mutedText : notification.kind.tint
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(spacing: 7) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: notification.kind.symbol)
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 52, height: 52)
                        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(notification.kind.softTint))

                    if !notification.isRead {
                        Circle()
                            .fill(notification.kind.tint)
                            .frame(width: 11, height: 11)
                            .overlay(Circle().stroke(FCTheme.surface, lineWidth: 2))
                            .offset(x: 2, y: -2)
                    }
                }

                Text(notification.kind.notificationLabel)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(tint)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .frame(width: 62)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("FiloCura")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(FCTheme.text)
                    Spacer(minLength: 0)
                    Text(notification.timeText.lowercased() == "ora" ? "ora" : notification.timeText)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(FCTheme.mutedText)
                }

                VStack(alignment: .leading, spacing: 3) {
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

                if isConfirming {
                    HStack(spacing: 8) {
                        Text(notification.kind == .medication ? "Confermi presa?" : "Confermi completato?")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(notification.kind.tint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                        Spacer(minLength: 0)
                        Button("Annulla", action: cancelConfirmation)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        Button("Conferma", action: primaryAction)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(notification.kind.tint))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(notification.kind.softTint))
                } else {
                    HStack(spacing: 8) {
                        Button(action: primaryAction) {
                            NotificationActionPill(title: primaryTitle, tint: notification.kind.tint, filled: primaryFilled)
                        }
                        .buttonStyle(.plain)

                        if !notification.isRead {
                            Button(action: markRead) {
                                NotificationActionPill(title: "Segna letta", tint: FCTheme.mutedText, filled: false)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .layoutPriority(1)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(FCTheme.surface.opacity(notification.isRead ? 0.72 : 1))
        )
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(FCTheme.border.opacity(0.58), lineWidth: 1))
        .shadow(color: Color.black.opacity(notification.isRead ? 0.02 : 0.06), radius: 15, x: 0, y: 7)
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityLabel("\(notification.kind.rawValue), \(notification.title)")
    }
}

private struct NotificationActionPill: View {
    let title: String
    let tint: Color
    let filled: Bool

    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(filled ? .white : tint)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minWidth: 78)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(filled ? tint : tint.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(tint.opacity(filled ? 0 : 0.28), lineWidth: 1)
            )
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

    var notificationLabel: String {
        switch self {
        case .appointment: "APPUNTAMENTO"
        case .medication: "FARMACO"
        case .task: "COMPITO"
        case .doctorNote: "NUOVO POST"
        case .expense: "SPESA"
        }
    }
}
