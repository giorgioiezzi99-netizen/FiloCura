import Foundation

/// Configurazione centralizzata dello spazio attivo.
///
/// Tutto cio che cambia tra uno spazio di cura (`primaryCare`, `careCircle`)
/// e uno spazio casa/famiglia (`household`) vive qui: vocabolario, sezioni
/// visibili, categorie proposte e default dei form. Le viste leggono il
/// profilo da `store.spaceProfile` invece di confrontare `kind == .household`.
struct SpaceProfile: Equatable {
    enum Mode: Equatable {
        case care
        case household
    }

    let mode: Mode

    static func profile(for kind: CareAreaKind) -> SpaceProfile {
        SpaceProfile(mode: kind == .household ? .household : .care)
    }

    var isHousehold: Bool { mode == .household }

    // MARK: - Vocabolario

    var folderTitle: String { isHousehold ? "Documenti" : "Fascicolo" }
    var folderSubtitle: String { isHousehold ? "Documenti, contatti e posti" : "Documenti, medici e visite" }
    var contactsLabel: String { isHousehold ? "Contatti" : "Medici" }
    var contactsFullLabel: String { isHousehold ? "Contatti utili" : "Medici" }
    var visitsLabel: String { isHousehold ? "Appuntamenti" : "Visite" }
    var medicationsSubtitle: String { isHousehold ? "Promemoria e integratori" : "Promemoria e terapia" }
    var personProfileOwnerLabel: String { isHousehold ? "Profilo casa" : "Profilo assistito" }
    var membersSectionTitle: String { isHousehold ? "Persone di casa" : "Cerchia di cura" }
    var personNamePlaceholder: String { isHousehold ? "Es. Famiglia Rossi" : "Es. Maria Rossi" }

    func tabLabel(for tab: AppTab) -> String {
        tab == .folder ? folderTitle : tab.rawValue
    }

    // MARK: - Sezioni e comportamento

    /// In casa la tab Farmaci lascia il posto a Spese nella barra principale;
    /// la sezione resta raggiungibile da "Altro".
    var prefersMedicationsInTabBar: Bool { !isHousehold }

    /// La guida iniziale propone "Aggiungi farmaco" solo negli spazi di cura.
    var includesMedicationSetupGuide: Bool { !isHousehold }

    /// Eta, relazione, invalidita e contrassegno hanno senso solo
    /// quando lo spazio ruota attorno a una persona assistita.
    var showsCareProfileFields: Bool { !isHousehold }

    // MARK: - Default dei form

    var defaultEventCategory: EventCategory { isHousehold ? .altro : .visitaMedica }
    var defaultNoteCategory: CareCategory { isHousehold ? .casa : .salute }

    // MARK: - Categorie proposte

    var eventCategories: [EventCategory] {
        isHousehold
            ? [.scadenza, .trasporto, .visitaMedica, .altro]
            : EventCategory.allCases.filter { $0 != .farmaco }
    }

    var noteCategories: [CareCategory] {
        isHousehold
            ? [.casa, .pasti, .salute, .altro]
            : CareCategory.allCases
    }

    var expenseCategories: [ExpenseCategory] {
        isHousehold
            ? [.groceries, .transport, .pharmacy, .medicines, .other]
            : ExpenseCategory.allCases
    }

    var placeKinds: [SavedPlaceKind] {
        isHousehold
            ? [.grocery, .wellness, .pharmacy, .other]
            : SavedPlaceKind.allCases
    }

    // MARK: - Varianti per i form di modifica
    // Garantiscono che la categoria gia salvata resti selezionabile
    // anche quando non fa parte delle proposte dello spazio.

    func eventCategories(including current: EventCategory?) -> [EventCategory] {
        including(current, in: eventCategories)
    }

    func noteCategories(including current: CareCategory?) -> [CareCategory] {
        including(current, in: noteCategories)
    }

    func expenseCategories(including current: ExpenseCategory?) -> [ExpenseCategory] {
        including(current, in: expenseCategories)
    }

    func placeKinds(including current: SavedPlaceKind?) -> [SavedPlaceKind] {
        including(current, in: placeKinds)
    }

    private func including<Value: Equatable>(_ value: Value?, in list: [Value]) -> [Value] {
        guard let value, !list.contains(value) else { return list }
        return list + [value]
    }
}

extension FiloCuraStore {
    var spaceProfile: SpaceProfile {
        SpaceProfile.profile(for: currentArea.kind)
    }
}
