import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif
#if canImport(VisionKit)
import VisionKit
#endif

struct FascicoloView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @State private var mode: FolderMode = .doctors
    @State private var searchText = ""
    @State private var activeAddSheet: FolderAddSheet?

    var body: some View {
        FiloScreen(
            title: "Fascicolo",
            subtitle: "Documenti, medici e visite",
            trailing: AnyView(HeaderIconButton(symbol: "plus") {
                activeAddSheet = FolderAddSheet(mode: mode)
            })
        ) {
            FolderModePicker(selection: $mode)

            if isFascicoloEmpty {
                FirstUseTipCard(
                    title: "Costruisci il fascicolo",
                    detail: "Inizia da un medico, una visita o un documento. Tutto resta cercabile e ordinato per la famiglia.",
                    symbol: "folder.badge.plus",
                    tint: FCTheme.blue,
                    actionTitle: "Aggiungi ora",
                    action: {
                    activeAddSheet = FolderAddSheet(mode: mode)
                    }
                )
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(FCTheme.mutedText)
                TextField("Cerca nome, tipo, data, note", text: $searchText)
                    .font(.system(size: 17, weight: .medium))
                    .fcInputText()

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(FCTheme.mutedText.opacity(0.78))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cancella ricerca")
                }
            }
            .padding(15)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.7), lineWidth: 1))

            switch mode {
            case .doctors:
                DoctorsList(searchText: searchText)
            case .visits:
                VisitsList(searchText: searchText)
            case .documents:
                DocumentsList(searchText: searchText)
            case .places:
                PlacesList(searchText: searchText)
            case .favorites:
                FavoritesList(searchText: searchText)
            }

            PrivacyDisclaimer()
        }
        .sheet(item: $activeAddSheet) { sheet in
            addSheet(for: sheet.mode)
        }
    }

    private var isFascicoloEmpty: Bool {
        store.doctors.isEmpty &&
        store.visits.isEmpty &&
        store.doctorDocuments.isEmpty &&
        store.personDocuments.isEmpty &&
        store.places.isEmpty
    }

    @ViewBuilder
    private func addSheet(for mode: FolderMode) -> some View {
        switch mode {
        case .doctors:
            DoctorEditorSheet(doctor: nil)
                .environmentObject(store)
        case .visits:
            AddVisitSheet()
                .environmentObject(store)
        case .documents:
            AddFolderDocumentSheet()
                .environmentObject(store)
        case .places:
            AddPlaceSheet()
                .environmentObject(store)
        case .favorites:
            AddPlaceSheet(defaultFavorite: true)
                .environmentObject(store)
        }
    }
}

private enum FolderMode: String, CaseIterable, Identifiable {
    case doctors = "Medici"
    case visits = "Visite"
    case documents = "Documenti"
    case places = "Posti"
    case favorites = "Preferiti"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .doctors: "person.text.rectangle"
        case .visits: "calendar"
        case .documents: "folder"
        case .places: "mappin.and.ellipse"
        case .favorites: "star.fill"
        }
    }
}

private struct FolderAddSheet: Identifiable {
    let mode: FolderMode
    var id: String { mode.id }
}

private struct FascicoloSearch {
    let rawValue: String

    var tokens: [String] {
        Self.normalize(rawValue)
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { token in
                token.count > 1 && !Self.stopWords.contains(token)
            }
    }

    var isEmpty: Bool {
        tokens.isEmpty
    }

    func matches(_ fields: [String]) -> Bool {
        score(fields) > 0
    }

    func score(_ fields: [String]) -> Int {
        guard !isEmpty else { return 1 }

        let index = Self.normalize(fields.joined(separator: " "))
        guard !index.isEmpty else { return 0 }

        var total = 0
        for token in tokens {
            let candidates = Self.aliases(for: token)
            guard candidates.contains(where: { index.contains($0) }) else {
                return 0
            }

            if index.contains(token) {
                total += 4
            } else {
                total += 2
            }
        }

        let phrase = Self.normalize(rawValue)
        if phrase.count > 2 && index.contains(phrase) {
            total += 8
        }

        return total
    }

    static func normalize(_ value: String) -> String {
        value
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
    }

    private static let stopWords: Set<String> = [
        "di", "da", "del", "della", "delle", "dei", "il", "la", "lo", "le", "gli", "un", "una",
        "per", "con", "nel", "nella", "al", "alla", "e", "o", "a"
    ]

    private static func aliases(for token: String) -> [String] {
        let map: [String: [String]] = [
            "documento": ["documento", "doc", "file", "pdf", "scan", "scansione", "foto", "immagine", "allegato"],
            "documenti": ["documento", "doc", "file", "pdf", "scan", "scansione", "foto", "immagine", "allegato"],
            "foto": ["foto", "photo", "immagine", "image", "jpg", "jpeg", "png"],
            "immagine": ["foto", "photo", "immagine", "image", "jpg", "jpeg", "png"],
            "scan": ["scan", "scansione", "scanner", "documento"],
            "scansione": ["scan", "scansione", "scanner", "documento"],
            "referto": ["referto", "esame", "esami", "analisi", "laboratorio"],
            "referti": ["referto", "esame", "esami", "analisi", "laboratorio"],
            "esame": ["esame", "esami", "analisi", "referto", "laboratorio"],
            "esami": ["esame", "esami", "analisi", "referto", "laboratorio"],
            "analisi": ["analisi", "esame", "esami", "referto", "sangue", "laboratorio"],
            "ricetta": ["ricetta", "prescrizione", "farmaco", "farmaci", "medicina", "medicine"],
            "ricette": ["ricetta", "prescrizione", "farmaco", "farmaci", "medicina", "medicine"],
            "farmaco": ["farmaco", "farmaci", "medicina", "medicine", "terapia", "ricetta"],
            "farmaci": ["farmaco", "farmaci", "medicina", "medicine", "terapia", "ricetta"],
            "dottore": ["dottore", "dottoressa", "dott", "dr", "medico"],
            "dottoressa": ["dottore", "dottoressa", "dott", "dr", "medico"],
            "medico": ["medico", "dottore", "dottoressa", "dott", "dr", "specialista"],
            "ospedale": ["ospedale", "clinica", "cup", "ambulatorio"],
            "carta": ["carta", "documento", "identita", "tessera"],
            "identita": ["identita", "carta", "documento", "id"],
            "tessera": ["tessera", "codice", "fiscale", "sanitaria"],
            "codice": ["codice", "fiscale", "tessera"],
            "fiscale": ["codice", "fiscale", "tessera"]
        ]

        return [token] + (map[token] ?? [])
    }
}

private struct FolderModePicker: View {
    @Binding var selection: FolderMode

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(FolderMode.allCases) { mode in
                    let selected = selection == mode
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                            selection = mode
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: mode.symbol)
                                .font(.system(size: 14, weight: .bold))
                            Text(mode.rawValue)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(selected ? mode.tint : FCTheme.mutedText)
                        .padding(.horizontal, 13)
                        .frame(height: 38)
                        .background(
                            Capsule()
                                .fill(selected ? mode.tint.opacity(0.12) : FCTheme.surface)
                        )
                        .overlay(
                            Capsule()
                                .stroke(selected ? mode.tint.opacity(0.65) : FCTheme.border.opacity(0.55), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 1)
            .padding(.vertical, 2)
        }
    }
}

private extension FolderMode {
    var tint: Color {
        switch self {
        case .doctors: FCTheme.teal
        case .visits: FCTheme.amber
        case .documents: FCTheme.coral
        case .places: FCTheme.green
        case .favorites: FCTheme.amber
        }
    }
}

private struct DoctorsList: View {
    @EnvironmentObject private var store: FiloCuraStore
    let searchText: String

    var filtered: [DoctorContact] {
        let query = FascicoloSearch(rawValue: searchText)
        guard !query.isEmpty else { return store.doctors }

        var ranked: [(doctor: DoctorContact, score: Int)] = []
        for doctor in store.doctors {
            let fields = [
                doctor.name,
                doctor.specialty,
                doctor.location,
                doctor.phone,
                doctor.email,
                doctor.lastNotes,
                doctor.isFavorite ? "preferito star" : "",
                "medico dottore dottoressa specialista contatto"
            ]
            let score = query.score(fields)
            if score > 0 {
                ranked.append((doctor, score))
            }
        }

        ranked.sort { lhs, rhs in
            lhs.score == rhs.score ? lhs.doctor.name < rhs.doctor.name : lhs.score > rhs.score
        }
        return ranked.map { $0.doctor }
    }

    var body: some View {
        VStack(spacing: 14) {
            if filtered.isEmpty {
                EmptyFolderState(symbol: "person.text.rectangle", title: "Nessun medico", detail: "Prova con un altro nome, specialita o posto.")
            } else {
                ForEach(filtered) { doctor in
                    DoctorCard(doctor: doctor)
                }
            }

            SectionTitle(title: "Ultima visita")
            if let visit = store.visits.first {
                VisitSummaryCard(visit: visit, highlighted: true)
            }
        }
    }
}

private struct DoctorCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let doctor: DoctorContact
    @State private var selectedAction: DoctorAction?

    var body: some View {
        VStack(spacing: 0) {
            Button {
                selectedAction = .profile
            } label: {
                HStack(spacing: 15) {
                    FCIconBubble(symbol: doctor.symbol, tint: doctor.specialty == "Cardiologa" ? FCTheme.amber : FCTheme.teal, softTint: doctor.specialty == "Cardiologa" ? FCTheme.amberSoft : FCTheme.tealSoft, size: 64)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(doctor.name)
                            .font(.system(size: 21, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                        Text(doctor.specialty)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(doctor.specialty == "Cardiologa" ? FCTheme.amber : FCTheme.teal)
                        DetailLine(symbol: "mappin.and.ellipse", text: doctor.location)
                    }
                    .layoutPriority(1)
                    Spacer()
                    if doctor.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(FCTheme.amber)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(FCTheme.text)
                }
                .padding(16)
            }
            .buttonStyle(.plain)

            Divider().overlay(FCTheme.border.opacity(0.5))

            HStack(spacing: 0) {
                ContactAction(symbol: "phone.fill", title: "Chiama") {
                    selectedAction = .call
                }
                ContactAction(symbol: "location.fill", title: "Indicazioni") {
                    selectedAction = .directions
                }
                ContactAction(symbol: "note.text", title: "Note") {
                    selectedAction = .notes
                }
                ContactAction(symbol: "doc.text", title: "Documenti") {
                    selectedAction = .documents
                }
            }
        }
        .fcCard()
        .sheet(item: $selectedAction) { action in
            DoctorActionSheet(doctor: doctor, action: action)
        }
    }
}

