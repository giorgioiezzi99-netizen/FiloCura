//
//  ContentView.swift
//  FiloCura
//
//  Created by Giorgio Iezzi on 2026-05-13.
//

import Combine
import SwiftUI

struct ContentView: View {
    @AppStorage(FiloFirstRunKeys.didCompleteOnboarding) private var didCompleteOnboarding = false
    @AppStorage(FiloFirstRunKeys.launchMode) private var launchMode = "demo"
    @AppStorage(FiloFirstRunKeys.personName) private var savedPersonName = ""
    @AppStorage(FiloFirstRunKeys.relationName) private var savedRelationName = ""
    @AppStorage(FiloFirstRunKeys.city) private var savedCity = ""
    @AppStorage(FiloFirstRunKeys.userName) private var savedUserName = ""
    @AppStorage(FiloFirstRunKeys.userRole) private var savedUserRole = MemberRole.referente.rawValue
    @AppStorage(FiloFirstRunKeys.focusAreas) private var savedFocusAreas = ""
    @AppStorage(FiloFirstRunKeys.homeGuideDismissed) private var homeGuideDismissed = false
    @StateObject private var store: FiloCuraStore
    @StateObject private var appLock = FiloAppLock()
    @Environment(\.scenePhase) private var scenePhase
    @State private var didDismissOnboardingPreview = false
    private let bypassOnboardingForUITests: Bool
    private let previewOnboardingForLaunch: Bool

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let bypassOnboardingForUITests = arguments.contains("-uiTestingSkipOnboarding")
        let previewOnboardingForLaunch = arguments.contains("-debugShowOnboarding")
        if previewOnboardingForLaunch || arguments.contains("-debugResetSpaceOnboarding") {
            UserDefaults.standard.set(false, forKey: FiloFirstRunKeys.spaceCreationOnboardingSeen)
        }
        let didFinishOnboarding = bypassOnboardingForUITests || UserDefaults.standard.bool(forKey: FiloFirstRunKeys.didCompleteOnboarding)
        let usesTemporaryPreviewState = previewOnboardingForLaunch
        self.bypassOnboardingForUITests = bypassOnboardingForUITests
        self.previewOnboardingForLaunch = previewOnboardingForLaunch
        _store = StateObject(
            wrappedValue: FiloCuraStore(
                seed: (bypassOnboardingForUITests || usesTemporaryPreviewState) ? .sample : Self.initialSeed(),
                shouldLoadPersisted: didFinishOnboarding && !bypassOnboardingForUITests && !usesTemporaryPreviewState,
                autosaves: didFinishOnboarding && !bypassOnboardingForUITests && !usesTemporaryPreviewState
            )
        )
    }

    var body: some View {
        Group {
            if previewOnboardingForLaunch && !didDismissOnboardingPreview {
                FirstRunOnboardingView { _ in
                    didDismissOnboardingPreview = true
                }
                .environmentObject(store)
            } else if bypassOnboardingForUITests || didCompleteOnboarding {
                FiloCuraRootView()
                    .environmentObject(store)
                    .environmentObject(appLock)
                    .overlay {
                        if !appLock.isUnlocked {
                            FiloAppLockScreen(appLock: appLock)
                        }
                    }
                    .onAppear {
                        if !appLock.isUnlocked {
                            appLock.unlock()
                        }
                    }
                    .onChange(of: scenePhase) { _, newPhase in
                        if newPhase == .background {
                            appLock.lockIfEnabled()
                        }
                    }
            } else {
                FirstRunOnboardingView { configuration in
                    completeOnboarding(configuration)
                }
                .environmentObject(store)
            }
        }
        .preferredColorScheme(.light)
    }

    private func completeOnboarding(_ configuration: OnboardingConfiguration) {
        if configuration.usesDemo {
            launchMode = "demo"
            store.reset(to: .sample)
        } else {
            launchMode = "clean"
            savedPersonName = configuration.personName
            savedRelationName = configuration.relationName
            savedCity = configuration.city
            savedUserName = configuration.userName
            savedUserRole = configuration.userRole.rawValue
            savedFocusAreas = configuration.focusAreas.map(\.rawValue).sorted().joined(separator: ",")
            store.reset(to: configuration.seed)
        }

        homeGuideDismissed = false
        didCompleteOnboarding = true
        store.enablePersistence()
    }

    private static func initialSeed() -> FiloCuraSeed {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: FiloFirstRunKeys.didCompleteOnboarding),
              defaults.string(forKey: FiloFirstRunKeys.launchMode) == "clean" else {
            return .sample
        }

        let roleValue = defaults.string(forKey: FiloFirstRunKeys.userRole) ?? MemberRole.referente.rawValue
        let role = MemberRole(rawValue: roleValue) ?? .referente

        return .starter(
            personName: defaults.string(forKey: FiloFirstRunKeys.personName) ?? "",
            relationName: defaults.string(forKey: FiloFirstRunKeys.relationName) ?? "",
            city: defaults.string(forKey: FiloFirstRunKeys.city) ?? "",
            userName: defaults.string(forKey: FiloFirstRunKeys.userName) ?? "",
            userRole: role
        )
    }
}

