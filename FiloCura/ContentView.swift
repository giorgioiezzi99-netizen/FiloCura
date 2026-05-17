//
//  ContentView.swift
//  FiloCura
//
//  Created by Giorgio Iezzi on 2026-05-13.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var store = FiloCuraStore()

    var body: some View {
        FiloCuraRootView()
            .environmentObject(store)
    }
}

struct FiloCuraRootView: View {
    @EnvironmentObject private var store: FiloCuraStore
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
    }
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