private struct ContactAction: View {
    let symbol: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .minimumScaleFactor(0.82)
            }
            .foregroundStyle(FCTheme.tealDark)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(FCTheme.border.opacity(0.55))
                .frame(width: 1)
        }
    }
}

private enum DoctorAction: String, Identifiable {
    case profile
    case call
    case directions
    case notes
    case documents

    var id: String { rawValue }
}

private struct DoctorActionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let doctor: DoctorContact
    let action: DoctorAction

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    switch action {
                    case .profile:
                        DoctorProfileDestination(doctor: doctor)
                    case .call:
                        DoctorInfoDestination(
                            symbol: "phone.fill",
                            title: "Chiama \(doctor.name)",
                            detail: doctor.phone,
                            primaryAction: "Avvia chiamata"
                        )
                    case .directions:
                        DoctorDirectionsDestination(doctor: doctor)
                    case .notes:
                        DoctorNotesDestination(doctor: doctor)
                    case .documents:
                        DoctorDocumentsDestination(doctor: doctor)
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle(actionTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var actionTitle: String {
        switch action {
        case .profile: "Medico"
        case .call: "Contatto"
        case .directions: "Indicazioni"
        case .notes: "Note medico"
        case .documents: "Documenti"
        }
    }
}

private struct DoctorProfileDestination: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: FiloCuraStore
    let doctor: DoctorContact
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var currentDoctor: DoctorContact {
        store.doctors.first { $0.id == doctor.id } ?? doctor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                FCIconBubble(symbol: currentDoctor.symbol, tint: currentDoctor.specialty == "Cardiologa" ? FCTheme.amber : FCTheme.teal, softTint: currentDoctor.specialty == "Cardiologa" ? FCTheme.amberSoft : FCTheme.tealSoft, size: 62)
                VStack(alignment: .leading, spacing: 5) {
                    Text(currentDoctor.name)
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(currentDoctor.specialty)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(currentDoctor.specialty == "Cardiologa" ? FCTheme.amber : FCTheme.teal)
                }
            }

            VStack(alignment: .leading, spacing: 9) {
                DetailLine(symbol: "mappin.and.ellipse", text: currentDoctor.location)
                DetailLine(symbol: "phone.fill", text: currentDoctor.phone)
                DetailLine(symbol: "envelope.fill", text: currentDoctor.email)
            }

            Text(currentDoctor.lastNotes)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(FCTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                store.toggleDoctorFavorite(currentDoctor)
            } label: {
                Label(currentDoctor.isFavorite ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti", systemImage: currentDoctor.isFavorite ? "star.slash" : "star")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(FCTheme.surface))
                    .overlay(Capsule().stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                showEdit = true
            } label: {
                Label("Modifica scheda medico", systemImage: "pencil")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(FCTheme.teal))
            }
            .buttonStyle(.plain)

            Button {
                showDeleteConfirm = true
            } label: {
                Label("Elimina scheda", systemImage: "trash")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                    .overlay(Capsule().stroke(FCTheme.coral.opacity(0.24), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .fcCard()
        .sheet(isPresented: $showEdit) {
            DoctorEditorSheet(doctor: currentDoctor)
                .environmentObject(store)
        }
        .confirmationDialog("Eliminare \(currentDoctor.name)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina scheda", role: .destructive) {
                store.deleteDoctor(currentDoctor)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Verranno rimossi anche visite e documenti collegati a questa scheda.")
        }
    }
}

private struct DoctorEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: FiloCuraStore
    let doctor: DoctorContact?
    @State private var name: String
    @State private var specialty: String
    @State private var location: String
    @State private var phone: String
    @State private var email: String
    @State private var notes: String
    @State private var symbol: String

    init(doctor: DoctorContact?) {
        self.doctor = doctor
        _name = State(initialValue: doctor?.name ?? "")
        _specialty = State(initialValue: doctor?.specialty ?? "")
        _location = State(initialValue: doctor?.location ?? "")
        _phone = State(initialValue: doctor?.phone ?? "")
        _email = State(initialValue: doctor?.email ?? "")
        _notes = State(initialValue: doctor?.lastNotes ?? "")
        _symbol = State(initialValue: doctor?.symbol ?? "stethoscope")
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(doctor == nil ? "Nuovo medico" : "Modifica medico")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text("Aggiorna contatti, indirizzo e note del medico.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }

                    PlaceTextField(title: "Nome", placeholder: "Es. Dott.ssa Maria Verdi", symbol: "person.text.rectangle", text: $name)
                    PlaceTextField(title: "Specialita", placeholder: "Cardiologa, Ortopedico...", symbol: "stethoscope", text: $specialty)
                    PlaceTextField(title: "Indirizzo", placeholder: "Studio, ospedale o link Maps", symbol: "mappin.and.ellipse", text: $location)
                    PlaceTextField(title: "Telefono", placeholder: "+39 ...", symbol: "phone.fill", text: $phone)
                    PlaceTextField(title: "Email", placeholder: "studio@example.it", symbol: "envelope.fill", text: $email)
                    PlaceTextField(title: "Note", placeholder: "Preferenze, orari, promemoria", symbol: "note.text", text: $notes, lineLimit: 3...6)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Icona")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Self.symbolOptions, id: \.self) { option in
                                    CategoryChip(
                                        title: symbolTitle(option),
                                        symbol: option,
                                        isSelected: symbol == option,
                                        tint: FCTheme.teal
                                    ) {
                                        symbol = option
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle(doctor == nil ? "Aggiungi medico" : "Modifica medico")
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
                }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        if let doctor {
            store.updateDoctor(
                doctorID: doctor.id,
                name: name,
                specialty: specialty,
                location: location,
                phone: phone,
                email: email,
                notes: notes,
                symbol: symbol
            )
        } else {
            store.addDoctor(
                name: name,
                specialty: specialty,
                location: location,
                phone: phone,
                email: email,
                notes: notes,
                symbol: symbol
            )
        }
    }

    private func symbolTitle(_ symbol: String) -> String {
        switch symbol {
        case "heart.text.square": "Cuore"
        case "cross.case": "Farmacia"
        case "person.text.rectangle": "Studio"
        default: "Medico"
        }
    }

    private static let symbolOptions = ["stethoscope", "heart.text.square", "cross.case", "person.text.rectangle"]
}

private struct AddVisitSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: FiloCuraStore
    let visit: ClinicalVisit?
    @State private var doctorID: UUID?
    @State private var visitDate: Date
    @State private var reason = ""
    @State private var notes = ""
    @State private var diagnosis = ""
    @State private var nextSteps = ""
    @State private var medicines = ""
    @State private var attachmentName = ""

    init(visit: ClinicalVisit? = nil) {
        self.visit = visit
        _doctorID = State(initialValue: visit?.doctorID)
        _visitDate = State(initialValue: FiloDateText.date(from: visit?.dateText ?? "Oggi", defaultHour: 10, defaultMinute: 0))
        _reason = State(initialValue: visit?.reason ?? "")
        _notes = State(initialValue: visit?.notes ?? "")
        _diagnosis = State(initialValue: visit?.diagnosis ?? "")
        _nextSteps = State(initialValue: visit?.nextSteps ?? "")
        _medicines = State(initialValue: visit?.prescribedMedicines.joined(separator: ", ") ?? "")
        _attachmentName = State(initialValue: visit?.attachments.joined(separator: ", ") ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(visit == nil ? "Nuova visita" : "Modifica visita")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text(visit == nil ? "Salva una visita o un controllo nel fascicolo." : "Aggiorna medico, diagnosi, farmaci e allegati.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }

                    if !store.doctors.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Medico", systemImage: "stethoscope")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                            Picker("Medico", selection: selectedDoctorID) {
                                ForEach(store.doctors) { doctor in
                                    Text(doctor.name).tag(doctor.id)
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.6), lineWidth: 1))
                        }
                    } else {
                        EmptyFolderState(symbol: "person.text.rectangle", title: "Prima aggiungi un medico", detail: "Serve almeno un medico per collegare la visita.")
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        FiloCalendarPicker(
                            title: "Data visita",
                            selection: $visitDate,
                            displayedComponents: [.date, .hourAndMinute],
                            summary: FiloDateText.dateTimeString(from: visitDate)
                        )
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))

                    PlaceTextField(title: "Motivo", placeholder: "Controllo, visita, esame...", symbol: "list.bullet.clipboard", text: $reason)
                    PlaceTextField(title: "Diagnosi", placeholder: "Risultato della visita", symbol: "stethoscope", text: $diagnosis, lineLimit: 2...5)
                    PlaceTextField(title: "Prossimi passi", placeholder: "Cosa fare dopo", symbol: "arrow.triangle.2.circlepath", text: $nextSteps, lineLimit: 2...5)
                    PlaceTextField(title: "Note", placeholder: "Dettagli utili per la famiglia", symbol: "note.text", text: $notes, lineLimit: 3...6)
                    PlaceTextField(title: "Farmaci", placeholder: "Separati da virgola", symbol: "pills", text: $medicines)
                    PlaceTextField(title: "Allegati", placeholder: "Es. Referto.pdf, Ricetta.jpg", symbol: "paperclip", text: $attachmentName)
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle(visit == nil ? "Aggiungi visita" : "Modifica visita")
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
                    .disabled(store.doctors.isEmpty)
                }
            }
        }
        .presentationDetents([.large])
    }

    private var selectedDoctorID: Binding<UUID> {
        Binding(
            get: { doctorID ?? store.doctors.first?.id ?? FiloCuraSeed.bianchiID },
            set: { doctorID = $0 }
        )
    }

    private func save() {
        guard let selected = doctorID ?? store.doctors.first?.id else { return }
        if let visit {
            store.updateClinicalVisit(
                visitID: visit.id,
                doctorID: selected,
                dateText: FiloDateText.dateTimeString(from: visitDate),
                reason: reason,
                notes: notes,
                diagnosis: diagnosis,
                nextSteps: nextSteps,
                prescribedMedicines: medicines,
                attachmentsText: attachmentName
            )
        } else {
            store.addClinicalVisit(
                doctorID: selected,
                dateText: FiloDateText.dateTimeString(from: visitDate),
                reason: reason,
                notes: notes,
                diagnosis: diagnosis,
                nextSteps: nextSteps,
                prescribedMedicines: medicines,
                attachmentName: attachmentName
            )
        }
    }
}