enum FiloFirstRunKeys {
    static let didCompleteOnboarding = "filocura.didCompleteOnboarding"
    static let launchMode = "filocura.launchMode"
    static let personName = "filocura.onboarding.personName"
    static let relationName = "filocura.onboarding.relationName"
    static let city = "filocura.onboarding.city"
    static let userName = "filocura.onboarding.userName"
    static let userRole = "filocura.onboarding.userRole"
    static let focusAreas = "filocura.onboarding.focusAreas"
    static let homeGuideDismissed = "filocura.homeGuideDismissed"
    static let spaceCreationOnboardingSeen = "filocura.spaceCreationOnboardingSeen"
}

private enum FiloCuraDeepLink {
    static func areaID(for url: URL) -> UUID? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let areaIDText = components.queryItems?.first(where: { $0.name == "area" })?.value else {
            return nil
        }

        return UUID(uuidString: areaIDText)
    }

    static func tab(for url: URL) -> AppTab? {
        guard url.scheme?.lowercased() == "filocura" else { return nil }

        let routeParts = ([url.host] + url.pathComponents.filter { $0 != "/" }.map(Optional.some))
            .compactMap { $0?.lowercased() }
            .filter { !$0.isEmpty && $0 != "app" }

        for route in routeParts {
            switch route {
            case "oggi", "today", "giornata":
                return .today
            case "agenda", "visita", "visite":
                return .agenda
            case "farmaci", "farmaco", "medicazioni":
                return .medications
            case "famiglia", "membri":
                return .members
            case "compiti", "task", "tasks":
                return .tasks
            case "spese", "spesa":
                return .expenses
            case "diario", "bacheca", "note":
                return .diary
            case "fascicolo", "documenti":
                return .folder
            default:
                continue
            }
        }

        return nil
    }
}

struct FiloCuraRootView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: AppTab
    @State private var showAddHub = false
    @State private var quickAction: QuickAction?
    @State private var showEventComposer = false
    @State private var agendaFocusDate: Date?

    init(initialTab: AppTab = .initialLaunchTab) {
        _selectedTab = State(initialValue: initialTab)
    }

    var body: some View {
        ZStack {
            FiloGradientBackground()

            Group {
                switch selectedTab {
                case .today:
                    DashboardView(selectedTab: $selectedTab) {
                        showAddHub = true
                    }
                case .agenda:
                    AgendaView(focusDate: $agendaFocusDate)
                case .folder:
                    FascicoloView()
                case .medications:
                    FarmaciView()
                case .expenses:
                    SpeseView()
                case .tasks:
                    CompitiView()
                case .diary:
                    DiarioView()
                case .members:
                    MembriView()
                case .more:
                    MoreSectionsView { tab in
                        selectedTab = tab
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FiloTabBar(selectedTab: $selectedTab)
        }
        .sheet(isPresented: $showAddHub) {
            AddActionHubSheet { action in
                if action == .appointment {
                    showEventComposer = true
                } else {
                    quickAction = action
                }
            }
        }
        .sheet(item: $quickAction) { action in
            QuickActionSheet(action: action)
                .environmentObject(store)
        }
        .sheet(isPresented: $showEventComposer) {
            QuickAgendaForm(initialDate: AgendaCalendar.referenceDate) { savedDate in
                agendaFocusDate = savedDate
                selectedTab = .agenda
            }
                .environmentObject(store)
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-uiTestingHouseholdArea") {
                if let household = store.careAreas.first(where: { $0.kind == .household }) {
                    store.selectArea(household)
                } else {
                    store.createHouseholdArea()
                }
            }
            store.refreshForCurrentDay()
            store.applyPendingWidgetActions()
            store.syncWidgetSnapshot()
            FiloLocalNotificationScheduler.shared.syncNow(store: store)
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else {
                // Il salvataggio e coalescente: uscendo dall'app va scritto
                // subito quello che e ancora in attesa.
                store.flushPendingPersistence()
                return
            }
            store.refreshForCurrentDay()
            store.applyPendingWidgetActions()
            store.syncWidgetSnapshot()
            FiloLocalNotificationScheduler.shared.syncSoon(store: store)
        }
        .onReceive(store.objectWillChange) { _ in
            FiloLocalNotificationScheduler.shared.syncSoon(store: store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .filoMedicationStatusChanged).receive(on: DispatchQueue.main)) { notification in
            guard let medicationID = notification.userInfo?[FiloNotificationPayload.itemID] as? UUID,
                  let statusText = notification.userInfo?[FiloNotificationPayload.status] as? String,
                  let status = MedicationDoseStatus(rawValue: statusText) else { return }
            store.setMedicationStatus(medicationID: medicationID, status: status)
            FiloLocalNotificationScheduler.shared.syncSoon(store: store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .filoTaskCompleted).receive(on: DispatchQueue.main)) { notification in
            guard let taskID = notification.userInfo?[FiloNotificationPayload.itemID] as? UUID else { return }
            store.markTaskDone(taskID: taskID)
            FiloLocalNotificationScheduler.shared.syncSoon(store: store)
        }
        .onOpenURL { url in
            openDeepLink(url)
        }
    }

    private func openDeepLink(_ url: URL) {
        guard let tab = FiloCuraDeepLink.tab(for: url) else { return }

        if let areaID = FiloCuraDeepLink.areaID(for: url) {
            store.selectArea(id: areaID)
        }

        if tab == .agenda {
            agendaFocusDate = AgendaCalendar.referenceDate
        }

        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            selectedTab = tab
        }
    }
}

