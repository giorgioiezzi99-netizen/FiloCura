import Foundation

enum MemberRole: String, CaseIterable, Codable {
    case referente = "Referente"
    case familiare = "Familiare"
    case badante = "Assistente"
}

enum CareAreaKind: String, CaseIterable, Identifiable, Codable {
    case primaryCare
    case household
    case careCircle

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .primaryCare: "heart.text.square.fill"
        case .household: "house.fill"
        case .careCircle: "person.2.fill"
        }
    }

    var sortOrder: Int {
        switch self {
        case .primaryCare: 0
        case .household: 1
        case .careCircle: 2
        }
    }
}

enum CareAreaAccessRole: String, CaseIterable, Identifiable, Codable {
    case canManage = "Puo gestire"
    case canView = "Puo vedere"

    var id: String { rawValue }
}

enum AreaMoveDirection {
    case up
    case down
}

struct CareAreaMembership: Identifiable, Codable, Equatable {
    var memberID: UUID
    var accessRole: CareAreaAccessRole
    var invitedAt: Date

    var id: UUID { memberID }
}

struct CareArea: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var kind: CareAreaKind
    var memberships: [CareAreaMembership]
    var isPrivateByDefault: Bool
    var isActive: Bool
    var createdAt: Date

    func hasAccess(for memberID: UUID) -> Bool {
        isActive && memberships.contains { $0.memberID == memberID }
    }

    func accessRole(for memberID: UUID) -> CareAreaAccessRole? {
        memberships.first { $0.memberID == memberID }?.accessRole
    }
}

struct CarePerson: Identifiable, Codable {
    let id: UUID
    var name: String
    var age: Int
    var relationName: String
    var city: String
    var summary: String
    var fiscalCode: String = ""
    var identityDocumentNumber: String = ""
    var disabilityInfo: String = ""
    var parkingPermitInfo: String = ""
}

struct FamilyMember: Identifiable, Codable {
    let id: UUID
    var name: String
    var relation: String
    var role: MemberRole
    var phone: String
    var email: String
    var avatarSeed: String
    var notificationsEnabled: Bool
    var initials: String {
        name.split(separator: " ")
            .prefix(2)
            .compactMap(\.first)
            .map(String.init)
            .joined()
    }
}

enum CareCategory: String, CaseIterable, Identifiable, Codable {
    case salute = "Salute"
    case farmaci = "Farmaci"
    case umore = "Umore"
    case pasti = "Pasti"
    case visita = "Visita"
    case casa = "Casa"
    case altro = "Altro"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .salute: "heart"
        case .farmaci: "pills"
        case .umore: "face.smiling"
        case .pasti: "fork.knife"
        case .visita: "stethoscope"
        case .casa: "house"
        case .altro: "ellipsis"
        }
    }
}

enum EventCategory: String, CaseIterable, Identifiable, Codable {
    case visitaMedica = "Visita medica"
    case esame = "Esame"
    case farmaco = "Farmaco"
    case turnoAssistenza = "Turno assistenza"
    case scadenza = "Scadenza"
    case trasporto = "Trasporto"
    case altro = "Altro"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .visitaMedica: "Visita"
        case .turnoAssistenza: "Assistenza"
        default: rawValue
        }
    }

    var symbol: String {
        switch self {
        case .visitaMedica: "stethoscope"
        case .esame: "doc.text.magnifyingglass"
        case .farmaco: "pills"
        case .turnoAssistenza: "person.2"
        case .scadenza: "calendar.badge.clock"
        case .trasporto: "car"
        case .altro: "ellipsis.circle"
        }
    }
}

enum PrototypeStatus: String, CaseIterable, Codable {
    case pending = "In attesa"
    case completed = "Completato"
    case confirmed = "Confermato"
    case urgent = "Urgente"
    case missed = "Saltato"
}

struct CareEvent: Identifiable, Codable {
    let id: UUID
    var title: String
    var category: EventCategory
    var dateText: String
    var scheduledDate: Date? = nil
    var timeText: String
    var location: String
    var assignedTo: UUID
    var notes: String
    var attachments: [String]
    var status: PrototypeStatus
    var priority: TaskPriority = .medium
}

