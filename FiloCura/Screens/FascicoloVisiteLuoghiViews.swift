import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif
#if canImport(VisionKit)
import VisionKit
#endif

// Visite cliniche, luoghi salvati e preferiti. Estratto da FascicoloView.

struct VisitsList: View {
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

struct VisitSummaryCard: View {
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

struct PlacesList: View {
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

struct FavoritesList: View {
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

struct AddPlaceSheet: View {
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
                        Text(place == nil ? "Salva un luogo utile per la famiglia." : "Aggiorna nome, indirizzo e note del luogo.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }

                    PlaceTextField(title: "Nome", placeholder: "Es. Farmacia vicino casa", symbol: "mappin.and.ellipse", text: $name)
                    PlaceTextField(title: "Indirizzo", placeholder: "Via, città o link Maps", symbol: "location", text: $address)
                    PlaceTextField(title: "Note", placeholder: "Perché e utile?", symbol: "note.text", text: $notes, lineLimit: 3...6)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Tipo")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(store.spaceProfile.placeKinds(including: kind)) { option in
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
                EmptyFolderState(symbol: "mappin.slash", title: "Posto non trovato", detail: "Questo posto non e più disponibile nel fascicolo.")
                    .padding(20)
                    .background(FCTheme.background.ignoresSafeArea())
            }
        }
        .presentationDetents([.medium, .large])
    }

}

struct PlaceTextField: View {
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

struct EmptyFolderState: View {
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

