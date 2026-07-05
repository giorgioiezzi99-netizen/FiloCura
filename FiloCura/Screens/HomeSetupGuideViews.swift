import SwiftUI

// Guida iniziale della Home e starter sheet (profilo, farmaco, documento,
// membro). Estratto da DashboardView.

enum HomeSetupAction: String, Identifiable {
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

struct HomeSetupGuideItem: Identifiable {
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

struct HomeSetupGuideCard: View {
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

struct StarterProfileSheet: View {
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
                                StarterFieldTitle(isHousehold ? "Età opz." : "Età")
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
                            StarterFieldTitle("Città")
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
        city = store.person.city == "Città da completare" ? "" : store.person.city
        summary = store.person.summary
    }
}

struct StarterMedicationSheet: View {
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

struct StarterDocumentSheet: View {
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
                            TextField("Es. Carta identità", text: $name)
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

struct StarterMemberSheet: View {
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

struct StarterFieldTitle: View {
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

