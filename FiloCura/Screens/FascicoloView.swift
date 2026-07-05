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
            title: store.spaceProfile.folderTitle,
            subtitle: store.spaceProfile.folderSubtitle,
            trailing: AnyView(HeaderIconButton(symbol: "plus") {
                activeAddSheet = FolderAddSheet(mode: mode)
            }),
            showsAreaSwitcher: true
        ) {
            FolderModePicker(selection: $mode)

            if isFascicoloEmpty {
                FirstUseTipCard(
                    title: store.currentArea.kind == .household ? "Raccogli i documenti" : "Costruisci il fascicolo",
                    detail: store.currentArea.kind == .household ? "Inizia da scuola, casa, salute o documenti personali. Tutto resta separato da altre gestioni." : "Inizia da un medico, una visita o un documento. Tutto resta cercabile e ordinato per la famiglia.",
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

    func label(for profile: SpaceProfile) -> String {
        switch self {
        case .doctors: profile.contactsLabel
        case .visits: profile.visitsLabel
        default: rawValue
        }
    }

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

struct FascicoloSearch {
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
    @EnvironmentObject private var store: FiloCuraStore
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
                            Text(mode.label(for: store.spaceProfile))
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