private struct AddFolderDocumentSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: FiloCuraStore
    @State private var doctorID: UUID?
    @State private var name = ""
    @State private var detail = ""
    @State private var kind: DoctorDocumentKind = .pdf
    @State private var selectedTags: Set<DocumentTag> = []
    @State private var showScanner = false
    @State private var showPhotoSource = false
    @State private var showCamera = false
    @State private var showPDFImporter = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var draftAttachmentKind: DoctorDocumentKind?
    @State private var draftFileURL: URL?
    @State private var draftImageData: Data?
    @State private var showAdvancedOptions = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Nuovo documento")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text("Carica un referto, una ricetta o una foto nel fascicolo.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }

                    if !store.doctors.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Collega a", systemImage: "person.text.rectangle")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                            Picker("Medico", selection: selectedDoctorID) {
                                ForEach(store.doctors) { doctor in
                                    Text(doctor.name).tag(doctor.id)
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.6), lineWidth: 1))
                        }
                    } else {
                        EmptyFolderState(symbol: "person.text.rectangle", title: "Prima aggiungi un medico", detail: "Serve almeno un medico per collegare il documento.")
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Allega file")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        ForEach(UploadOption.allCases) { option in
                            Button {
                                start(option)
                            } label: {
                                UploadOptionRow(option: option, isActive: false)
                            }
                            .buttonStyle(.plain)
                            .disabled(store.doctors.isEmpty)
                        }
                    }

                    if hasDraftAttachment {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                StatusChip(title: "Pronto da salvare", tint: FCTheme.green, symbol: "checkmark.circle")
                                Spacer()
                                Button {
                                    removeDraftAttachment()
                                } label: {
                                    Label("Rimuovi", systemImage: "xmark")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(FCTheme.coral)
                            }

                            FiloDocumentPreviewCard(
                                name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Documento" : name,
                                detail: detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Nome, tipo e tag sono compilati automaticamente." : detail,
                                fileURL: draftFileURL,
                                imageData: draftImageData,
                                tint: kind.tint
                            )

                            PlaceTextField(title: "Nome", placeholder: "Es. Referto sangue.pdf", symbol: "doc.text", text: $name)
                            PlaceTextField(title: "Nota opzionale", placeholder: "Aggiungi solo se serve", symbol: "note.text", text: $detail, lineLimit: 2...4)

                            DocumentAdvancedOptions(
                                kind: $kind,
                                selectedTags: $selectedTags,
                                isExpanded: $showAdvancedOptions
                            )
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Aggiungi documento")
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
                    .disabled(store.doctors.isEmpty || !hasDraftAttachment)
                }
            }
        }
        .presentationDetents([.large])
        .sheet(isPresented: $showScanner) {
            scannerSheet
        }
        .sheet(isPresented: $showPhotoSource) {
            PhotoSourceSheet(
                selectedPhotoItem: $selectedPhotoItem,
                openCamera: {
                    showPhotoSource = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        showCamera = true
                    }
                }
            )
        }
        .fullScreenCover(isPresented: $showCamera) {
            FiloCameraCaptureView { image in
                let fallbackName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Foto fascicolo.jpg" : name
                let fallbackDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "\(Int(image.size.width)) x \(Int(image.size.height)) px" : detail
                let saved = FiloDocumentStorage.saveImage(image, preferredName: fallbackName)
                prepareDraftAttachment(name: fallbackName, detail: fallbackDetail, kind: .photo, fileURL: saved.fileURL, imageData: saved.imageData)
                showCamera = false
            } onCancel: {
                showCamera = false
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showPDFImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            handlePDFImport(result)
        }
        .onChange(of: selectedPhotoItem) { _, newValue in
            guard let newValue else { return }
            Task {
                await importPhoto(newValue)
            }
        }
    }

    private var selectedDoctorID: Binding<UUID> {
        Binding(
            get: { doctorID ?? store.doctors.first?.id ?? FiloCuraSeed.bianchiID },
            set: { doctorID = $0 }
        )
    }

    private var hasDraftAttachment: Bool {
        draftAttachmentKind != nil || draftFileURL != nil || draftImageData != nil
    }

    private func save() {
        guard let selected = doctorID ?? store.doctors.first?.id else { return }
        store.addDoctorDocument(doctorID: selected, name: name, detail: detail, kind: kind, fileURL: draftFileURL, imageData: draftImageData, tags: resolvedTags(name: name, detail: detail, kind: kind))
    }

    @ViewBuilder
    private var scannerSheet: some View {
        #if canImport(VisionKit)
        if FiloCameraTools.isDocumentScannerAvailable {
            FiloDocumentScannerView { scan in
                let fileName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Scansione fascicolo.pdf" : name
                let fileDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? (scan.pageCount == 1 ? "1 pagina scansionata" : "\(scan.pageCount) pagine scansionate") : detail
                prepareDraftAttachment(name: fileName, detail: fileDetail, kind: .scan, fileURL: scan.fileURL)
                showScanner = false
            } onCancel: {
                showScanner = false
            }
            .ignoresSafeArea()
        } else {
            FiloScannerUnavailableSheet {
                let fileName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Scansione demo fascicolo.pdf" : name
                prepareDraftAttachment(name: fileName, detail: "Scanner non disponibile nel simulatore", kind: .scan)
                showScanner = false
            } onCancel: {
                showScanner = false
            }
        }
        #else
        FiloScannerUnavailableSheet {
            let fileName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Scansione demo fascicolo.pdf" : name
            prepareDraftAttachment(name: fileName, detail: "Scanner non disponibile", kind: .scan)
            showScanner = false
        } onCancel: {
            showScanner = false
        }
        #endif
    }

    private func start(_ option: UploadOption) {
        switch option {
        case .scan:
            showScanner = true
        case .photo:
            showPhotoSource = true
        case .pdf:
            showPDFImporter = true
        }
    }

    @MainActor
    private func importPhoto(_ item: PhotosPickerItem) async {
        let data = try? await item.loadTransferable(type: Data.self)
        let fallbackName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Foto fascicolo.jpg" : name
        let fallbackDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? (data.map { ByteCountFormatter.string(fromByteCount: Int64($0.count), countStyle: .file) } ?? "Immagine selezionata") : detail
        let fileURL = data.flatMap { FiloDocumentStorage.saveImageData($0, preferredName: fallbackName) }
        prepareDraftAttachment(name: fallbackName, detail: fallbackDetail, kind: .photo, fileURL: fileURL, imageData: data)
        selectedPhotoItem = nil
        showPhotoSource = false
    }

    private func handlePDFImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        let fallbackDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "PDF importato da File" : detail
        let fileName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? url.lastPathComponent : name
        let fileURL = FiloDocumentStorage.copyImportedFile(url, preferredName: fileName)
        prepareDraftAttachment(name: fileName, detail: fallbackDetail, kind: .pdf, fileURL: fileURL)
    }

    private func prepareDraftAttachment(name: String, detail: String, kind: DoctorDocumentKind, fileURL: URL? = nil, imageData: Data? = nil) {
        if self.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.name = name
        }
        if self.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.detail = detail
        }
        self.kind = kind
        draftAttachmentKind = kind
        draftFileURL = fileURL
        draftImageData = imageData
        showAdvancedOptions = false
    }

    private func removeDraftAttachment() {
        name = ""
        detail = ""
        kind = .pdf
        selectedTags = []
        draftAttachmentKind = nil
        draftFileURL = nil
        draftImageData = nil
        showAdvancedOptions = false
    }

    private func resolvedTags(name: String, detail: String, kind: DoctorDocumentKind) -> [DocumentTag] {
        if selectedTags.isEmpty {
            return DocumentTag.suggested(for: "\(name) \(detail)", kind: kind)
        }
        return DocumentTag.ordered(from: selectedTags)
    }
}

private struct DoctorDirectionsDestination: View {
    @Environment(\.openURL) private var openURL
    let doctor: DoctorContact
    @State private var destinationText: String
    @State private var mapPreference: MapOpenPreference = .apple
    @State private var didOpen = false

    init(doctor: DoctorContact) {
        self.doctor = doctor
        _destinationText = State(initialValue: doctor.location)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                FCIconBubble(symbol: "location.fill", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 58)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Indicazioni")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(doctor.name)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Indirizzo o link")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(FCTheme.mutedText)
                    Spacer()
                    pasteButton
                }

                TextField("Incolla link Google Maps o scrivi la via esatta", text: $destinationText, axis: .vertical)
                    .font(.system(size: 16, weight: .medium))
                    .fcInputText()
                    .lineLimit(2...5)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.6), lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Apri con")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                HStack(spacing: 8) {
                    ForEach(MapOpenPreference.allCases) { preference in
                        CategoryChip(
                            title: preference.rawValue,
                            symbol: preference.symbol,
                            isSelected: mapPreference == preference,
                            tint: FCTheme.teal
                        ) {
                            mapPreference = preference
                        }
                    }
                }
            }

            StatusChip(title: recognizedText, tint: FCTheme.green, symbol: "checkmark.circle")

            Button {
                openDirections()
            } label: {
                Label("Apri indicazioni", systemImage: "arrow.up.right")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Capsule().fill(FCTheme.teal))
            }
            .buttonStyle(.plain)

            if didOpen {
                Text("FiloCura usa il link incollato quando presente. Se scrivi un indirizzo, apre la mappa scelta con la ricerca gia pronta.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .fcCard()
    }

    @ViewBuilder
    private var pasteButton: some View {
        #if canImport(UIKit)
        Button {
            if let text = UIPasteboard.general.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                destinationText = text
            }
        } label: {
            Label("Incolla", systemImage: "doc.on.clipboard")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(FCTheme.teal)
        }
        .buttonStyle(.plain)
        #endif
    }

    private var recognizedText: String {
        if let url = normalizedURL(from: destinationText), isMapURL(url) {
            return "Link mappa riconosciuto"
        }
        return "Indirizzo riconosciuto"
    }

    private func openDirections() {
        let trimmed = destinationText.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = trimmed.isEmpty ? doctor.location : trimmed

        switch mapPreference {
        case .apple:
            if let url = normalizedURL(from: query), isAppleMapURL(url) {
                openURL(url)
                didOpen = true
                return
            }
            if let url = appleMapsURL(for: query) {
                openURL(url)
            }
        case .google:
            if let url = normalizedURL(from: query), isGoogleMapURL(url) {
                openURL(url)
                didOpen = true
                return
            }
            if let appURL = googleMapsAppURL(for: query) {
                openURL(appURL) { accepted in
                    if !accepted, let webURL = googleMapsWebURL(for: query) {
                        openURL(webURL)
                    }
                }
            } else if let webURL = googleMapsWebURL(for: query) {
                openURL(webURL)
            }
        }

        didOpen = true
    }

    private func normalizedURL(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let url = URL(string: trimmed), url.scheme != nil {
            return url
        }

        let lowered = trimmed.lowercased()
        if lowered.hasPrefix("www.") ||
            lowered.hasPrefix("maps.") ||
            lowered.contains("google.com/maps") ||
            lowered.contains("maps.google.") ||
            lowered.contains("maps.app.goo.gl") ||
            lowered.contains("goo.gl/maps") {
            return URL(string: "https://\(trimmed)")
        }

        return nil
    }

    private func isMapURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        let host = url.host?.lowercased() ?? ""

        return scheme == "maps" ||
            scheme == "comgooglemaps" ||
            host.contains("maps.apple.com") ||
            host.contains("google.") ||
            host.contains("maps.google.") ||
            host.contains("maps.app.goo.gl") ||
            host.contains("goo.gl")
    }

    private func isAppleMapURL(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        return url.scheme?.lowercased() == "maps" || host.contains("maps.apple.com")
    }

    private func isGoogleMapURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        let host = url.host?.lowercased() ?? ""
        return scheme == "comgooglemaps" ||
            host.contains("google.") ||
            host.contains("maps.google.") ||
            host.contains("maps.app.goo.gl") ||
            host.contains("goo.gl")
    }

    private func appleMapsURL(for query: String) -> URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: query)]
        return components?.url
    }

    private func googleMapsWebURL(for query: String) -> URL? {
        var components = URLComponents(string: "https://www.google.com/maps/search/")
        components?.queryItems = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "query", value: query)
        ]
        return components?.url
    }

    private func googleMapsAppURL(for query: String) -> URL? {
        let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&=?+"))
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "comgooglemaps://?q=\(encoded)")
    }
}