struct DoctorContact: Identifiable, Codable {
    let id: UUID
    var name: String
    var specialty: String
    var location: String
    var phone: String
    var email: String
    var lastNotes: String
    var symbol: String
    var isFavorite: Bool = false
}

struct ClinicalVisit: Identifiable, Codable {
    let id: UUID
    var doctorID: UUID
    var dateText: String
    var reason: String
    var notes: String
    var diagnosis: String
    var nextSteps: String
    var prescribedMedicines: [String]
    var attachments: [String]
    var relatedExpenseID: UUID?
    var isFavorite: Bool = false
}

enum DoctorDocumentKind: String, CaseIterable, Codable {
    case scan
    case photo
    case pdf
}

enum DocumentTag: String, CaseIterable, Identifiable, Codable {
    case ricetta = "Ricetta"
    case esame = "Esame"
    case farmacia = "Farmacia"
    case documento = "Documento"
    case importante = "Importante"
    case daRinnovare = "Da rinnovare"

    var id: String { rawValue }

    static func ordered(from tags: Set<DocumentTag>) -> [DocumentTag] {
        allCases.filter { tags.contains($0) }
    }

    static func suggested(for text: String, kind: DoctorDocumentKind) -> [DocumentTag] {
        let normalized = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        var tags: Set<DocumentTag> = []

        if normalized.contains("ricetta") || normalized.contains("prescrizione") {
            tags.insert(.ricetta)
        }
        if normalized.contains("referto") ||
            normalized.contains("esame") ||
            normalized.contains("esami") ||
            normalized.contains("analisi") ||
            normalized.contains("sangue") ||
            normalized.contains("laboratorio") {
            tags.insert(.esame)
        }
        if normalized.contains("farmacia") ||
            normalized.contains("scontrino") ||
            normalized.contains("farmaco") ||
            normalized.contains("farmaci") {
            tags.insert(.farmacia)
        }
        if normalized.contains("scadenza") ||
            normalized.contains("rinnovare") ||
            normalized.contains("rinnovo") ||
            normalized.contains("tessera") ||
            normalized.contains("carta") ||
            normalized.contains("contrassegno") {
            tags.insert(.daRinnovare)
        }
        if normalized.contains("urgente") || normalized.contains("importante") {
            tags.insert(.importante)
        }

        if tags.isEmpty || kind == .pdf || kind == .scan {
            tags.insert(.documento)
        }

        return ordered(from: tags)
    }
}

struct DoctorDocument: Identifiable, Codable {
    let id: UUID
    var doctorID: UUID
    var name: String
    var detail: String
    var kind: DoctorDocumentKind
    var fileURL: URL? = nil
    var imageData: Data? = nil
    var isFavorite: Bool = false
    var tags: [DocumentTag] = []

    var hasPreviewContent: Bool {
        fileURL != nil || imageData != nil
    }

    enum CodingKeys: String, CodingKey {
        case id, doctorID, name, detail, kind, fileURL, imageData, isFavorite, tags
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(doctorID, forKey: .doctorID)
        try container.encode(name, forKey: .name)
        try container.encode(detail, forKey: .detail)
        try container.encode(kind, forKey: .kind)
        try container.encodeIfPresent(fileURL, forKey: .fileURL)
        if fileURL == nil {
            try container.encodeIfPresent(imageData, forKey: .imageData)
        }
        try container.encode(isFavorite, forKey: .isFavorite)
        try container.encode(tags, forKey: .tags)
    }
}

enum PersonDocumentKind: String, CaseIterable, Identifiable, Codable {
    case identity = "Documento identita"
    case fiscalCode = "Codice fiscale"
    case disability = "Invalidita"
    case parkingPermit = "Contrassegno"
    case other = "Altro"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .identity: "person.text.rectangle"
        case .fiscalCode: "number"
        case .disability: "figure.roll"
        case .parkingPermit: "parkingsign.circle"
        case .other: "doc.text"
        }
    }
}

