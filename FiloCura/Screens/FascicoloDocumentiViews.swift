import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif
#if canImport(VisionKit)
import VisionKit
#endif

// Lista documenti, dettaglio e strumenti tag. Estratto da FascicoloView.

struct DocumentAdvancedOptions: View {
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

struct DocumentTagEditor: View {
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

struct DocumentTagList: View {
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

struct DocumentTagChip: View {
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

struct DocumentsList: View {
    @EnvironmentObject private var store: FiloCuraStore
    let searchText: String
    @State private var selectedDocument: FolderDocument?

    private var documents: [FolderDocument] {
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
                owner: store.currentArea.kind == .household ? "Profilo casa" : "Profilo assistito",
                dateText: document.kind.rawValue,
                detail: document.detail,
                kind: document.sourceKind,
                isFavorite: false,
                tags: tags
            )
        }

        return uploaded + personal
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

    var body: some View {
        VStack(spacing: 12) {
            if filtered.isEmpty {
                EmptyFolderState(symbol: "doc.text.magnifyingglass", title: "Nessun documento", detail: emptyDetail)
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

    private var emptyDetail: String {
        if store.currentArea.kind == .household {
            return "Carica documenti di famiglia, scuola, casa o salute quando servono."
        }

        return "Prova con un altro nome o carica un documento da un medico."
    }
}

struct FolderDocument: Identifiable {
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

extension FolderDocument {
    var searchFields: [String] {
        [name, owner, dateText, detail, kind.title, kind.rawValue, kind.searchTerms, "fascicolo documento allegato"] + tags.map(\.rawValue)
    }

    var tint: Color {
        tags.contains(.ricetta) || name.lowercased().contains("ricetta") ? FCTheme.coral : kind.tint
    }
}