private enum MapOpenPreference: String, CaseIterable, Identifiable {
    case apple = "Apple"
    case google = "Google"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .apple: "map"
        case .google: "globe"
        }
    }
}

private struct DoctorInfoDestination: View {
    @Environment(\.openURL) private var openURL
    let symbol: String
    let title: String
    let detail: String
    let primaryAction: String
    @State private var didConfirm = false
    @State private var actionMessage = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                FCIconBubble(symbol: symbol, tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 58)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(detail)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
            }

            Button {
                openPrimaryAction()
            } label: {
                Label(primaryAction, systemImage: "arrow.up.right")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Capsule().fill(FCTheme.teal))
            }
            .buttonStyle(.plain)

            if didConfirm {
                StatusChip(title: actionMessage, tint: FCTheme.green, symbol: "checkmark.circle")
            }
        }
        .padding(18)
        .fcCard()
    }

    private func openPrimaryAction() {
        guard let url = phoneURL(from: detail) else {
            actionMessage = "Contatto pronto"
            didConfirm = true
            return
        }

        openURL(url) { accepted in
            actionMessage = accepted ? "Chiamata avviata" : "Numero pronto: \(detail)"
            didConfirm = true
        }
    }

    private func phoneURL(from text: String) -> URL? {
        let allowed = CharacterSet(charactersIn: "+0123456789")
        let cleaned = String(text.unicodeScalars.filter { allowed.contains($0) })
        guard !cleaned.isEmpty else { return nil }
        return URL(string: "tel://\(cleaned)")
    }
}

private struct DoctorNotesDestination: View {
    @EnvironmentObject private var store: FiloCuraStore
    let doctor: DoctorContact
    @State private var noteText = ""
    @State private var saved = false

    init(doctor: DoctorContact) {
        self.doctor = doctor
        _noteText = State(initialValue: doctor.lastNotes)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(doctor.name)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text(doctor.lastNotes)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            TextField("Aggiungi nota clinica", text: $noteText, axis: .vertical)
                .font(.system(size: 16, weight: .medium))
                .fcInputText()
                .lineLimit(4...7)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.6), lineWidth: 1))

            Button {
                let value = noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Portare ultimi referti e lista farmaci aggiornata." : noteText
                store.addDoctorNote(doctorID: doctor.id, note: value)
                noteText = value
                saved = true
            } label: {
                Label("Salva nota", systemImage: "checkmark")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Capsule().fill(FCTheme.teal))
            }
            .buttonStyle(.plain)

            if saved {
                StatusChip(title: "Nota salvata nel fascicolo", tint: FCTheme.green, symbol: "checkmark.circle")
            }
        }
        .padding(18)
        .fcCard()
    }
}

private struct DoctorDocumentsDestination: View {
    @EnvironmentObject private var store: FiloCuraStore
    let doctor: DoctorContact
    @State private var activeOption: UploadOption?
    @State private var showScanner = false
    @State private var showPhotoSource = false
    @State private var showCamera = false
    @State private var showPDFImporter = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedDocument: DoctorDocument?
    @State private var feedbackMessage: String?
    @State private var draftName = ""
    @State private var draftDetail = ""
    @State private var draftKind: DoctorDocumentKind = .pdf
    @State private var draftFileURL: URL?
    @State private var draftImageData: Data?
    @State private var draftTags: Set<DocumentTag> = []
    @State private var hasDraftAttachment = false
    @State private var showDraftAdvancedOptions = false

