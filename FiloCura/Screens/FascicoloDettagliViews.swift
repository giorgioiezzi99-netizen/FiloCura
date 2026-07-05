import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif
#if canImport(VisionKit)
import VisionKit
#endif

// Destinazioni della scheda contatto (indicazioni, info, note, documenti)
// e dettaglio/modifica documento. Estratto da FascicoloView.

struct DoctorDirectionsDestination: View {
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
        FiloDirections.normalizedURL(from: text)
    }

    private func isMapURL(_ url: URL) -> Bool {
        FiloDirections.isMapURL(url)
    }

    private func isAppleMapURL(_ url: URL) -> Bool {
        FiloDirections.isAppleMapURL(url)
    }

    private func isGoogleMapURL(_ url: URL) -> Bool {
        FiloDirections.isGoogleMapURL(url)
    }

    private func appleMapsURL(for query: String) -> URL? {
        FiloDirections.appleMapsURL(for: query)
    }

    private func googleMapsWebURL(for query: String) -> URL? {
        FiloDirections.googleMapsWebURL(for: query)
    }

    private func googleMapsAppURL(for query: String) -> URL? {
        FiloDirections.googleMapsAppURL(for: query)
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

struct DoctorInfoDestination: View {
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

struct DoctorNotesDestination: View {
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

struct DoctorDocumentsDestination: View {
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
                let isWarning = feedbackMessage.localizedCaseInsensitiveContains("non") || feedbackMessage.localizedCaseInsensitiveContains("troppo")
                StatusChip(title: feedbackMessage, tint: isWarning ? FCTheme.amber : FCTheme.green, symbol: isWarning ? "info.circle" : "checkmark.circle")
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
                guard let fileURL = saved.fileURL else {
                    feedbackMessage = "Foto troppo grande o non salvata."
                    showCamera = false
                    return
                }
                prepareDraftDocument(name: fileName, detail: detail, option: .photo, fileURL: fileURL, imageData: saved.imageData)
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
            feedbackMessage = "Scanner disponibile su iPhone reale."
            showScanner = false
        } onCancel: {
            showScanner = false
        }
        #else
        #if canImport(VisionKit)
        if FiloCameraTools.isDocumentScannerAvailable {
            FiloDocumentScannerView { scan in
                guard let fileURL = scan.fileURL else {
                    feedbackMessage = "Scansione non salvata. Riprova dal telefono."
                    showScanner = false
                    return
                }
                prepareDraftDocument(
                    name: "Scansione visita - \(doctor.name).pdf",
                    detail: scan.pageCount == 1 ? "1 pagina scansionata" : "\(scan.pageCount) pagine scansionate",
                    option: .scan,
                    fileURL: fileURL
                )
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
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            feedbackMessage = "Foto non importata."
            selectedPhotoItem = nil
            showPhotoSource = false
            return
        }
        let detail = ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
        let fileName = "Foto visita - \(doctor.name).jpg"
        guard let fileURL = FiloDocumentStorage.saveImageData(data, preferredName: fileName) else {
            feedbackMessage = "Foto troppo grande o non salvata."
            selectedPhotoItem = nil
            showPhotoSource = false
            return
        }
        prepareDraftDocument(name: fileName, detail: detail, option: .photo, fileURL: fileURL)
        selectedPhotoItem = nil
        showPhotoSource = false
    }

    private func handlePDFImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else {
            feedbackMessage = "Import PDF annullato"
            return
        }

        guard let fileURL = FiloDocumentStorage.copyImportedFile(url, preferredName: url.lastPathComponent) else {
            feedbackMessage = "PDF troppo grande o non salvato."
            return
        }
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

struct UploadOptionRow: View {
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

struct AttachedDocumentRow: View {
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

struct DoctorDocumentDetailSheet: View {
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

struct DoctorDocumentEditorSheet: View {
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

enum UploadOption: String, CaseIterable, Identifiable {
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

extension DoctorDocumentKind {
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

struct PhotoSourceSheet: View {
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

