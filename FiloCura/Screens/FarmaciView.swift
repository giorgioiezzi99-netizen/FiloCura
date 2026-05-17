import SwiftUI

struct FarmaciView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @State private var showOnlyToday = true
    @State private var showReminderSettings = false
    @State private var showAddMedication = false
    @State private var showTherapyList = false

    private var pendingCount: Int {
        store.medications.filter { $0.todayStatus == .pending }.count
    }

    private var takenCount: Int {
        store.medications.filter { $0.todayStatus == .taken }.count
    }

    var body: some View {
        FiloScreen(
            title: "Farmaci",
            subtitle: "Promemoria e terapia",
            trailing: AnyView(
                HStack(spacing: 10) {
                    HeaderIconButton(symbol: "bell.badge") { showReminderSettings = true }
                    HeaderIconButton(symbol: "plus") { showAddMedication = true }
                }
            )
        ) {
            MedicationOverviewHeader(
                pendingCount: pendingCount,
                takenCount: takenCount
            ) {
                showTherapyList = true
            }

            if store.medications.isEmpty {
                FirstUseTipCard(
                    title: "Aggiungi la prima terapia",
                    detail: "Imposta nome, dosaggio, frequenza e uno o piu orari. Poi Home mostrera cosa va preso oggi.",
                    symbol: "pills.fill",
                    tint: FCTheme.coral,
                    actionTitle: "Aggiungi farmaco",
                    action: {
                    showAddMedication = true
                    }
                )
            }

            SectionTitle(title: "Dosi di oggi")

            VStack(spacing: 14) {
                if displayedMedications.isEmpty {
                    EmptyMedicationList()
                } else {
                    ForEach(displayedMedications) { medication in
                        MedicationCard(medication: medication)
                    }
                }
            }

            SectionTitle(title: "Notifiche famiglia")
            NotificationMemberSettings()
        }
        .sheet(isPresented: $showReminderSettings) {
            MedicationReminderSheet(showOnlyToday: $showOnlyToday)
                .environmentObject(store)
        }
        .sheet(isPresented: $showAddMedication) {
            AddMedicationSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showTherapyList) {
            MedicationTherapyListSheet()
                .environmentObject(store)
        }
    }

    private var displayedMedications: [Medication] {
        showOnlyToday ? store.todayMedications : store.medications
    }
}

private struct MedicationOverviewHeader: View {
    let pendingCount: Int
    let takenCount: Int
    let openTherapyList: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: openTherapyList) {
                CompactMedicationMetric(
                    title: "Da prendere",
                    value: "\(pendingCount)",
                    symbol: "bell.badge.fill",
                    tint: FCTheme.amber
                )
            }
            .buttonStyle(.plain)

            CompactMedicationMetric(
                title: "Prese",
                value: "\(takenCount)",
                symbol: "checkmark.circle.fill",
                tint: FCTheme.green
            )
        }
    }
}

private struct CompactMedicationMetric: View {
    let title: String
    let value: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(Circle().fill(tint.opacity(0.14)))
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .fcCard(radius: 16)
    }
}

private struct EmptyMedicationList: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            FCIconBubble(symbol: "pills", tint: FCTheme.mutedText, softTint: FCTheme.surface, size: 48)
            Text("Nessuna dose per oggi")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.text)
            Text("Quando aggiungi una terapia, le dosi del giorno appariranno qui in ordine di orario.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(FCTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .fcCard(radius: 18)
    }
}