    private var uploadedDocuments: [DoctorDocument] {
        store.doctorDocuments.filter { $0.doctorID == doctor.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Aggiungi documento")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("Collega referti, ricette o PDF a \(doctor.name).")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 10) {
                ForEach(UploadOption.allCases) { option in
                    Button {
                        start(option)
                    } label: {
                        UploadOptionRow(option: option, isActive: activeOption == option)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(option.title)
                }
            }

            if hasDraftAttachment {
                VStack(alignment: .leading, spacing: 13) {
                    HStack {
                        StatusChip(title: "Documento da salvare", tint: FCTheme.green, symbol: "checkmark.circle")
                        Spacer()
                        Button {
                            clearDraft()
                        } label: {
                            Label("Annulla", systemImage: "xmark")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(FCTheme.coral)
                    }

                    PlaceTextField(title: "Nome", placeholder: "Es. Referto sangue.pdf", symbol: "doc.text", text: $draftName)
                    PlaceTextField(title: "Nota opzionale", placeholder: "Aggiungi solo se serve", symbol: "note.text", text: $draftDetail, lineLimit: 2...4)

                    DocumentAdvancedOptions(
                        kind: $draftKind,
                        selectedTags: $draftTags,
                        isExpanded: $showDraftAdvancedOptions
                    )

                    FiloDocumentPreviewCard(
                        name: draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Documento" : draftName,
                        detail: draftDetail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Modifica nome e dettaglio prima di salvare." : draftDetail,
                        fileURL: draftFileURL,
                        imageData: draftImageData,
                        tint: draftKind.tint
                    )

                    Button {
                        saveDraftDocument()
                    } label: {
                        Label("Salva documento", systemImage: "checkmark")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(FCTheme.teal))
                    }
                    .buttonStyle(.plain)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
            }

            if let feedbackMessage {
                StatusChip(title: feedbackMessage, tint: FCTheme.green, symbol: "checkmark.circle")
            }

            if !uploadedDocuments.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Documenti collegati")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.mutedText)
                    VStack(spacing: 9) {
                        ForEach(uploadedDocuments) { document in
                            Button {
                                selectedDocument = document
                            } label: {
                                AttachedDocumentRow(document: document)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(18)
        .fcCard()
        .sheet(isPresented: $showScanner) {
            scannerSheet
        }
        .sheet(isPresented: $showPhotoSource) {
            PhotoSourceSheet(
                selectedPhotoItem: $selectedPhotoItem,
                openCamera: {
                    showPhotoSource = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        showCamera = true
                    }
                }
            )
        }
        .sheet(item: $selectedDocument) { document in
            DoctorDocumentDetailSheet(document: document, doctorName: doctor.name)
                .environmentObject(store)
        }
        .fullScreenCover(isPresented: $showCamera) {
            FiloCameraCaptureView { image in
                let detail = "\(Int(image.size.width)) x \(Int(image.size.height)) px"
                let fileName = "Foto visita - \(doctor.name).jpg"
                let saved = FiloDocumentStorage.saveImage(image, preferredName: fileName)
                prepareDraftDocument(name: fileName, detail: detail, option: .photo, fileURL: saved.fileURL, imageData: saved.imageData)
                showCamera = false
            } onCancel: {
                showCamera = false
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showPDFImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            handlePDFImport(result)
        }
        .onChange(of: selectedPhotoItem) { _, newValue in
            guard let newValue else { return }
            Task {
                await importPhoto(newValue)
            }
        }
    }

    @ViewBuilder
    private var scannerSheet: some View {
        #if targetEnvironment(simulator)
        FiloScannerUnavailableSheet {
            prepareDraftDocument(name: "Scansione demo - \(doctor.name).pdf", detail: "Scanner non disponibile nel simulatore", option: .scan)
            showScanner = false
        } onCancel: {
            showScanner = false
        }
        #else
        #if canImport(VisionKit)
        if FiloCameraTools.isDocumentScannerAvailable {
            FiloDocumentScannerView { scan in
                prepareDraftDocument(
                    name: "Scansione visita - \(doctor.name).pdf",
                    detail: scan.pageCount == 1 ? "1 pagina scansionata" : "\(scan.pageCount) pagine scansionate",
                    option: .scan,
                    fileURL: scan.fileURL
                )
                showScanner = false
            } onCancel: {
                showScanner = false
            }
            .ignoresSafeArea()
        } else {
            FiloScannerUnavailableSheet {
                prepareDraftDocument(name: "Scansione demo - \(doctor.name).pdf", detail: "Scanner non disponibile nel simulatore", option: .scan)
                showScanner = false
            } onCancel: {
                showScanner = false
            }
        }
        #else
        FiloScannerUnavailableSheet {
            prepareDraftDocument(name: "Scansione demo - \(doctor.name).pdf", detail: "Scanner non disponibile", option: .scan)
            showScanner = false
        } onCancel: {
            showScanner = false
        }
        #endif
        #endif
    }

    private func start(_ option: UploadOption) {
        activeOption = option
        switch option {
        case .scan:
            showScanner = true
        case .photo:
            showPhotoSource = true
        case .pdf:
            showPDFImporter = true
        }
    }

    @MainActor
    private func importPhoto(_ item: PhotosPickerItem) async {
        let data = try? await item.loadTransferable(type: Data.self)
        let detail = data.map { ByteCountFormatter.string(fromByteCount: Int64($0.count), countStyle: .file) } ?? "Immagine selezionata"
        let fileName = "Foto visita - \(doctor.name).jpg"
        let fileURL = data.flatMap { FiloDocumentStorage.saveImageData($0, preferredName: fileName) }
        prepareDraftDocument(name: fileName, detail: detail, option: .photo, fileURL: fileURL, imageData: data)
        selectedPhotoItem = nil
        showPhotoSource = false
    }

    private func handlePDFImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else {
            feedbackMessage = "Import PDF annullato"
            return
        }

        let fileURL = FiloDocumentStorage.copyImportedFile(url, preferredName: url.lastPathComponent)
        prepareDraftDocument(name: url.lastPathComponent, detail: "PDF importato da File", option: .pdf, fileURL: fileURL)
    }

    private func prepareDraftDocument(name: String, detail: String, option: UploadOption, fileURL: URL? = nil, imageData: Data? = nil) {
        draftName = name
        draftDetail = detail
        draftKind = option.documentKind
        draftFileURL = fileURL
        draftImageData = imageData
        draftTags = Set(DocumentTag.suggested(for: "\(name) \(detail) \(doctor.specialty)", kind: option.documentKind))
        hasDraftAttachment = true
        activeOption = option
        feedbackMessage = nil
        showDraftAdvancedOptions = false
    }

    private func saveDraftDocument() {
        let tags = draftTags.isEmpty ? DocumentTag.suggested(for: "\(draftName) \(draftDetail) \(doctor.specialty)", kind: draftKind) : DocumentTag.ordered(from: draftTags)
        store.addDoctorDocument(doctorID: doctor.id, name: draftName, detail: draftDetail, kind: draftKind, fileURL: draftFileURL, imageData: draftImageData, tags: tags)
        feedbackMessage = "\(activeOption?.completedTitle ?? "Documento") collegato"
        clearDraft()
    }

    private func clearDraft() {
        draftName = ""
        draftDetail = ""
        draftKind = .pdf
        draftFileURL = nil
        draftImageData = nil
        draftTags = []
        hasDraftAttachment = false
        activeOption = nil
        showDraftAdvancedOptions = false
    }
}

private struct UploadOptionRow: View {
    let option: UploadOption
    let isActive: Bool

    var body: some View {
        HStack(spacing: 12) {
            FCIconBubble(symbol: option.symbol, tint: option.tint, softTint: option.tint.opacity(0.13), size: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text(option.title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
                Text(option.detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .layoutPriority(1)
            Spacer()
            Image(systemName: isActive ? "checkmark.circle.fill" : "chevron.right")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(isActive ? FCTheme.green : FCTheme.mutedText)
        }
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
    }
}

private struct AttachedDocumentRow: View {
    let document: DoctorDocument

    var body: some View {
        HStack(spacing: 11) {
            FCIconBubble(symbol: document.kind.symbol, tint: document.kind.tint, softTint: document.kind.tint.opacity(0.13), size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(document.name)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text(document.detail)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
                DocumentTagList(tags: document.tags)
            }
            Spacer()
            Image(systemName: document.isFavorite ? "star.fill" : "checkmark.seal.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(document.isFavorite ? FCTheme.amber : FCTheme.green)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
    }
}

private struct DoctorDocumentDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: FiloCuraStore
    let document: DoctorDocument
    let doctorName: String
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var currentDocument: DoctorDocument {
        store.doctorDocuments.first { $0.id == document.id } ?? document
    }

    private var resolvedTags: [DocumentTag] {
        currentDocument.tags.isEmpty ? DocumentTag.suggested(for: "\(currentDocument.name) \(currentDocument.detail)", kind: currentDocument.kind) : currentDocument.tags
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 14) {
                        FCIconBubble(symbol: currentDocument.kind.symbol, tint: currentDocument.kind.tint, softTint: currentDocument.kind.tint.opacity(0.13), size: 58)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(currentDocument.name)
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(doctorName)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(FCTheme.teal)
                        }
                    }

                    DetailLine(symbol: "doc.text", text: currentDocument.detail)
                    DetailLine(symbol: "folder", text: "Collegato al fascicolo medico")
                    DocumentTagList(tags: resolvedTags)

                    StatusChip(title: "Documento disponibile", tint: FCTheme.green, symbol: "checkmark.seal.fill")

                    FiloDocumentPreviewCard(
                        name: currentDocument.name,
                        detail: currentDocument.detail,
                        fileURL: currentDocument.fileURL,
                        imageData: currentDocument.imageData,
                        tint: currentDocument.kind.tint
                    )

                    Button {
                        store.toggleDoctorDocumentFavorite(currentDocument)
                    } label: {
                        Label(currentDocument.isFavorite ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti", systemImage: currentDocument.isFavorite ? "star.slash" : "star")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.tealDark)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(FCTheme.surface))
                            .overlay(Capsule().stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 12) {
                        Button {
                            showEdit = true
                        } label: {
                            Label("Modifica", systemImage: "pencil")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Capsule().fill(FCTheme.teal))
                        }
                        .buttonStyle(.plain)

                        Button {
                            showDeleteConfirm = true
                        } label: {
                            Label("Elimina", systemImage: "trash")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.coral)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                                .overlay(Capsule().stroke(FCTheme.coral.opacity(0.24), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Documento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("Elimina documento")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            DoctorDocumentEditorSheet(document: currentDocument)
                .environmentObject(store)
        }
        .confirmationDialog("Eliminare \(currentDocument.name)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina documento", role: .destructive) {
                store.deleteDoctorDocument(currentDocument)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Il documento verra rimosso dal fascicolo.")
        }
        .presentationDetents([.large])
    }
}

private struct DoctorDocumentEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: FiloCuraStore
    let document: DoctorDocument
    @State private var doctorID: UUID
    @State private var name: String
    @State private var detail: String
    @State private var kind: DoctorDocumentKind
    @State private var selectedTags: Set<DocumentTag>
    @State private var showAdvancedOptions = false

    init(document: DoctorDocument) {
        self.document = document
        _doctorID = State(initialValue: document.doctorID)
        _name = State(initialValue: document.name)
        _detail = State(initialValue: document.detail)
        _kind = State(initialValue: document.kind)
        _selectedTags = State(initialValue: Set(document.tags.isEmpty ? DocumentTag.suggested(for: "\(document.name) \(document.detail)", kind: document.kind) : document.tags))
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Modifica documento")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text("Aggiorna nome, tipo e medico collegato.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }

                    if !store.doctors.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Collega a", systemImage: "person.text.rectangle")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                            Picker("Medico", selection: $doctorID) {
                                ForEach(store.doctors) { doctor in
                                    Text(doctor.name).tag(doctor.id)
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.6), lineWidth: 1))
                        }
                    }

                    PlaceTextField(title: "Nome", placeholder: "Es. Referto sangue.pdf", symbol: "doc.text", text: $name)
                    PlaceTextField(title: "Nota opzionale", placeholder: "Aggiungi solo se serve", symbol: "note.text", text: $detail, lineLimit: 2...5)

                    DocumentAdvancedOptions(
                        kind: $kind,
                        selectedTags: $selectedTags,
                        isExpanded: $showAdvancedOptions
                    )
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Modifica documento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.updateDoctorDocument(documentID: document.id, doctorID: doctorID, name: name, detail: detail, kind: kind, tags: DocumentTag.ordered(from: selectedTags))
                        dismiss()
                    }
                    .disabled(store.doctors.isEmpty)
                }
            }
        }
        .presentationDetents([.large])
    }
}

private enum UploadOption: String, CaseIterable, Identifiable {
    case scan
    case photo
    case pdf

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scan: "Scansiona documento"
        case .photo: "Scatta foto"
        case .pdf: "Carica PDF"
        }
    }

    var detail: String {
        switch self {
        case .scan: "Per referti cartacei e ricette"
        case .photo: "Per foto rapide da visita o farmacia"
        case .pdf: "Per file gia salvati sul telefono"
        }
    }

    var symbol: String {
        switch self {
        case .scan: "doc.viewfinder"
        case .photo: "camera.fill"
        case .pdf: "doc.fill"
        }
    }

    var tint: Color {
        switch self {
        case .scan: FCTheme.teal
        case .photo: FCTheme.green
        case .pdf: FCTheme.coral
        }
    }

    var completedTitle: String {
        switch self {
        case .scan: "Scansione"
        case .photo: "Foto"
        case .pdf: "PDF"
        }
    }

    var documentKind: DoctorDocumentKind {
        switch self {
        case .scan: .scan
        case .photo: .photo
        case .pdf: .pdf
        }
    }
}

private extension DoctorDocumentKind {
    var title: String {
        switch self {
        case .scan: "Scan"
        case .photo: "Foto"
        case .pdf: "PDF"
        }
    }

    var symbol: String {
        switch self {
        case .scan: "doc.viewfinder"
        case .photo: "photo.fill"
        case .pdf: "doc.richtext.fill"
        }
    }

    var tint: Color {
        switch self {
        case .scan: FCTheme.teal
        case .photo: FCTheme.green
        case .pdf: FCTheme.coral
        }
    }

    var searchTerms: String {
        switch self {
        case .scan: "scan scansione scanner documento file"
        case .photo: "foto photo immagine image jpg jpeg png documento"
        case .pdf: "pdf documento file allegato"
        }
    }
}

private struct PhotoSourceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedPhotoItem: PhotosPickerItem?
    let openCamera: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Aggiungi foto")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("Scatta una foto o scegli un'immagine gia salvata.")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }

                VStack(spacing: 10) {
                    Button {
                        openCamera()
                    } label: {
                        PhotoSourceRow(
                            title: "Scatta foto",
                            detail: cameraAvailable ? "Apri la fotocamera del telefono" : "Fotocamera non disponibile nel simulatore",
                            symbol: "camera.fill",
                            tint: FCTheme.green,
                            isDisabled: !cameraAvailable
                        )
                    }
                    .disabled(!cameraAvailable)
                    .buttonStyle(.plain)

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images, photoLibrary: .shared()) {
                        PhotoSourceRow(
                            title: "Scegli dalla libreria",
                            detail: "Importa una foto gia presente sul telefono",
                            symbol: "photo.on.rectangle",
                            tint: FCTheme.teal,
                            isDisabled: false
                        )
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Foto documento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(FCTheme.background)
    }

    private var cameraAvailable: Bool {
        FiloCameraTools.isCameraAvailable
    }
}

private struct PhotoSourceRow: View {
    let title: String
    let detail: String
    let symbol: String
    let tint: Color
    let isDisabled: Bool

    var body: some View {
        HStack(spacing: 12) {
            FCIconBubble(symbol: symbol, tint: isDisabled ? FCTheme.mutedText : tint, softTint: isDisabled ? FCTheme.surface : tint.opacity(0.13), size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(isDisabled ? FCTheme.mutedText : FCTheme.text)
                Text(detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Image(systemName: isDisabled ? "exclamationmark.circle" : "chevron.right")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(isDisabled ? FCTheme.mutedText : tint)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.5), lineWidth: 1))
    }
}

private struct VisitsList: View {
    @EnvironmentObject private var store: FiloCuraStore
    let searchText: String