private struct MoreSectionsView: View {
    @EnvironmentObject private var store: FiloCuraStore
    let navigate: (AppTab) -> Void

    private var items: [MoreSectionItem] {
        [
            store.spaceProfile.prefersMedicationsInTabBar
                ? MoreSectionItem(
                    tab: .expenses,
                    title: "Spese",
                    subtitle: "Costi, rimborsi e ricevute",
                    symbol: AppTab.expenses.symbol,
                    tint: FCTheme.green
                )
                : MoreSectionItem(
                    tab: .medications,
                    title: "Salute e farmaci",
                    subtitle: "Promemoria, se servono",
                    symbol: AppTab.medications.symbol,
                    tint: FCTheme.coral
                ),
            MoreSectionItem(
                tab: .tasks,
                title: "Compiti",
                subtitle: "Cose da fare e responsabilità",
                symbol: AppTab.tasks.symbol,
                tint: FCTheme.amber
            ),
            MoreSectionItem(
                tab: .diary,
                title: "Bacheca",
                subtitle: "Aggiornamenti, note e foto",
                symbol: AppTab.diary.symbol,
                tint: FCTheme.coral
            ),
            MoreSectionItem(
                tab: .members,
                title: "Membri",
                subtitle: "Famiglia e cerchia di cura",
                symbol: AppTab.members.symbol,
                tint: FCTheme.blue
            )
        ]
    }

    var body: some View {
        FiloScreen(title: "Altro", subtitle: "Spese, compiti, bacheca e famiglia", showsAreaSwitcher: true) {
            VStack(spacing: 12) {
                ForEach(items) { item in
                    Button {
                        navigate(item.tab)
                    } label: {
                        HStack(spacing: 14) {
                            FCIconBubble(symbol: item.symbol, tint: item.tint, softTint: item.tint.opacity(0.14), size: 54)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title)
                                    .font(.system(size: 21, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.text)
                                Text(item.subtitle)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(FCTheme.mutedText)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                            }
                            .layoutPriority(1)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                        }
                        .padding(16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    .fcCard(radius: 20)
                }
            }
        }
    }
}

private struct MoreSectionItem: Identifiable {
    let tab: AppTab
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color

    var id: String { tab.id }
}

private struct AddActionHubSheet: View {
    @Environment(\.dismiss) private var dismiss
    let select: (QuickAction) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(QuickAction.allCases) { action in
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                            select(action)
                        }
                    } label: {
                        VStack(spacing: 12) {
                            Image(systemName: action.symbol)
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(tint(for: action))
                                .frame(width: 56, height: 56)
                                .background(Circle().fill(softTint(for: action)))
                            Text(action.rawValue)
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 132)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.48), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Aggiungi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
            }
        }
        .presentationDetents([.height(380), .medium])
        .presentationBackground(FCTheme.background)
    }

    private func tint(for action: QuickAction) -> Color {
        switch action {
        case .appointment: FCTheme.teal
        case .expense: FCTheme.green
        case .note: FCTheme.amber
        case .task: FCTheme.coral
        }
    }

    private func softTint(for action: QuickAction) -> Color {
        switch action {
        case .appointment: FCTheme.tealSoft
        case .expense: FCTheme.greenSoft
        case .note: FCTheme.amberSoft
        case .task: FCTheme.coralSoft
        }
    }
}

#Preview {
    ContentView()
}