private struct MedicationTherapyListSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var editingMedication: Medication?

    private var medications: [Medication] {
        store.medications.sorted {
            if $0.todayStatus == $1.todayStatus {
                return $0.timeText < $1.timeText
            }
            return priority(for: $0.todayStatus) < priority(for: $1.todayStatus)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    ForEach(medications) { medication in
                        TherapySummaryRow(medication: medication) {
                            store.toggleMedication(medication)
                        } edit: {
                            editingMedication = medication
                        } delete: {
                            store.deleteMedication(medication)
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Terapie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .sheet(item: $editingMedication) { medication in
            EditMedicationSheet(medication: medication)
                .environmentObject(store)
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }

    private func priority(for status: MedicationDoseStatus) -> Int {
        switch status {
        case .pending: 0
        case .missed: 1
        case .taken: 2
        }
    }
}

private struct TherapySummaryRow: View {
    @EnvironmentObject private var store: FiloCuraStore
    let medication: Medication
    let toggle: () -> Void
    let edit: () -> Void
    let delete: () -> Void
    @State private var showDeleteConfirm = false

    private var tint: Color {
        switch medication.todayStatus {
        case .pending: FCTheme.amber
        case .taken: FCTheme.green
        case .missed: FCTheme.coral
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(medication.timeText)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.tealDark)
                    Text(medication.name)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                Text("\(medication.dosage) · \(medication.frequency)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text("Prescritta da \(medicationDoctor)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
            }
            .layoutPriority(1)

            VStack(alignment: .trailing, spacing: 8) {
                Button(action: toggle) {
                    StatusChip(title: medication.todayStatus.rawValue, tint: tint, symbol: medication.todayStatus == .taken ? "checkmark.circle" : nil)
                }
                .buttonStyle(.plain)

                Button("Modifica", action: edit)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.teal)

                Button("Elimina") {
                    showDeleteConfirm = true
                }
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(FCTheme.coral)
            }
        }
        .padding(14)
        .fcCard(radius: 16)
        .confirmationDialog("Eliminare \(medication.name)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina terapia", role: .destructive, action: delete)
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Questa dose verra rimossa dalla terapia.")
        }
    }

    private var medicationDoctor: String {
        store.doctorName(for: medication.prescribingDoctorID)
    }
}

private struct MedicationReminderSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @Binding var showOnlyToday: Bool
    @State private var urgentAlerts = true
    @State private var eveningSummary = true
    @State private var familyConfirmations = true

    private var pendingCount: Int {
        store.todayMedications.filter { $0.todayStatus == .pending || $0.todayStatus == .missed }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    MedicationNotificationHero(pendingCount: pendingCount)

                    MedicationFormSection(title: "Vista farmaci") {
                        ReminderToggleRow(
                            title: "Mostra solo oggi",
                            detail: "Lascia nella lista principale solo le dosi previste oggi",
                            symbol: "calendar.badge.clock",
                            isOn: $showOnlyToday
                        )
                    }

                    MedicationFormSection(title: "Promemoria farmaci") {
                        ReminderToggleRow(
                            title: "Avvisa prima della dose",
                            detail: "Promemoria discreto prima dell'orario",
                            symbol: "bell.badge",
                            isOn: $urgentAlerts
                        )

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        ReminderToggleRow(
                            title: "Riepilogo serale",
                            detail: "Un solo aggiornamento alla famiglia",
                            symbol: "moon.fill",
                            isOn: $eveningSummary
                        )

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        ReminderToggleRow(
                            title: "Conferma presa",
                            detail: "Anna, Luca e Marco vedono lo stato dose",
                            symbol: "checkmark.seal",
                            isOn: $familyConfirmations
                        )
                    }

                    MedicationFormSection(title: "Dosi di oggi") {
                        VStack(spacing: 0) {
                            ForEach(store.todayMedications) { medication in
                                MedicationReminderDoseRow(medication: medication)
                                if medication.id != store.todayMedications.last?.id {
                                    Divider().overlay(FCTheme.border.opacity(0.45))
                                }
                            }
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Notifiche farmaci")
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

private struct MedicationNotificationHero: View {
    let pendingCount: Int

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            FCIconBubble(
                symbol: pendingCount == 0 ? "checkmark.circle.fill" : "bell.badge.fill",
                tint: pendingCount == 0 ? FCTheme.green : FCTheme.coral,
                softTint: pendingCount == 0 ? FCTheme.greenSoft : FCTheme.coralSoft,
                size: 62
            )

            VStack(alignment: .leading, spacing: 5) {
                Text(pendingCount == 0 ? "Terapia in ordine" : "\(pendingCount) dose da seguire")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("Promemoria utili per la famiglia, senza trasformare ogni dose in un allarme.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .layoutPriority(1)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [FCTheme.coralSoft, FCTheme.surface], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(FCTheme.coral.opacity(0.16), lineWidth: 1))
    }
}

private struct ReminderToggleRow: View {
    let title: String
    let detail: String
    let symbol: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(FCTheme.teal)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(FCTheme.tealSoft))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(detail)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .lineLimit(2)
                }
            }
        }
        .tint(FCTheme.teal)
    }
}