    var filtered: [ClinicalVisit] {
        let query = FascicoloSearch(rawValue: searchText)
        guard !query.isEmpty else { return store.visits }

        var ranked: [(visit: ClinicalVisit, score: Int)] = []
        for visit in store.visits {
            let fields = [
                visit.reason,
                visit.dateText,
                visit.notes,
                visit.diagnosis,
                visit.nextSteps,
                store.doctorName(for: visit.doctorID),
                visit.prescribedMedicines.joined(separator: " "),
                visit.attachments.joined(separator: " "),
                visit.isFavorite ? "preferito star" : "",
                "visita appuntamento medico controllo referto esame diagnosi terapia"
            ]
            let score = query.score(fields)
            if score > 0 {
                ranked.append((visit, score))
            }
        }

        ranked.sort { lhs, rhs in
            lhs.score == rhs.score ? lhs.visit.dateText > rhs.visit.dateText : lhs.score > rhs.score
        }
        return ranked.map { $0.visit }
    }

    var body: some View {
        VStack(spacing: 14) {
            if filtered.isEmpty {
                EmptyFolderState(symbol: "calendar.badge.exclamationmark", title: "Nessuna visita", detail: "Prova con medico, diagnosi o nota della visita.")
            } else {
                ForEach(filtered) { visit in
                    VisitSummaryCard(visit: visit, highlighted: false)
                }
            }
        }
    }
}

private struct VisitSummaryCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let visit: ClinicalVisit
    let highlighted: Bool
    @State private var showDetail = false
    @State private var selectedAttachment: VisitAttachment?

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 13) {
                FCIconBubble(symbol: "calendar", tint: highlighted ? FCTheme.amber : FCTheme.teal, softTint: highlighted ? FCTheme.amberSoft : FCTheme.tealSoft, size: 54)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 7) {
                        Text("\(visit.dateText) · \(store.doctorName(for: visit.doctorID))")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        if visit.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(FCTheme.amber)
                        }
                    }
                    Text(visit.reason)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.tealDark)
                    Text(visit.diagnosis)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                DetailLine(symbol: "list.bullet.clipboard", text: visit.nextSteps)
                if !visit.prescribedMedicines.isEmpty {
                    DetailLine(symbol: "pills", text: "Farmaci: \(visit.prescribedMedicines.joined(separator: ", "))")
                }
            }

            if !visit.attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(visit.attachments, id: \.self) { attachment in
                            Button {
                                selectedAttachment = VisitAttachment(name: attachment, visitReason: visit.reason)
                            } label: {
                                DocumentPill(name: attachment, tint: highlighted ? FCTheme.amber : FCTheme.teal)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Button {
                showDetail = true
            } label: {
                Label("Apri dettaglio visita", systemImage: "chevron.right")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(highlighted ? FCTheme.amber : FCTheme.teal)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: FCTheme.cardRadius, style: .continuous)
                .fill(highlighted ? FCTheme.amberSoft.opacity(0.58) : FCTheme.elevatedSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FCTheme.cardRadius, style: .continuous)
                .stroke((highlighted ? FCTheme.amber : FCTheme.border).opacity(0.35), lineWidth: 1)
        )
        .sheet(isPresented: $showDetail) {
            VisitDetailSheet(visit: visit)
                .environmentObject(store)
        }
        .sheet(item: $selectedAttachment) { attachment in
            VisitAttachmentSheet(attachment: attachment)
        }
    }
}

private struct VisitAttachment: Identifiable {
    var name: String
    var visitReason: String
    var id: String { "\(visitReason)-\(name)" }
}

private struct VisitDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: FiloCuraStore
    let visit: ClinicalVisit
    @State private var showVisitEdit = false
    @State private var showDoctorEdit = false
    @State private var showDeleteConfirm = false

    private var currentVisit: ClinicalVisit {
        store.visits.first { $0.id == visit.id } ?? visit
    }

    private var visitDoctor: DoctorContact? {
        store.doctors.first { $0.id == currentVisit.doctorID }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        FCIconBubble(symbol: "calendar", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 58)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(currentVisit.reason)
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            Text("\(currentVisit.dateText) · \(store.doctorName(for: currentVisit.doctorID))")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(FCTheme.teal)
                        }
                    }

                    DetailLine(symbol: "stethoscope", text: currentVisit.diagnosis)
                    DetailLine(symbol: "list.bullet.clipboard", text: currentVisit.nextSteps)
                    DetailLine(symbol: "note.text", text: currentVisit.notes)

                    if !currentVisit.prescribedMedicines.isEmpty {
                        DetailLine(symbol: "pills", text: "Farmaci: \(currentVisit.prescribedMedicines.joined(separator: ", "))")
                    }

                    if !currentVisit.attachments.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Allegati")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                            ForEach(currentVisit.attachments, id: \.self) { attachment in
                                DocumentPill(name: attachment, tint: FCTheme.teal)
                            }
                        }
                    }

                    Button {
                        store.toggleVisitFavorite(currentVisit)
                    } label: {
                        Label(currentVisit.isFavorite ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti", systemImage: currentVisit.isFavorite ? "star.slash" : "star")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.tealDark)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(FCTheme.surface))
                            .overlay(Capsule().stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        showVisitEdit = true
                    } label: {
                        Label("Modifica visita", systemImage: "pencil")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(FCTheme.teal))
                    }
                    .buttonStyle(.plain)
                    .sheet(isPresented: $showVisitEdit) {
                        AddVisitSheet(visit: currentVisit)
                            .environmentObject(store)
                    }

                    if let visitDoctor {
                        Button {
                            showDoctorEdit = true
                        } label: {
                            Label("Modifica medico visita", systemImage: "pencil")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(FCTheme.teal))
                        }
                        .buttonStyle(.plain)
                        .sheet(isPresented: $showDoctorEdit) {
                            DoctorEditorSheet(doctor: visitDoctor)
                                .environmentObject(store)
                        }
                    }

                    Button {
                        showDeleteConfirm = true
                    } label: {
                        Label("Elimina visita", systemImage: "trash")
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
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Visita")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .confirmationDialog("Eliminare questa visita?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina visita", role: .destructive) {
                store.deleteClinicalVisit(currentVisit)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("La visita verra rimossa dal fascicolo.")
        }
        .presentationDetents([.medium, .large])
    }
}

