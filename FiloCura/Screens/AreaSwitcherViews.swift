import SwiftUI

// Switcher e gestione degli spazi di cura (aree): pulsante, sheet,
// onboarding spazi, creazione e rinomina. Estratto da DashboardView.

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
    @State private var areaToDelete: CareArea?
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
                                canDelete: store.canDeleteArea(id: area.id),
                                isBeingDragged: draggedAreaID == area.id,
                                select: {
                                    guard !isEditing else { return }
                                    store.selectArea(area)
                                    dismiss()
                                },
                                rename: {
                                    areaToRename = area
                                },
                                delete: {
                                    areaToDelete = area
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
            .confirmationDialog(
                "Eliminare \(areaToDelete?.name ?? "questa gestione")?",
                isPresented: Binding(
                    get: { areaToDelete != nil },
                    set: { if !$0 { areaToDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Elimina definitivamente", role: .destructive) {
                    if let areaToDelete {
                        store.deleteArea(id: areaToDelete.id)
                    }
                    areaToDelete = nil
                }
                Button("Annulla", role: .cancel) {
                    areaToDelete = nil
                }
            } message: {
                Text("Verranno eliminati appuntamenti, documenti, spese, note e allegati di questa gestione. L'operazione non si puo annullare.")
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
    var canDelete: Bool = false
    let isBeingDragged: Bool
    let select: () -> Void
    let rename: () -> Void
    var delete: () -> Void = {}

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

                        if canDelete {
                            Button(action: delete) {
                                Image(systemName: "trash")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(FCTheme.coral)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(FCTheme.coralSoft))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Elimina \(area.name)")
                        }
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