private struct MedicationReminderDoseRow: View {
    let medication: Medication

    private var tint: Color {
        switch medication.todayStatus {
        case .pending: FCTheme.amber
        case .taken: FCTheme.green
        case .missed: FCTheme.coral
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(medication.timeText)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.tealDark)
                .frame(width: 48, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(medication.name)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Text(medication.dosage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
            }

            Spacer()

            StatusChip(title: medication.todayStatus.rawValue, tint: tint, symbol: nil)
        }
        .padding(.vertical, 10)
    }
}

private struct AddMedicationSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var dosage = ""
    @State private var frequencyOption: MedicationFrequencyOption = .everyDay
    @State private var customFrequency = ""
    @State private var doseTimes = ["08:00"]
    @State private var startDate = "Oggi"
    @State private var endDate = "Continuativa"
    @State private var notes = ""
    @State private var doctorID = FiloCuraSeed.ferriID

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !normalizedDoseTimes.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    MedicationFormSection(title: "Nuova terapia") {
                        MedicationTextField(title: "Farmaco", placeholder: "Es. Cardioaspirina", symbol: "pills", text: $name)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        MedicationTextField(title: "Dosaggio", placeholder: "Es. 1 compressa", symbol: "cross.case", text: $dosage)
                    }

                    MedicationFormSection(title: "Quando") {
                        HStack(alignment: .center, spacing: 12) {
                            Image(systemName: "repeat")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(FCTheme.teal)
                                .frame(width: 24, height: 24)
                            Picker("Frequenza", selection: $frequencyOption) {
                                ForEach(MedicationFrequencyOption.allCases) { option in
                                    Text(option.rawValue).tag(option)
                                }
                            }
                            .tint(FCTheme.teal)
                        }

                        if frequencyOption == .custom {
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            MedicationTextField(title: "Frequenza personalizzata", placeholder: "Es. Lunedi, mercoledi e venerdi", symbol: "text.badge.plus", text: $customFrequency)
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        VStack(spacing: 0) {
                            ForEach(doseTimes.indices, id: \.self) { index in
                                MedicationTimePickerRow(
                                    index: index,
                                    timeText: Binding(
                                        get: { doseTimes[index] },
                                        set: { doseTimes[index] = $0 }
                                    ),
                                    canDelete: doseTimes.count > 1
                                ) {
                                    doseTimes.remove(at: index)
                                }

                                if index < doseTimes.count - 1 {
                                    Divider().overlay(FCTheme.border.opacity(0.45))
                                }
                            }
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Button {
                            addDoseTime()
                        } label: {
                            Label("Aggiungi un altro orario", systemImage: "plus.circle.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(FCTheme.teal)
                        }
                        .buttonStyle(.plain)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        MedicationTextField(title: "Inizio", placeholder: "Oggi", symbol: "calendar.badge.plus", text: $startDate)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        MedicationTextField(title: "Fine", placeholder: "Continuativa", symbol: "calendar.badge.minus", text: $endDate)
                    }

                    MedicationFormSection(title: "Medico e note") {
                        Picker("Prescritta da", selection: $doctorID) {
                            ForEach(store.doctors) { doctor in
                                Text(doctor.name).tag(doctor.id)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        TextField("Note per la famiglia", text: $notes, axis: .vertical)
                            .font(.system(size: 16, weight: .medium))
                            .fcInputText()
                            .lineLimit(3...5)
                    }
                }
                .padding(20)
                .padding(.bottom, 28)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Aggiungi terapia")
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
                            frequency: resolvedFrequency,
                            timeTexts: normalizedDoseTimes,
                            startDate: startDate,
                            endDate: endDate,
                            prescribingDoctorID: doctorID,
                            notes: notes
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }

    private var resolvedFrequency: String {
        if frequencyOption == .custom {
            let trimmed = customFrequency.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? MedicationFrequencyOption.everyDay.rawValue : trimmed
        }
        return frequencyOption.rawValue
    }

    private var normalizedDoseTimes: [String] {
        doseTimes
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func addDoseTime() {
        let presets = ["13:00", "20:00", "22:00", "08:00"]
        doseTimes.append(presets.first { !doseTimes.contains($0) } ?? "20:00")
    }
}

private struct EditMedicationSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let medication: Medication
    @State private var showDeleteConfirm = false
    @State private var name: String
    @State private var dosage: String
    @State private var frequency: String
    @State private var timeText: String
    @State private var startDate: String
    @State private var endDate: String
    @State private var notes: String
    @State private var doctorID: UUID

    init(medication: Medication) {
        self.medication = medication
        _name = State(initialValue: medication.name)
        _dosage = State(initialValue: medication.dosage)
        _frequency = State(initialValue: medication.frequency)
        _timeText = State(initialValue: medication.timeText)
        _startDate = State(initialValue: medication.startDate)
        _endDate = State(initialValue: medication.endDate)
        _notes = State(initialValue: medication.notes)
        _doctorID = State(initialValue: medication.prescribingDoctorID)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    MedicationFormSection(title: "Terapia") {
                        MedicationTextField(title: "Farmaco", placeholder: "Nome", symbol: "pills", text: $name)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        MedicationTextField(title: "Dosaggio", placeholder: "Dosaggio", symbol: "cross.case", text: $dosage)
                    }

                    MedicationFormSection(title: "Quando") {
                        MedicationTextField(title: "Frequenza", placeholder: "Ogni giorno", symbol: "repeat", text: $frequency)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        MedicationTimePickerRow(index: 0, timeText: $timeText, canDelete: false) {}
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        MedicationTextField(title: "Inizio", placeholder: "Oggi", symbol: "calendar.badge.plus", text: $startDate)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        MedicationTextField(title: "Fine", placeholder: "Continuativa", symbol: "calendar.badge.minus", text: $endDate)
                    }

                    MedicationFormSection(title: "Medico e note") {
                        Picker("Prescritta da", selection: $doctorID) {
                            ForEach(store.doctors) { doctor in
                                Text(doctor.name).tag(doctor.id)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        TextField("Note", text: $notes, axis: .vertical)
                            .font(.system(size: 16, weight: .medium))
                            .fcInputText()
                            .lineLimit(3...5)
                    }

                    Button {
                        showDeleteConfirm = true
                    } label: {
                        Label("Elimina terapia", systemImage: "trash")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.coral)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                            .overlay(Capsule().stroke(FCTheme.coral.opacity(0.24), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Modifica terapia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.updateMedication(
                            medicationID: medication.id,
                            name: name,
                            dosage: dosage,
                            frequency: frequency,
                            timeText: timeText,
                            startDate: startDate,
                            endDate: endDate,
                            prescribingDoctorID: doctorID,
                            notes: notes
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .confirmationDialog("Eliminare \(medication.name)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina terapia", role: .destructive) {
                store.deleteMedication(medication)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Questa dose verra rimossa dalla terapia.")
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }
}

private enum MedicationFrequencyOption: String, CaseIterable, Identifiable {
    case everyDay = "Ogni giorno"
    case everyMorning = "Ogni mattina"
    case everyEvening = "Ogni sera"
    case weekdays = "Dal lunedi al venerdi"
    case twiceWeekly = "2 volte a settimana"
    case asNeeded = "Al bisogno"
    case custom = "Personalizzata"

    var id: String { rawValue }
}

private struct MedicationTimePickerRow: View {
    let index: Int
    @Binding var timeText: String
    let canDelete: Bool
    let delete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "clock")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .frame(width: 24, height: 24)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 6) {
                Text(index == 0 ? "Orario" : "Orario \(index + 1)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                DatePicker(
                    "",
                    selection: Binding(
                        get: { MedicationTimeCodec.date(from: timeText) },
                        set: { timeText = MedicationTimeCodec.text(from: $0) }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()
                .datePickerStyle(.compact)
                .environment(\.locale, Locale(identifier: "it_IT"))
                .tint(FCTheme.teal)
            }

            if canDelete {
                Button(action: delete) {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(FCTheme.coral)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Rimuovi orario")
            }
        }
        .padding(.vertical, 2)
    }
}

private enum MedicationTimeCodec {
    static func date(from text: String) -> Date {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        let hour = parts.indices.contains(0) ? parts[0] : 8
        let minute = parts.indices.contains(1) ? parts[1] : 0
        var components = DateComponents()
        components.year = 2026
        components.month = 5
        components.day = 14
        components.hour = min(max(hour, 0), 23)
        components.minute = min(max(minute, 0), 59)
        return Calendar(identifier: .gregorian).date(from: components) ?? Date()
    }

    static func text(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

private struct MedicationFormSection<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.mutedText)
            content
                .font(.system(size: 16, weight: .medium))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.035), radius: 12, x: 0, y: 6)
    }
}

private struct MedicationTextField: View {
    let title: String
    let placeholder: String
    let symbol: String
    @Binding var text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .frame(width: 24, height: 24)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                TextField(placeholder, text: $text)
                    .font(.system(size: 17, weight: .semibold))
                    .fcInputText()
                    .lineLimit(1)
            }
        }
    }
}

private struct MedicationCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let medication: Medication

    private var tint: Color {
        switch medication.todayStatus {
        case .pending: FCTheme.amber
        case .taken: FCTheme.green
        case .missed: FCTheme.coral
        }
    }

    private var soft: Color {
        switch medication.todayStatus {
        case .pending: FCTheme.amberSoft
        case .taken: FCTheme.greenSoft
        case .missed: FCTheme.coralSoft
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                FCIconBubble(symbol: "pills.fill", tint: tint, softTint: soft, size: 58)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top, spacing: 10) {
                        Text(medication.name)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                            .lineLimit(2)
                            .minimumScaleFactor(0.86)
                            .layoutPriority(1)
                        Spacer(minLength: 0)
                        medicationStatusButton
                    }
                    Text("\(medication.dosage) · ore \(medication.timeText)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(FCTheme.tealDark)
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                    DetailLine(symbol: "repeat", text: medication.frequency)
                    DetailLine(symbol: "person.text.rectangle", text: "Prescritta da \(store.doctorName(for: medication.prescribingDoctorID))")
                    DetailLine(symbol: "calendar", text: "\(medication.startDate) - \(medication.endDate)")
                    Text(medication.notes)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    MemberStack(members: store.members.filter { medication.notifyMembers.contains($0.id) }, maxVisible: 3)
                    Text("Ricevono promemoria")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .lineLimit(1)
                    Spacer()
                }
            }
        }
        .padding(16)
        .fcCard()
    }

    private var medicationStatusButton: some View {
        let isTaken = medication.todayStatus == .taken

        return Button {
            store.toggleMedication(medication)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isTaken ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14, weight: .bold))
                Text(medication.todayStatus.rawValue)
                    .font(.system(size: 13, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Capsule().fill(soft))
            .overlay(Capsule().stroke(tint.opacity(0.26), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isTaken ? "Dose data a Maria, tocca per annullare" : "Segna dose presa")
    }
}

private struct NotificationMemberSettings: View {
    @EnvironmentObject private var store: FiloCuraStore

    var body: some View {
        VStack(spacing: 0) {
            ForEach($store.members) { $member in
                Toggle(isOn: $member.notificationsEnabled) {
                    HStack(spacing: 12) {
                        AvatarView(name: member.name, seed: member.avatarSeed, size: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(member.name)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            Text("\(member.relation) · \(member.role.rawValue)")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(FCTheme.mutedText)
                        }
                    }
                }
                .tint(FCTheme.teal)
                .padding(.vertical, 12)
                if member.id != store.members.last?.id {
                    Divider().overlay(FCTheme.border.opacity(0.5))
                }
            }
        }
        .padding(.horizontal, 16)
        .fcCard()
    }
}