private struct VisitAttachmentSheet: View {
    @Environment(\.dismiss) private var dismiss
    let attachment: VisitAttachment

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                FCIconBubble(symbol: attachment.name.lowercased().contains("jpg") ? "photo.fill" : "doc.richtext.fill", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 60)
                Text(attachment.name)
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("Allegato della visita: \(attachment.visitReason)")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
                StatusChip(title: "Allegato disponibile nel fascicolo", tint: FCTheme.green, symbol: "checkmark.circle")
                Spacer(minLength: 0)
            }
            .padding(20)
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Allegato")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct PlacesList: View {
    @EnvironmentObject private var store: FiloCuraStore
    let searchText: String
    @State private var selectedPlace: SavedPlace?

    private var filtered: [SavedPlace] {
        let sorted = store.places.sorted {
            if $0.isFavorite != $1.isFavorite {
                return $0.isFavorite && !$1.isFavorite
            }
            return $0.name < $1.name
        }

        let query = FascicoloSearch(rawValue: searchText)
        guard !query.isEmpty else { return sorted }

        var ranked: [(place: SavedPlace, score: Int)] = []
        for place in sorted {
            let fields = [
                place.name,
                place.kind.rawValue,
                place.address,
                place.notes,
                place.isFavorite ? "preferito star" : "",
                "posto luogo indirizzo mappa indicazioni farmacia ospedale spesa negozio"
            ]
            let score = query.score(fields)
            if score > 0 {
                ranked.append((place, score))
            }
        }

        ranked.sort { lhs, rhs in
            lhs.score == rhs.score ? lhs.place.name < rhs.place.name : lhs.score > rhs.score
        }
        return ranked.map { $0.place }
    }

    var body: some View {
        VStack(spacing: 14) {
            SectionTitle(title: "Posti salvati")

            if filtered.isEmpty {
                EmptyFolderState(symbol: "mappin.slash", title: "Nessun posto", detail: "Salva farmacie, ospedali, negozi o luoghi utili per ritrovarli subito.")
            } else {
                ForEach(filtered) { place in
                    Button {
                        selectedPlace = place
                    } label: {
                        PlaceCard(place: place)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(item: $selectedPlace) { place in
            PlaceDetailSheet(placeID: place.id)
                .environmentObject(store)
        }
    }
}

private struct FavoritesList: View {
    @EnvironmentObject private var store: FiloCuraStore
    let searchText: String
    @State private var selectedFavorite: FavoriteFolderItem?

    private var favorites: [FavoriteFolderItem] {
        let items: [FavoriteFolderItem] =
            store.doctors.filter(\.isFavorite).map(FavoriteFolderItem.doctor) +
            store.visits.filter(\.isFavorite).map(FavoriteFolderItem.visit) +
            store.doctorDocuments.filter(\.isFavorite).map(FavoriteFolderItem.document) +
            store.places.filter(\.isFavorite).map(FavoriteFolderItem.place)

        let sorted = items.sorted { $0.title < $1.title }
        let query = FascicoloSearch(rawValue: searchText)
        guard !query.isEmpty else { return sorted }

        var ranked: [(item: FavoriteFolderItem, score: Int)] = []
        for item in sorted {
            let score = query.score([item.searchText, "preferito star"])
            if score > 0 {
                ranked.append((item, score))
            }
        }

        ranked.sort { lhs, rhs in
            lhs.score == rhs.score ? lhs.item.title < rhs.item.title : lhs.score > rhs.score
        }
        return ranked.map { $0.item }
    }

    var body: some View {
        VStack(spacing: 14) {
            SectionTitle(title: "Preferiti")

            if favorites.isEmpty {
                EmptyFolderState(symbol: "star", title: "Nessun preferito", detail: "Apri medici, visite, documenti o posti e tocca la stella per ritrovarli qui.")
            } else {
                ForEach(favorites) { item in
                    Button {
                        selectedFavorite = item
                    } label: {
                        FavoriteFolderCard(item: item)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(item: $selectedFavorite) { item in
            favoriteSheet(item)
        }
    }

    @ViewBuilder
    private func favoriteSheet(_ item: FavoriteFolderItem) -> some View {
        switch item {
        case .doctor(let doctor):
            DoctorActionSheet(doctor: doctor, action: .profile)
                .environmentObject(store)
        case .visit(let visit):
            VisitDetailSheet(visit: visit)
                .environmentObject(store)
        case .document(let document):
            DoctorDocumentDetailSheet(document: document, doctorName: store.doctorName(for: document.doctorID))
                .environmentObject(store)
        case .place(let place):
            PlaceDetailSheet(placeID: place.id)
                .environmentObject(store)
        }
    }
}

private enum FavoriteFolderItem: Identifiable {
    case doctor(DoctorContact)
    case visit(ClinicalVisit)
    case document(DoctorDocument)
    case place(SavedPlace)

    var id: String {
        switch self {
        case .doctor(let doctor): "doctor-\(doctor.id)"
        case .visit(let visit): "visit-\(visit.id)"
        case .document(let document): "document-\(document.id)"
        case .place(let place): "place-\(place.id)"
        }
    }

    var title: String {
        switch self {
        case .doctor(let doctor): doctor.name
        case .visit(let visit): visit.reason
        case .document(let document): document.name
        case .place(let place): place.name
        }
    }

    var subtitle: String {
        switch self {
        case .doctor(let doctor): doctor.specialty
        case .visit(let visit): visit.dateText
        case .document: "Documento"
        case .place(let place): place.kind.rawValue
        }
    }

    var detail: String {
        switch self {
        case .doctor(let doctor): doctor.location
        case .visit(let visit): visit.diagnosis
        case .document(let document): document.detail
        case .place(let place): place.address
        }
    }

    var searchText: String {
        switch self {
        case .document(let document):
            ([title, subtitle, detail, document.kind.title, document.kind.rawValue, document.kind.searchTerms] + document.tags.map(\.rawValue)).joined(separator: " ")
        case .visit(let visit):
            ([title, subtitle, detail, visit.notes, visit.nextSteps] + visit.prescribedMedicines + visit.attachments).joined(separator: " ")
        case .doctor(let doctor):
            [title, subtitle, detail, doctor.phone, doctor.email, doctor.lastNotes, "medico dottore dottoressa"].joined(separator: " ")
        case .place(let place):
            [title, subtitle, detail, place.notes, "posto luogo mappa indicazioni"].joined(separator: " ")
        }
    }

    var symbol: String {
        switch self {
        case .doctor(let doctor): doctor.symbol
        case .visit: "calendar"
        case .document(let document): document.kind.symbol
        case .place(let place): place.kind.symbol
        }
    }

    var tint: Color {
        switch self {
        case .doctor: FCTheme.teal
        case .visit: FCTheme.amber
        case .document(let document): document.kind.tint
        case .place(let place): place.kind.tint
        }
    }
}

private struct FavoriteFolderCard: View {
    let item: FavoriteFolderItem

    var body: some View {
        HStack(spacing: 13) {
            FCIconBubble(symbol: item.symbol, tint: item.tint, softTint: item.tint.opacity(0.13), size: 52)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    Text(item.title)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Image(systemName: "star.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(FCTheme.amber)
                }
                Text(item.subtitle)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(item.tint)
                DetailLine(symbol: "info.circle", text: item.detail)
                if case .document(let document) = item {
                    DocumentTagList(tags: document.tags)
                }
            }
            .layoutPriority(1)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
        }
        .padding(15)
        .fcCard(radius: 18)
    }
}

private struct PlaceCard: View {
    let place: SavedPlace

    var body: some View {
        HStack(spacing: 13) {
            FCIconBubble(symbol: place.kind.symbol, tint: place.kind.tint, softTint: place.kind.tint.opacity(0.13), size: 52)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    Text(place.name)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    if place.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.amber)
                    }
                }
                Text(place.kind.rawValue)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(place.kind.tint)
                DetailLine(symbol: "mappin.and.ellipse", text: place.address)
            }
            .layoutPriority(1)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
        }
        .padding(15)
        .fcCard(radius: 18)
    }
}

private struct AddPlaceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: FiloCuraStore
    var defaultFavorite = false
    let place: SavedPlace?
    @State private var name = ""
    @State private var address = ""
    @State private var notes = ""
    @State private var kind: SavedPlaceKind = .other

    init(defaultFavorite: Bool = false, place: SavedPlace? = nil) {
        self.defaultFavorite = defaultFavorite
        self.place = place
        _name = State(initialValue: place?.name ?? "")
        _address = State(initialValue: place?.address ?? "")
        _notes = State(initialValue: place?.notes ?? "")
        _kind = State(initialValue: place?.kind ?? .other)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(place == nil ? "Nuovo posto" : "Modifica posto")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text(place == nil ? "Salva un luogo utile per Maria o per la famiglia." : "Aggiorna nome, indirizzo e note del luogo.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }

                    PlaceTextField(title: "Nome", placeholder: "Es. Farmacia vicino casa", symbol: "mappin.and.ellipse", text: $name)
                    PlaceTextField(title: "Indirizzo", placeholder: "Via, citta o link Maps", symbol: "location", text: $address)
                    PlaceTextField(title: "Note", placeholder: "Perche e utile?", symbol: "note.text", text: $notes, lineLimit: 3...6)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Tipo")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(SavedPlaceKind.allCases) { option in
                                    CategoryChip(
                                        title: option.rawValue,
                                        symbol: option.symbol,
                                        isSelected: kind == option,
                                        tint: option.tint
                                    ) {
                                        kind = option
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle(place == nil ? "Aggiungi posto" : "Modifica posto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        if let place {
                            store.updateSavedPlace(placeID: place.id, name: name, kind: kind, address: address, notes: notes)
                        } else {
                            store.addSavedPlace(name: name, kind: kind, address: address, notes: notes, isFavorite: defaultFavorite)
                        }
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.large])
    }
}

private struct PlaceDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var store: FiloCuraStore
    let placeID: UUID
    @State private var showEdit = false
    @State private var showDeleteConfirm = false
    @State private var showDirectionsChooser = false

    private var place: SavedPlace? {
        store.places.first { $0.id == placeID }
    }

    var body: some View {
        NavigationStack {
            if let place {
                VStack(alignment: .leading, spacing: 17) {
                    HStack(spacing: 14) {
                        FCIconBubble(symbol: place.kind.symbol, tint: place.kind.tint, softTint: place.kind.tint.opacity(0.13), size: 60)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(place.name)
                                .font(.system(size: 23, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            Text(place.kind.rawValue)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(place.kind.tint)
                        }
                    }

                    DetailLine(symbol: "mappin.and.ellipse", text: place.address)
                    DetailLine(symbol: "note.text", text: place.notes)
                    DetailLine(symbol: "person.fill", text: "Salvato da \(store.memberName(for: place.addedBy))")

                    Button {
                        showDirectionsChooser = true
                    } label: {
                        Label("Apri indicazioni", systemImage: "arrow.up.right")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Capsule().fill(place.kind.tint))
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.togglePlaceFavorite(place)
                    } label: {
                        Label(place.isFavorite ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti", systemImage: place.isFavorite ? "star.slash" : "star")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.tealDark)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(FCTheme.surface))
                            .overlay(Capsule().stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        showEdit = true
                    } label: {
                        Label("Modifica posto", systemImage: "pencil")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(place.kind.tint))
                    }
                    .buttonStyle(.plain)

                    Button {
                        showDeleteConfirm = true
                    } label: {
                        Label("Elimina posto", systemImage: "trash")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.coral)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                            .overlay(Capsule().stroke(FCTheme.coral.opacity(0.24), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 0)
                }
                .padding(20)
                .background(FCTheme.background.ignoresSafeArea())
                .navigationTitle("Posto")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fine") { dismiss() }
                    }
                }
                .sheet(isPresented: $showEdit) {
                    AddPlaceSheet(place: place)
                        .environmentObject(store)
                }
                .confirmationDialog("Eliminare \(place.name)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                    Button("Elimina posto", role: .destructive) {
                        store.deleteSavedPlace(place)
                        dismiss()
                    }
                    Button("Annulla", role: .cancel) {}
                } message: {
                    Text("Il posto verra rimosso dal fascicolo e dai preferiti.")
                }
                .confirmationDialog("Apri indicazioni con", isPresented: $showDirectionsChooser, titleVisibility: .visible) {
                    ForEach(FiloDirectionsChoice.allCases) { choice in
                        Button {
                            FiloDirections.open(choice, destination: place.address, openURL: openURL)
                        } label: {
                            Label(choice.rawValue, systemImage: choice.symbol)
                        }
                    }
                    Button("Annulla", role: .cancel) {}
                } message: {
                    Text(place.address)
                }
            } else {
                EmptyFolderState(symbol: "mappin.slash", title: "Posto non trovato", detail: "Questo posto non e piu disponibile nel fascicolo.")
                    .padding(20)
                    .background(FCTheme.background.ignoresSafeArea())
            }
        }
        .presentationDetents([.medium, .large])
    }

}

private struct PlaceTextField: View {
    let title: String
    let placeholder: String
    let symbol: String
    @Binding var text: String
    var lineLimit: ClosedRange<Int> = 1...2

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
            TextField(placeholder, text: $text, axis: .vertical)
                .font(.system(size: 16, weight: .medium))
                .fcInputText()
                .lineLimit(lineLimit)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.6), lineWidth: 1))
        }
    }
}

private struct EmptyFolderState: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            FCIconBubble(symbol: symbol, tint: FCTheme.mutedText, softTint: FCTheme.surface, size: 52)
            Text(title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.text)
            Text(detail)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(FCTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .fcCard(radius: 18)
    }
}

private extension SavedPlaceKind {
    var tint: Color {
        switch self {
        case .pharmacy: FCTheme.green
        case .hospital: FCTheme.teal
        case .grocery: FCTheme.amber
        case .wellness: FCTheme.coral
        case .other: FCTheme.tealDark
        }
    }
}

private struct DocumentAdvancedOptions: View {
    @Binding var kind: DoctorDocumentKind
    @Binding var selectedTags: Set<DocumentTag>
    @Binding var isExpanded: Bool

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Tipo")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(FCTheme.mutedText)

                    HStack(spacing: 8) {
                        ForEach(DoctorDocumentKind.allCases, id: \.self) { option in
                            CategoryChip(
                                title: option.title,
                                symbol: option.symbol,
                                isSelected: kind == option,
                                tint: option.tint
                            ) {
                                kind = option
                                if selectedTags.isEmpty {
                                    selectedTags = Set(DocumentTag.suggested(for: option.title, kind: option))
                                }
                            }
                        }
                    }
                }

                DocumentTagEditor(selectedTags: $selectedTags)
            }
            .padding(.top, 12)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(FCTheme.tealSoft))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Opzioni avanzate")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("Tipo e tag sono gia gestiti in automatico.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }

                Spacer()
            }
        }
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
    }
}

