import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif
#if canImport(VisionKit)
import VisionKit
#endif

// Contatti/medici del fascicolo e fogli di aggiunta visita/documento.
// Estratto da FascicoloView.

struct DoctorsList: View {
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
                EmptyFolderState(
                    symbol: "person.text.rectangle",
                    title: store.spaceProfile.isHousehold ? "Nessun contatto" : "Nessun medico",
                    detail: store.spaceProfile.isHousehold ? "Salva i contatti utili di casa: medico di base, scuola, condominio, artigiani." : "Prova con un altro nome, specialità o posto."
                )
            } else {
                ForEach(filtered) { doctor in
                    DoctorCard(doctor: doctor)
                }
            }

            if let visit = store.visits.first {
                SectionTitle(title: store.spaceProfile.isHousehold ? "Ultimo appuntamento" : "Ultima visita")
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

enum DoctorAction: String, Identifiable {
    case profile
    case call
    case directions
    case notes
    case documents

    var id: String { rawValue }
}

struct DoctorActionSheet: View {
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

struct DoctorEditorSheet: View {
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
                        Text(doctor == nil ? (store.spaceProfile.isHousehold ? "Nuovo contatto" : "Nuovo medico") : (store.spaceProfile.isHousehold ? "Modifica contatto" : "Modifica medico"))
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text(store.spaceProfile.isHousehold ? "Aggiorna contatti, indirizzo e note." : "Aggiorna contatti, indirizzo e note del medico.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }

                    PlaceTextField(title: "Nome", placeholder: "Es. Dott.ssa Maria Verdi", symbol: "person.text.rectangle", text: $name)
                    PlaceTextField(title: "Specialità", placeholder: "Cardiologa, Ortopedico...", symbol: "stethoscope", text: $specialty)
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

struct AddVisitSheet: View {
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

struct AddFolderDocumentSheet: View {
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
    @State private var feedbackMessage: String?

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

                    if let feedbackMessage {
                        StatusChip(title: feedbackMessage, tint: FCTheme.amber, symbol: "info.circle")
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
                guard let fileURL = saved.fileURL else {
                    feedbackMessage = "Foto troppo grande o non salvata."
                    showCamera = false
                    return
                }
                prepareDraftAttachment(name: fallbackName, detail: fallbackDetail, kind: .photo, fileURL: fileURL, imageData: saved.imageData)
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
                guard let fileURL = scan.fileURL else {
                    feedbackMessage = "Scansione non salvata. Riprova dal telefono."
                    showScanner = false
                    return
                }
                prepareDraftAttachment(name: fileName, detail: fileDetail, kind: .scan, fileURL: fileURL)
                showScanner = false
            } onCancel: {
                showScanner = false
            }
            .ignoresSafeArea()
        } else {
            FiloScannerUnavailableSheet {
                feedbackMessage = "Scanner disponibile su iPhone reale."
                showScanner = false
            } onCancel: {
                showScanner = false
            }
        }
        #else
        FiloScannerUnavailableSheet {
            feedbackMessage = "Scanner non disponibile su questo dispositivo."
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
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            feedbackMessage = "Foto non importata."
            selectedPhotoItem = nil
            showPhotoSource = false
            return
        }
        let fallbackName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Foto fascicolo.jpg" : name
        let fallbackDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file) : detail
        guard let fileURL = FiloDocumentStorage.saveImageData(data, preferredName: fallbackName) else {
            feedbackMessage = "Foto troppo grande o non salvata."
            selectedPhotoItem = nil
            showPhotoSource = false
            return
        }
        prepareDraftAttachment(name: fallbackName, detail: fallbackDetail, kind: .photo, fileURL: fileURL)
        selectedPhotoItem = nil
        showPhotoSource = false
    }

    private func handlePDFImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        let fallbackDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "PDF importato da File" : detail
        let fileName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? url.lastPathComponent : name
        guard let fileURL = FiloDocumentStorage.copyImportedFile(url, preferredName: fileName) else {
            feedbackMessage = "PDF troppo grande o non salvato."
            return
        }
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
        feedbackMessage = nil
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
        feedbackMessage = nil
        showAdvancedOptions = false
    }

    private func resolvedTags(name: String, detail: String, kind: DoctorDocumentKind) -> [DocumentTag] {
        if selectedTags.isEmpty {
            return DocumentTag.suggested(for: "\(name) \(detail)", kind: kind)
        }
        return DocumentTag.ordered(from: selectedTags)
    }
}