struct PersonDocument: Identifiable, Codable {
    let id: UUID
    var name: String
    var detail: String
    var kind: PersonDocumentKind
    var sourceKind: DoctorDocumentKind
    var fileURL: URL? = nil
    var imageData: Data? = nil
    var tags: [DocumentTag] = []
    // Scadenza (contrassegno, esenzioni, assicurazioni...): opzionale,
    // genera promemoria 30 e 7 giorni prima e il giorno stesso.
    var expiryDate: Date? = nil

    var hasPreviewContent: Bool {
        fileURL != nil || imageData != nil
    }

    enum CodingKeys: String, CodingKey {
        case id, name, detail, kind, sourceKind, fileURL, imageData, tags, expiryDate
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(detail, forKey: .detail)
        try container.encode(kind, forKey: .kind)
        try container.encode(sourceKind, forKey: .sourceKind)
        try container.encodeIfPresent(fileURL, forKey: .fileURL)
        if fileURL == nil {
            try container.encodeIfPresent(imageData, forKey: .imageData)
        }
        try container.encode(tags, forKey: .tags)
        try container.encodeIfPresent(expiryDate, forKey: .expiryDate)
    }
}

enum SavedPlaceKind: String, CaseIterable, Identifiable, Codable {
    case pharmacy = "Farmacia"
    case hospital = "Ospedale"
    case grocery = "Spesa"
    case wellness = "Benessere"
    case other = "Altro"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .pharmacy: "cross.case"
        case .hospital: "stethoscope"
        case .grocery: "basket"
        case .wellness: "leaf"
        case .other: "mappin.and.ellipse"
        }
    }
}

struct SavedPlace: Identifiable, Codable {
    let id: UUID
    var name: String
    var kind: SavedPlaceKind
    var address: String
    var notes: String
    var addedBy: UUID
    var isFavorite: Bool
}

enum MedicationDoseStatus: String, CaseIterable, Codable {
    case pending = "Da prendere"
    case taken = "Presa"
    case missed = "Saltata"
}

struct Medication: Identifiable, Codable {
    let id: UUID
    var name: String
    var dosage: String
    var frequency: String
    var timeText: String
    var startDate: String
    var endDate: String
    var prescribingDoctorID: UUID
    var notes: String
    var notifyMembers: [UUID]
    var todayStatus: MedicationDoseStatus
}

/// Registro storico delle dosi: una voce per farmaco e giorno.
/// `todayStatus` sul farmaco resta lo stato "vivo" di oggi; qui si accumula
/// cio che e successo nei giorni passati (aderenza).
struct MedicationDoseLogEntry: Identifiable, Codable, Equatable {
    let id: UUID
    var medicationID: UUID
    var medicationName: String
    var timeText: String
    var dayKey: String
    var status: MedicationDoseStatus
    var recordedAt: Date
}

/// Misura ricorrente (pressione, peso, ...) registrata dalla famiglia.
struct CareMeasurement: Identifiable, Codable, Equatable {
    enum Kind: String, CaseIterable, Codable, Identifiable {
        case pressure = "Pressione"
        case weight = "Peso"
        case glucose = "Glicemia"
        case temperature = "Temperatura"

        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .pressure: "heart.fill"
            case .weight: "scalemass.fill"
            case .glucose: "drop.fill"
            case .temperature: "thermometer.medium"
            }
        }

        var unit: String {
            switch self {
            case .pressure: "mmHg"
            case .weight: "kg"
            case .glucose: "mg/dl"
            case .temperature: "°C"
            }
        }

        var usesSecondaryValue: Bool {
            self == .pressure
        }
    }

    let id: UUID
    var kind: Kind
    var value: Double
    var secondaryValue: Double?
    var recordedAt: Date
    var authorID: UUID
    var note: String

    var displayValue: String {
        let primary = Self.format(value)
        if kind.usesSecondaryValue, let secondaryValue {
            return "\(primary)/\(Self.format(secondaryValue))"
        }
        return primary
    }

    private static func format(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.1f", value)
    }
}