private struct DocumentTagEditor: View {
    @Binding var selectedTags: Set<DocumentTag>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("Tag", systemImage: "tag")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                Spacer()
                if selectedTags.isEmpty {
                    Text("Automatici")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(FCTheme.teal)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(DocumentTag.allCases) { tag in
                        Button {
                            if selectedTags.contains(tag) {
                                selectedTags.remove(tag)
                            } else {
                                selectedTags.insert(tag)
                            }
                        } label: {
                            DocumentTagChip(tag: tag, isSelected: selectedTags.contains(tag), compact: false)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct DocumentTagList: View {
    let tags: [DocumentTag]

    var body: some View {
        if !tags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(tags) { tag in
                        DocumentTagChip(tag: tag, isSelected: true, compact: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct DocumentTagChip: View {
    let tag: DocumentTag
    let isSelected: Bool
    var compact: Bool

    var body: some View {
        HStack(spacing: compact ? 4 : 6) {
            Image(systemName: tag.symbol)
                .font(.system(size: compact ? 11 : 13, weight: .bold))
            Text(tag.rawValue)
                .font(.system(size: compact ? 11 : 13, weight: .bold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundStyle(isSelected ? tag.tint : FCTheme.mutedText)
        .padding(.horizontal, compact ? 8 : 11)
        .padding(.vertical, compact ? 5 : 8)
        .background(Capsule().fill(isSelected ? tag.tint.opacity(0.14) : FCTheme.surface))
        .overlay(Capsule().stroke(isSelected ? tag.tint.opacity(0.28) : FCTheme.border.opacity(0.55), lineWidth: 1))
    }
}

private extension DocumentTag {
    var symbol: String {
        switch self {
        case .ricetta: "pills"
        case .esame: "doc.text.magnifyingglass"
        case .farmacia: "cross.case"
        case .documento: "doc.text"
        case .importante: "exclamationmark.circle"
        case .daRinnovare: "calendar.badge.clock"
        }
    }

    var tint: Color {
        switch self {
        case .ricetta: FCTheme.coral
        case .esame: FCTheme.amber
        case .farmacia: FCTheme.green
        case .documento: FCTheme.teal
        case .importante: FCTheme.coral
        case .daRinnovare: FCTheme.blue
        }
    }
}

private struct DocumentsList: View {
    @EnvironmentObject private var store: FiloCuraStore
    let searchText: String
    @State private var selectedDocument: FolderDocument?

    private var documents: [FolderDocument] {
        let base = [
            FolderDocument(id: "seed-referto-ginocchio", uploadedID: nil, name: "Referto ginocchio.pdf", owner: "Dott. Paolo Bianchi", dateText: sampleDateText(daysFromToday: 0), detail: "Documento medico gia presente nel fascicolo.", kind: .pdf, isFavorite: false, tags: [.esame, .documento]),
            FolderDocument(id: "seed-ricetta-dermatologo", uploadedID: nil, name: "Ricetta dermatologo.pdf", owner: "Anna Rossi", dateText: sampleDateText(daysFromToday: -1), detail: "Ricetta caricata dalla bacheca.", kind: .pdf, isFavorite: false, tags: [.ricetta, .documento]),
            FolderDocument(id: "seed-esami-sangue", uploadedID: nil, name: "Esami sangue.pdf", owner: "Ospedale San Raffaele", dateText: sampleDateText(daysFromToday: -2), detail: "Referto laboratorio.", kind: .pdf, isFavorite: false, tags: [.esame, .documento]),
            FolderDocument(id: "seed-tessera-sanitaria", uploadedID: nil, name: "Tessera sanitaria.jpg", owner: "Documento personale", dateText: "Aggiornata", detail: "Foto documento personale.", kind: .photo, isFavorite: false, tags: [.documento, .daRinnovare]),
            FolderDocument(id: "seed-piano-terapia", uploadedID: nil, name: "Piano terapia.pdf", owner: "Dott.ssa Elena Ferri", dateText: sampleDateText(daysFromToday: -12), detail: "Piano terapia cardiologica.", kind: .pdf, isFavorite: false, tags: [.documento, .importante])
        ]

        let uploaded = store.doctorDocuments.map { document in
            let tags = document.tags.isEmpty ? DocumentTag.suggested(for: "\(document.name) \(document.detail)", kind: document.kind) : document.tags
            return FolderDocument(
                id: document.id.uuidString,
                uploadedID: document.id,
                name: document.name,
                owner: store.doctorName(for: document.doctorID),
                dateText: "Ora",
                detail: document.detail,
                kind: document.kind,
                isFavorite: document.isFavorite,
                tags: tags
            )
        }

        let personal = store.personDocuments.map { document in
            let tags = document.tags.isEmpty ? DocumentTag.suggested(for: "\(document.name) \(document.detail) \(document.kind.rawValue)", kind: document.sourceKind) : document.tags
            return FolderDocument(
                id: "person-\(document.id.uuidString)",
                personDocumentID: document.id,
                name: document.name,
                owner: "Profilo assistito",
                dateText: document.kind.rawValue,
                detail: document.detail,
                kind: document.sourceKind,
                isFavorite: false,
                tags: tags
            )
        }

        return uploaded + personal + base
    }

    var filtered: [FolderDocument] {
        let query = FascicoloSearch(rawValue: searchText)
        guard !query.isEmpty else { return documents }

        var ranked: [(document: FolderDocument, score: Int)] = []
        for document in documents {
            let score = query.score(document.searchFields)
            if score > 0 {
                ranked.append((document, score))
            }
        }

        ranked.sort { lhs, rhs in
            lhs.score == rhs.score ? lhs.document.name < rhs.document.name : lhs.score > rhs.score
        }
        return ranked.map { $0.document }
    }

    private func sampleDateText(daysFromToday offset: Int) -> String {
        let date = Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        return FiloDateText.dateString(from: date)
    }

    var body: some View {
        VStack(spacing: 12) {
            if filtered.isEmpty {
                EmptyFolderState(symbol: "doc.text.magnifyingglass", title: "Nessun documento", detail: "Prova con un altro nome o carica un documento da un medico.")
            } else {
                ForEach(filtered) { document in
                    Button {
                        selectedDocument = document
                    } label: {
                        FolderDocumentRow(document: document)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(item: $selectedDocument) { document in
            FolderDocumentDetailSheet(document: document)
                .environmentObject(store)
        }
    }
}

private struct FolderDocument: Identifiable {
    let id: String
    var uploadedID: UUID? = nil
    var personDocumentID: UUID? = nil
    var name: String
    var owner: String
    var dateText: String
    var detail: String
    var kind: DoctorDocumentKind
    var isFavorite: Bool
    var tags: [DocumentTag] = []
}

private struct FolderDocumentRow: View {
    let document: FolderDocument

    var body: some View {
        HStack(spacing: 13) {
            FCIconBubble(symbol: document.kind.symbol, tint: document.tint, softTint: document.tint.opacity(0.13), size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(document.name)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Text(document.owner)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                Text(document.dateText)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FCTheme.teal)
                DocumentTagList(tags: document.tags)
            }
            Spacer()
            Image(systemName: document.isFavorite ? "star.fill" : "chevron.right")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(document.isFavorite ? FCTheme.amber : FCTheme.mutedText)
        }
        .padding(14)
        .fcCard(radius: 18)
    }
}

private struct FolderDocumentDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: FiloCuraStore
    let document: FolderDocument
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var uploadedDocument: DoctorDocument? {
        guard let uploadedID = document.uploadedID else { return nil }
        return store.doctorDocuments.first { $0.id == uploadedID }
    }

    private var personDocument: PersonDocument? {
        guard let personDocumentID = document.personDocumentID else { return nil }
        return store.personDocuments.first { $0.id == personDocumentID }
    }

    private var currentName: String {
        uploadedDocument?.name ?? personDocument?.name ?? document.name
    }

    private var currentOwner: String {
        uploadedDocument.map { store.doctorName(for: $0.doctorID) } ?? document.owner
    }

    private var currentDateText: String {
        personDocument?.kind.rawValue ?? document.dateText
    }

    private var currentDetail: String {
        uploadedDocument?.detail ?? personDocument?.detail ?? document.detail
    }

    private var currentKind: DoctorDocumentKind {
        uploadedDocument?.kind ?? personDocument?.sourceKind ?? document.kind
    }

    private var currentTags: [DocumentTag] {
        let tags = uploadedDocument?.tags ?? personDocument?.tags ?? document.tags
        return tags.isEmpty ? DocumentTag.suggested(for: "\(currentName) \(currentDetail) \(currentDateText)", kind: currentKind) : tags
    }

    private var currentTint: Color {
        currentTags.contains(.ricetta) ? FCTheme.coral : currentKind.tint
    }

    private var isFavorite: Bool {
        uploadedDocument?.isFavorite ?? document.isFavorite
    }

    private var canDelete: Bool {
        uploadedDocument != nil || personDocument != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
                    HStack(spacing: 14) {
                        FCIconBubble(symbol: currentKind.symbol, tint: currentTint, softTint: currentTint.opacity(0.13), size: 60)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(currentName)
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(currentOwner)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(FCTheme.teal)
                        }
                    }

                    DetailLine(symbol: "calendar", text: currentDateText)
                    DetailLine(symbol: "doc.text", text: currentDetail)
                    DocumentTagList(tags: currentTags)
                    StatusChip(title: "Documento disponibile", tint: FCTheme.green, symbol: "checkmark.seal.fill")

                    FiloDocumentPreviewCard(
                        name: currentName,
                        detail: currentDetail,
                        fileURL: uploadedDocument?.fileURL ?? personDocument?.fileURL,
                        imageData: uploadedDocument?.imageData ?? personDocument?.imageData,
                        tint: currentTint
                    )

                    if let uploadedDocument {
                        Button {
                            store.toggleDoctorDocumentFavorite(uploadedDocument)
                        } label: {
                            Label(isFavorite ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti", systemImage: isFavorite ? "star.slash" : "star")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.tealDark)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(FCTheme.surface))
                                .overlay(Capsule().stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    if canDelete {
                        HStack(spacing: 12) {
                            if uploadedDocument != nil {
                                Button {
                                    showEdit = true
                                } label: {
                                    Label("Modifica", systemImage: "pencil")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(Capsule().fill(FCTheme.teal))
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                showDeleteConfirm = true
                            } label: {
                                Label("Elimina", systemImage: "trash")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.coral)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                                    .overlay(Capsule().stroke(FCTheme.coral.opacity(0.24), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Documento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if canDelete {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel("Elimina documento")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            if let uploadedDocument {
                DoctorDocumentEditorSheet(document: uploadedDocument)
                    .environmentObject(store)
            }
        }
        .confirmationDialog("Eliminare \(currentName)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            if let uploadedDocument {
                Button("Elimina documento", role: .destructive) {
                    store.deleteDoctorDocument(uploadedDocument)
                    dismiss()
                }
            }
            if let personDocument {
                Button("Elimina documento personale", role: .destructive) {
                    store.deletePersonDocument(personDocument)
                    dismiss()
                }
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Il documento verra rimosso dal fascicolo.")
        }
        .presentationDetents([.large])
    }
}

private extension FolderDocument {
    var searchFields: [String] {
        [name, owner, dateText, detail, kind.title, kind.rawValue, kind.searchTerms, "fascicolo documento allegato"] + tags.map(\.rawValue)
    }

    var tint: Color {
        tags.contains(.ricetta) || name.lowercased().contains("ricetta") ? FCTheme.coral : kind.tint
    }
}
