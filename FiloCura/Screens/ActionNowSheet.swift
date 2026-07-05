import SwiftUI

/// Il campanello della Home apre questo riepilogo compatto delle cose
/// ancora aperte oggi (farmaci, appuntamenti, compiti), derivate dai dati.
/// Sostituisce il vecchio centro notifiche in-app, che duplicava le
/// notifiche di sistema con un inbox parallelo.
struct ActionNowSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedTab: AppTab
    @State private var earlyDoseWarning: MedicationEarlyDoseWarning?

    private var medications: [Medication] { store.actionNowMedications }
    private var events: [CareEvent] { store.actionNowEvents() }
    private var tasks: [CareTask] { store.actionNowTasks() }
    private var isAllDone: Bool { medications.isEmpty && events.isEmpty && tasks.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    if isAllDone {
                        allDoneCard
                    } else {
                        if !medications.isEmpty {
                            SectionTitle(title: "Farmaci da prendere")
                            VStack(spacing: 10) {
                                ForEach(medications) { medication in
                                    medicationRow(medication)
                                }
                            }
                        }

                        if !events.isEmpty {
                            SectionTitle(title: "Appuntamenti di oggi")
                            VStack(spacing: 10) {
                                ForEach(events) { event in
                                    eventRow(event)
                                }
                            }
                        }

                        if !tasks.isEmpty {
                            SectionTitle(title: "Compiti in scadenza")
                            VStack(spacing: 10) {
                                ForEach(tasks) { task in
                                    taskRow(task)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, FCTheme.screenPadding)
                .padding(.vertical, 16)
            }
            .fcScreenBackground()
            .navigationTitle("Da fare adesso")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .confirmationDialog(
            "Dose in anticipo",
            isPresented: Binding(
                get: { earlyDoseWarning != nil },
                set: { if !$0 { earlyDoseWarning = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Conferma: già presa") {
                if let earlyDoseWarning {
                    store.setMedicationStatus(medicationID: earlyDoseWarning.medicationID, status: .taken)
                }
                earlyDoseWarning = nil
            }
            Button("Annulla", role: .cancel) {
                earlyDoseWarning = nil
            }
        } message: {
            if let earlyDoseWarning {
                Text("\(earlyDoseWarning.medicationName) e prevista alle \(earlyDoseWarning.scheduledTimeText): la stai segnando circa \(earlyDoseWarning.minutesEarly) minuti prima.")
            }
        }
    }

    private var allDoneCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            FCIconBubble(symbol: "checkmark.seal.fill", tint: FCTheme.green, softTint: FCTheme.greenSoft, size: 56)
            Text("Tutto sotto controllo")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.text)
            Text("Farmaci, appuntamenti e compiti di oggi sono a posto. I promemoria restano attivi come notifiche.")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(FCTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .fcCard()
    }

    private func medicationRow(_ medication: Medication) -> some View {
        HStack(spacing: 12) {
            FCIconBubble(symbol: "pills.fill", tint: FCTheme.coral, softTint: FCTheme.coralSoft, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(medication.name)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                Text("\(medication.dosage) · ore \(medication.timeText)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Button {
                if let warning = store.earlyDoseWarning(for: medication) {
                    earlyDoseWarning = warning
                } else {
                    store.setMedicationStatus(medicationID: medication.id, status: .taken)
                }
            } label: {
                Text("Segna presa")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(FCTheme.coral))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Segna \(medication.name) come presa")
        }
        .padding(13)
        .fcCard(radius: 18)
    }

    private func eventRow(_ event: CareEvent) -> some View {
        Button {
            selectedTab = .agenda
            dismiss()
        } label: {
            HStack(spacing: 12) {
                FCIconBubble(symbol: event.category.symbol, tint: FCTheme.blue, softTint: FCTheme.blueSoft, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(1)
                    Text("Ore \(event.timeText) · \(store.memberName(for: event.assignedTo))")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
            }
            .padding(13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fcCard(radius: 18)
    }

    private func taskRow(_ task: CareTask) -> some View {
        HStack(spacing: 12) {
            FCIconBubble(symbol: "checklist", tint: FCTheme.amber, softTint: FCTheme.amberSoft, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                Text("\(task.dueText) · \(store.memberName(for: task.assignedTo))")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                    store.markTaskDone(task)
                }
            } label: {
                Text("Completa")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(FCTheme.amber))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Completa \(task.title)")
        }
        .padding(13)
        .fcCard(radius: 18)
    }
}