struct MedicationEarlyDoseWarning: Identifiable, Equatable {
    let medicationID: UUID
    let medicationName: String
    let scheduledTimeText: String
    let minutesEarly: Int

    var id: UUID { medicationID }

    var message: String {
        "E programmata alle \(scheduledTimeText). La stai segnando \(earlyText) prima: confermi che e gia stata data?"
    }

    private var earlyText: String {
        let hours = minutesEarly / 60
        let minutes = minutesEarly % 60

        if hours > 0, minutes > 0 {
            return "\(hours) h \(minutes) min"
        }
        if hours > 0 {
            return hours == 1 ? "1 ora" : "\(hours) ore"
        }
        return "\(minutes) min"
    }
}

enum ExpenseCategory: String, CaseIterable, Identifiable, Codable {
    case medicines = "Farmaci"
    case privateVisit = "Visite"
    case exams = "Esami"
    case assistance = "Assistente"
    case transport = "Trasporti"
    case pharmacy = "Farmacia"
    case groceries = "Spesa casa"
    case other = "Altro"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .medicines: "pills"
        case .privateVisit: "stethoscope"
        case .exams: "doc.text.magnifyingglass"
        case .assistance: "person.2"
        case .transport: "car"
        case .pharmacy: "cross.case"
        case .groceries: "basket"
        case .other: "ellipsis.circle"
        }
    }
}

struct Expense: Identifiable, Codable {
    let id: UUID
    var title: String
    var amount: Double
    var category: ExpenseCategory
    var dateText: String
    // Data reale della spesa. Le spese salvate prima di questo campo
    // hanno solo `dateText`: `resolvedDate` fa da ponte.
    var date: Date? = nil
    var paidBy: UUID
    var receiptName: String
    var notes: String
    var splitBetween: [UUID]
    var receiptFileURL: URL? = nil
    var receiptImageData: Data? = nil

    var resolvedDate: Date {
        date ?? FiloDateText.date(from: dateText)
    }

    var hasReceiptPreview: Bool {
        receiptFileURL != nil || receiptImageData != nil
    }

    enum CodingKeys: String, CodingKey {
        case id, title, amount, category, dateText, date, paidBy, receiptName, notes, splitBetween, receiptFileURL, receiptImageData
    }

    // I byte dell'immagine vengono persistiti solo finche la ricevuta non ha
    // un file su disco: una volta migrata, nel JSON resta solo il riferimento.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(amount, forKey: .amount)
        try container.encode(category, forKey: .category)
        try container.encode(dateText, forKey: .dateText)
        try container.encodeIfPresent(date, forKey: .date)
        try container.encode(paidBy, forKey: .paidBy)
        try container.encode(receiptName, forKey: .receiptName)
        try container.encode(notes, forKey: .notes)
        try container.encode(splitBetween, forKey: .splitBetween)
        try container.encodeIfPresent(receiptFileURL, forKey: .receiptFileURL)
        if receiptFileURL == nil {
            try container.encodeIfPresent(receiptImageData, forKey: .receiptImageData)
        }
    }
}

struct Reimbursement: Identifiable, Codable {
    let id: UUID
    var debtor: UUID
    var creditor: UUID
    var amount: Double
    var note: String
    var isPaid: Bool = false
    var sourceExpenseID: UUID? = nil
}

enum TaskPriority: String, CaseIterable, Codable {
    case low = "Bassa"
    case medium = "Media"
    case high = "Alta"
}

enum TaskStatus: String, CaseIterable, Codable {
    case open = "Aperto"
    case inProgress = "In corso"
    case done = "Completato"
}

struct CareTask: Identifiable, Codable {
    let id: UUID
    var title: String
    var dueText: String
    var dueDate: Date?
    var assignedTo: UUID
    var priority: TaskPriority
    var status: TaskStatus
    var comments: [String]
    var relatedCategory: CareCategory
}

struct CareNote: Identifiable, Codable {
    let id: UUID
    var authorID: UUID
    var dateText: String
    // Momento reale di creazione: le note storiche hanno solo `dateText`
    // (spesso il letterale "Ora", congelato per sempre).
    var createdAt: Date? = nil
    var message: String
    var category: CareCategory
    var attachmentName: String?
    var attachmentFileURL: URL? = nil
    var attachmentImageData: Data? = nil
    var relatedTaskID: UUID?

    var displayDateText: String {
        guard let createdAt else { return dateText }
        return FiloDateText.dateTimeString(from: createdAt)
    }

    var hasAttachmentPreview: Bool {
        attachmentFileURL != nil || attachmentImageData != nil
    }

    enum CodingKeys: String, CodingKey {
        case id, authorID, dateText, createdAt, message, category, attachmentName, attachmentFileURL, attachmentImageData, relatedTaskID
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(authorID, forKey: .authorID)
        try container.encode(dateText, forKey: .dateText)
        try container.encodeIfPresent(createdAt, forKey: .createdAt)
        try container.encode(message, forKey: .message)
        try container.encode(category, forKey: .category)
        try container.encodeIfPresent(attachmentName, forKey: .attachmentName)
        try container.encodeIfPresent(attachmentFileURL, forKey: .attachmentFileURL)
        if attachmentFileURL == nil {
            try container.encodeIfPresent(attachmentImageData, forKey: .attachmentImageData)
        }
        try container.encodeIfPresent(relatedTaskID, forKey: .relatedTaskID)
    }
}

enum NotificationKind: String, CaseIterable, Codable {
    case appointment = "Appuntamento"
    case medication = "Farmaco"
    case task = "Compito"
    case doctorNote = "Nota medica"
    case expense = "Spesa"

    var symbol: String {
        switch self {
        case .appointment: "calendar"
        case .medication: "pills"
        case .task: "checklist"
        case .doctorNote: "doc.text"
        case .expense: "eurosign.circle"
        }
    }
}

struct NotificationItem: Identifiable, Codable {
    let id: UUID
    var kind: NotificationKind
    var title: String
    var detail: String
    var timeText: String
    var isRead: Bool
    var relatedItemID: UUID? = nil
}

enum QuickAction: String, CaseIterable, Identifiable, Codable {
    case appointment = "Visita"
    case expense = "Spesa"
    case note = "Nota"
    case task = "Compito"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .appointment: "calendar.badge.plus"
        case .expense: "eurosign.circle"
        case .note: "note.text.badge.plus"
        case .task: "checkmark.square"
        }
    }
}

enum AppTab: String, CaseIterable, Identifiable, Codable {
    case today = "Oggi"
    case agenda = "Agenda"
    case folder = "Fascicolo"
    case medications = "Farmaci"
    case expenses = "Spese"
    case tasks = "Compiti"
    case diary = "Bacheca"
    case members = "Membri"
    case more = "Altro"

    var id: String { rawValue }

    static var initialLaunchTab: AppTab {
        let arguments = ProcessInfo.processInfo.arguments
        guard let keyIndex = arguments.firstIndex(of: "-uiTestingTab") else { return .today }
        let valueIndex = arguments.index(after: keyIndex)
        guard arguments.indices.contains(valueIndex) else { return .today }
        return AppTab(rawValue: arguments[valueIndex]) ?? .today
    }

    var symbol: String {
        switch self {
        case .today: "house.fill"
        case .agenda: "calendar"
        case .folder: "folder.fill"
        case .medications: "pills.fill"
        case .expenses: "wallet.pass.fill"
        case .tasks: "checklist"
        case .diary: "rectangle.stack.fill"
        case .members: "person.2.fill"
        case .more: "square.grid.2x2.fill"
        }
    }
}

extension Double {
    var euro: String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.numberStyle = .currency
        formatter.maximumFractionDigits = truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2
        return formatter.string(from: NSNumber(value: self)) ?? "€\(self)"
    }
}
