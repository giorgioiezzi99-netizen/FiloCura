import Combine
import Foundation

struct FiloCuraStoreSnapshot: Codable {
    var schemaVersion = 1
    var person: CarePerson
    var members: [FamilyMember]
    var events: [CareEvent]
    var doctors: [DoctorContact]
    var visits: [ClinicalVisit]
    var medications: [Medication]
    var expenses: [Expense]
    var reimbursements: [Reimbursement]
    var tasks: [CareTask]
    var notes: [CareNote]
    var notifications: [NotificationItem]
    var doctorDocuments: [DoctorDocument]
    var places: [SavedPlace]
    var personDocuments: [PersonDocument]

    init(store: FiloCuraStore) {
        person = store.person
        members = store.members
        events = store.events
        doctors = store.doctors
        visits = store.visits
        medications = store.medications
        expenses = store.expenses
        reimbursements = store.reimbursements
        tasks = store.tasks
        notes = store.notes
        notifications = store.notifications
        doctorDocuments = store.doctorDocuments
        places = store.places
        personDocuments = store.personDocuments
    }
}

enum FiloCuraPersistence {
    private static let fileName = "filocura-store.json"

    static var fileURL: URL {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return baseURL.appendingPathComponent("FiloCura", isDirectory: true).appendingPathComponent(fileName)
    }

    static func load() -> FiloCuraStoreSnapshot? {
        let url = fileURL
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }

        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(FiloCuraStoreSnapshot.self, from: data)
        } catch {
            return nil
        }
    }

    static func save(_ snapshot: FiloCuraStoreSnapshot) {
        do {
            let directoryURL = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(snapshot)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            #if DEBUG
            print("FiloCura persistence save failed: \(error)")
            #endif
        }
    }

    static func update(_ mutate: (inout FiloCuraStoreSnapshot) -> Void) {
        guard var snapshot = load() else { return }
        mutate(&snapshot)
        save(snapshot)
    }
}

final class FiloCuraStore: ObservableObject {
    @Published var person: CarePerson { didSet { persistIfReady() } }
    @Published var members: [FamilyMember] { didSet { persistIfReady() } }
    @Published var events: [CareEvent] { didSet { persistIfReady() } }
    @Published var doctors: [DoctorContact] { didSet { persistIfReady() } }
    @Published var visits: [ClinicalVisit] { didSet { persistIfReady() } }
    @Published var medications: [Medication] { didSet { persistIfReady() } }
    @Published var expenses: [Expense] { didSet { persistIfReady() } }
    @Published var reimbursements: [Reimbursement] { didSet { persistIfReady() } }
    @Published var tasks: [CareTask] { didSet { persistIfReady() } }
    @Published var notes: [CareNote] { didSet { persistIfReady() } }
    @Published var notifications: [NotificationItem] { didSet { persistIfReady() } }
    @Published var doctorDocuments: [DoctorDocument] { didSet { persistIfReady() } }
    @Published var places: [SavedPlace] { didSet { persistIfReady() } }
    @Published var personDocuments: [PersonDocument] { didSet { persistIfReady() } }

    private var autosaves: Bool
    private var isReadyToPersist = false

    init(seed: FiloCuraSeed = .sample, shouldLoadPersisted: Bool = false, autosaves: Bool = false) {
        self.autosaves = autosaves

        if shouldLoadPersisted, let snapshot = FiloCuraPersistence.load() {
            person = snapshot.person
            members = snapshot.members
            events = snapshot.events
            doctors = snapshot.doctors
            visits = snapshot.visits
            medications = snapshot.medications
            expenses = snapshot.expenses
            reimbursements = snapshot.reimbursements
            tasks = snapshot.tasks
            notes = snapshot.notes
            notifications = snapshot.notifications
            doctorDocuments = snapshot.doctorDocuments
            places = snapshot.places
            personDocuments = snapshot.personDocuments
        } else {
            person = seed.person
            members = seed.members
            events = seed.events
            doctors = seed.doctors
            visits = seed.visits
            medications = seed.medications
            expenses = seed.expenses
            reimbursements = seed.reimbursements
            tasks = seed.tasks
            notes = seed.notes
            notifications = seed.notifications
            doctorDocuments = []
            places = seed.places
            personDocuments = seed.personDocuments
        }

        isReadyToPersist = true
        if autosaves {
            persistNow()
        }
    }

    func reset(to seed: FiloCuraSeed) {
        isReadyToPersist = false
        apply(seed: seed)
        isReadyToPersist = true
        persistIfReady()
    }

    func enablePersistence() {
        autosaves = true
        isReadyToPersist = true
        persistNow()
    }

    func refreshForCurrentDay(now: Date = Date(), defaults: UserDefaults = .standard) {
        let todayKey = Self.dayKey(for: now)
        let defaultsKey = "filocura.lastMedicationStatusDay"
        let lastKey = defaults.string(forKey: defaultsKey)
        defer { defaults.set(todayKey, forKey: defaultsKey) }

        guard let lastKey, lastKey != todayKey else { return }

        for index in medications.indices {
            medications[index].todayStatus = .pending
        }
    }

    private func apply(seed: FiloCuraSeed) {
        person = seed.person
        members = seed.members
        events = seed.events
        doctors = seed.doctors
        visits = seed.visits
        medications = seed.medications
        expenses = seed.expenses
        reimbursements = seed.reimbursements
        tasks = seed.tasks
        notes = seed.notes
        notifications = seed.notifications
        doctorDocuments = []
        places = seed.places
        personDocuments = seed.personDocuments
    }

    private func persistIfReady() {
        guard isReadyToPersist, autosaves else { return }
        persistNow()
    }

    private func persistNow() {
        FiloCuraPersistence.save(FiloCuraStoreSnapshot(store: self))
        syncWidgetSnapshot()
    }

    private static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return [
            components.year,
            components.month,
            components.day
        ]
        .compactMap { $0 }
        .map(String.init)
        .joined(separator: "-")
    }

    var unreadNotificationCount: Int {
        notifications.filter { !$0.isRead }.count
    }

    var todayMedications: [Medication] {
        medications.sorted { $0.timeText < $1.timeText }
    }

    var openTasks: [CareTask] {
        tasks.filter { $0.status != .done }
    }

    var monthlyTotal: Double {
        expenses.reduce(0) { $0 + $1.amount }
    }

    var pendingReimbursementTotal: Double {
        reimbursements.filter { !$0.isPaid }.reduce(0) { $0 + $1.amount }
    }

    func memberName(for id: UUID) -> String {
        members.first(where: { $0.id == id })?.name ?? "Famiglia"
    }

    func memberInitials(for id: UUID) -> String {
        members.first(where: { $0.id == id })?.initials ?? "FC"
    }

    func doctorName(for id: UUID) -> String {
        doctors.first(where: { $0.id == id })?.name ?? "Medico"
    }

    func updatePerson(name: String, ageText: String, relationName: String, city: String, summary: String, fiscalCode: String, identityDocumentNumber: String, disabilityInfo: String, parkingPermitInfo: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAge = ageText.trimmingCharacters(in: .whitespacesAndNewlines)

        person.name = trimmedName.isEmpty ? person.name : trimmedName
        person.age = Int(trimmedAge) ?? person.age
        person.relationName = relationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? person.relationName : relationName.trimmingCharacters(in: .whitespacesAndNewlines)
        person.city = city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? person.city : city.trimmingCharacters(in: .whitespacesAndNewlines)
        person.summary = summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? person.summary : summary.trimmingCharacters(in: .whitespacesAndNewlines)
        person.fiscalCode = fiscalCode.trimmingCharacters(in: .whitespacesAndNewlines)
        person.identityDocumentNumber = identityDocumentNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        person.disabilityInfo = disabilityInfo.trimmingCharacters(in: .whitespacesAndNewlines)
        person.parkingPermitInfo = parkingPermitInfo.trimmingCharacters(in: .whitespacesAndNewlines)

        addActivity(author: FiloCuraSeed.annaID, message: "Profilo assistito aggiornato: \(person.name).", category: .casa, attachmentName: nil)
    }

    func addPersonDocument(name: String, detail: String, kind: PersonDocumentKind, sourceKind: DoctorDocumentKind, fileURL: URL? = nil, imageData: Data? = nil, tags: [DocumentTag] = []) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let document = PersonDocument(
            id: UUID(),
            name: trimmedName.isEmpty ? kind.rawValue : trimmedName,
            detail: trimmedDetail.isEmpty ? "Documento personale caricato nel profilo." : trimmedDetail,
            kind: kind,
            sourceKind: sourceKind,
            fileURL: fileURL,
            imageData: imageData,
            tags: tags
        )

        personDocuments.insert(document, at: 0)
        addActivity(author: FiloCuraSeed.annaID, message: "Documento personale caricato: \(document.name).", category: .casa, attachmentName: document.name)
    }

    func updatePersonDocument(documentID: UUID, name: String, detail: String, kind: PersonDocumentKind, tags: [DocumentTag]? = nil) {
        guard let index = personDocuments.firstIndex(where: { $0.id == documentID }) else { return }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        personDocuments[index].name = trimmedName.isEmpty ? personDocuments[index].name : trimmedName
        personDocuments[index].detail = trimmedDetail.isEmpty ? personDocuments[index].detail : trimmedDetail
        personDocuments[index].kind = kind
        if let tags {
            personDocuments[index].tags = tags
        }
        addActivity(author: FiloCuraSeed.annaID, message: "Documento personale aggiornato: \(personDocuments[index].name).", category: .casa, attachmentName: personDocuments[index].name)
    }

    func deletePersonDocument(_ document: PersonDocument) {
        guard personDocuments.contains(where: { $0.id == document.id }) else { return }
        personDocuments.removeAll { $0.id == document.id }
        addActivity(author: FiloCuraSeed.annaID, message: "Documento personale eliminato: \(document.name).", category: .casa, attachmentName: nil)
    }

    func addDoctor(name: String, specialty: String, location: String, phone: String, email: String, notes: String, symbol: String = "stethoscope") {
        let doctor = DoctorContact(
            id: UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Nuovo medico" : name.trimmingCharacters(in: .whitespacesAndNewlines),
            specialty: specialty.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Specialita da completare" : specialty.trimmingCharacters(in: .whitespacesAndNewlines),
            location: location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Indirizzo da completare" : location.trimmingCharacters(in: .whitespacesAndNewlines),
            phone: phone.trimmingCharacters(in: .whitespacesAndNewlines),
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            lastNotes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Nessuna nota salvata." : notes.trimmingCharacters(in: .whitespacesAndNewlines),
            symbol: symbol
        )

        doctors.insert(doctor, at: 0)
        addActivity(author: FiloCuraSeed.annaID, message: "Nuovo contatto medico aggiunto: \(doctor.name).", category: .visita, attachmentName: nil)
    }

    func updateDoctor(doctorID: UUID, name: String, specialty: String, location: String, phone: String, email: String, notes: String, symbol: String) {
        guard let index = doctors.firstIndex(where: { $0.id == doctorID }) else { return }

        doctors[index].name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? doctors[index].name : name.trimmingCharacters(in: .whitespacesAndNewlines)
        doctors[index].specialty = specialty.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? doctors[index].specialty : specialty.trimmingCharacters(in: .whitespacesAndNewlines)
        doctors[index].location = location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? doctors[index].location : location.trimmingCharacters(in: .whitespacesAndNewlines)
        doctors[index].phone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        doctors[index].email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        doctors[index].lastNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? doctors[index].lastNotes : notes.trimmingCharacters(in: .whitespacesAndNewlines)
        doctors[index].symbol = symbol

        addActivity(author: FiloCuraSeed.annaID, message: "Scheda medico aggiornata: \(doctors[index].name).", category: .visita, attachmentName: nil)
    }

    func deleteDoctor(_ doctor: DoctorContact) {
        guard doctors.contains(where: { $0.id == doctor.id }) else { return }
        doctors.removeAll { $0.id == doctor.id }
        visits.removeAll { $0.doctorID == doctor.id }
        doctorDocuments.removeAll { $0.doctorID == doctor.id }
        addActivity(author: FiloCuraSeed.annaID, message: "Contatto rimosso dal fascicolo: \(doctor.name).", category: .visita, attachmentName: nil)
    }

    func addMember(name: String, relation: String, role: MemberRole, phone: String, email: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedRelation = relation.trimmingCharacters(in: .whitespacesAndNewlines)
        let newMember = FamilyMember(
            id: UUID(),
            name: trimmedName.isEmpty ? "Nuovo familiare" : trimmedName,
            relation: trimmedRelation.isEmpty ? role.rawValue : trimmedRelation,
            role: role,
            phone: phone.trimmingCharacters(in: .whitespacesAndNewlines),
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            avatarSeed: "family",
            notificationsEnabled: true
        )
        if let assistantIndex = members.firstIndex(where: { $0.role == .badante }), role != .badante {
            members.insert(newMember, at: assistantIndex)
        } else {
            members.append(newMember)
        }
        notifications.insert(
            NotificationItem(
                id: UUID(),
                kind: .task,
                title: "Nuovo membro invitato",
                detail: "\(newMember.name) e stato aggiunto alla cerchia di cura.",
                timeText: "Ora",
                isRead: false
            ),
            at: 0
        )
    }

    func updateMember(memberID: UUID, name: String, relation: String, role: MemberRole, phone: String, email: String) {
        guard let index = members.firstIndex(where: { $0.id == memberID }) else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedRelation = relation.trimmingCharacters(in: .whitespacesAndNewlines)
        members[index].name = trimmedName.isEmpty ? members[index].name : trimmedName
        members[index].relation = trimmedRelation.isEmpty ? role.rawValue : trimmedRelation
        members[index].role = role
        members[index].phone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        members[index].email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        addActivity(author: members[index].id, message: "Contatto aggiornato: \(members[index].name).", category: .casa, attachmentName: nil)
    }

    func deleteMember(_ member: FamilyMember) {
        guard members.count > 1, members.contains(where: { $0.id == member.id }) else { return }
        members.removeAll { $0.id == member.id }
        for index in medications.indices {
            medications[index].notifyMembers.removeAll { $0 == member.id }
        }
        addActivity(author: members.first?.id ?? FiloCuraSeed.annaID, message: "Membro rimosso dalla cerchia: \(member.name).", category: .casa, attachmentName: nil)
    }

    func toggleMedication(_ medication: Medication) {
        guard let index = medications.firstIndex(where: { $0.id == medication.id }) else { return }
        switch medications[index].todayStatus {
        case .pending:
            setMedicationStatus(medicationID: medication.id, status: .taken)
        case .taken:
            setMedicationStatus(medicationID: medication.id, status: .pending)
        case .missed:
            setMedicationStatus(medicationID: medication.id, status: .taken)
        }
    }

    func earlyDoseWarning(for medication: Medication, now: Date = Date()) -> MedicationEarlyDoseWarning? {
        guard medication.todayStatus != .taken,
              let scheduledDate = Self.medicationScheduledDate(from: medication.timeText, on: now) else {
            return nil
        }

        let secondsEarly = scheduledDate.timeIntervalSince(now)
        guard secondsEarly >= Self.earlyDoseConfirmationThreshold else { return nil }

        return MedicationEarlyDoseWarning(
            medicationID: medication.id,
            medicationName: medication.name,
            scheduledTimeText: medication.timeText,
            minutesEarly: max(Int(secondsEarly / 60), 1)
        )
    }

    func setMedicationStatus(medicationID: UUID, status: MedicationDoseStatus) {
        guard let index = medications.firstIndex(where: { $0.id == medicationID }),
              medications[index].todayStatus != status else { return }

        medications[index].todayStatus = status
        if status == .taken {
            addActivity(
                author: FiloCuraSeed.annaID,
                message: "\(medications[index].name) segnata come presa.",
                category: .farmaci,
                attachmentName: nil
            )
        }
    }

    func markTaskDone(_ task: CareTask) {
        markTaskDone(taskID: task.id)
    }

    func markTaskDone(taskID: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }),
              tasks[index].status != .done else { return }

        tasks[index].status = .done
        addActivity(
            author: tasks[index].assignedTo,
            message: "Compito completato: \(tasks[index].title).",
            category: tasks[index].relatedCategory,
            attachmentName: nil
        )
    }

    func addTaskComment(_ task: CareTask, comment: String, author: UUID = FiloCuraSeed.annaID) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        let trimmed = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        tasks[index].comments.append(trimmed)
        addActivity(
            author: author,
            message: "Commento su compito: \(trimmed)",
            category: tasks[index].relatedCategory,
            attachmentName: nil,
            relatedTaskID: task.id
        )
    }

    func addQuickTask(title: String, assignee: UUID, dueText: String, dueDate: Date? = nil, relatedCategory: CareCategory = .casa, priority: TaskPriority) {
        let newTask = CareTask(
            id: UUID(),
            title: title,
            dueText: dueText,
            dueDate: dueDate,
            assignedTo: assignee,
            priority: priority,
            status: .open,
            comments: ["Creato dal prototipo"],
            relatedCategory: relatedCategory
        )
        tasks.insert(newTask, at: 0)
        addActivity(author: assignee, message: "Nuovo compito: \(title).", category: relatedCategory, attachmentName: nil, relatedTaskID: newTask.id)
        notifications.insert(
            NotificationItem(
                id: UUID(),
                kind: .task,
                title: "Nuovo compito assegnato",
                detail: "\(memberName(for: assignee)) deve occuparsi di: \(title)",
                timeText: "Ora",
                isRead: false,
                relatedItemID: newTask.id
            ),
            at: 0
        )
    }

    func updateCareTask(taskID: UUID, title: String, dueText: String, dueDate: Date? = nil, assignedTo: UUID, priority: TaskPriority, status: TaskStatus, relatedCategory: CareCategory) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }

        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDue = dueText.trimmingCharacters(in: .whitespacesAndNewlines)
        tasks[index].title = trimmedTitle.isEmpty ? tasks[index].title : trimmedTitle
        tasks[index].dueText = trimmedDue.isEmpty ? tasks[index].dueText : trimmedDue
        if let dueDate {
            tasks[index].dueDate = dueDate
        }
        tasks[index].assignedTo = assignedTo
        tasks[index].priority = priority
        tasks[index].status = status
        tasks[index].relatedCategory = relatedCategory

        addActivity(author: assignedTo, message: "Compito aggiornato: \(tasks[index].title).", category: relatedCategory, attachmentName: nil, relatedTaskID: taskID)
    }

    func deleteCareTask(_ task: CareTask) {
        guard tasks.contains(where: { $0.id == task.id }) else { return }
        tasks.removeAll { $0.id == task.id }
        addActivity(author: task.assignedTo, message: "Compito eliminato: \(task.title).", category: task.relatedCategory, attachmentName: nil)
    }

    func addQuickNote(message: String, category: CareCategory, attachmentName: String? = nil, attachmentFileURL: URL? = nil, attachmentImageData: Data? = nil) {
        addActivity(
            author: FiloCuraSeed.annaID,
            message: message,
            category: category,
            attachmentName: attachmentName,
            attachmentFileURL: attachmentFileURL,
            attachmentImageData: attachmentImageData
        )
        notifications.insert(
            NotificationItem(
                id: UUID(),
                kind: .doctorNote,
                title: "Nuovo aggiornamento",
                detail: message,
                timeText: "Ora",
                isRead: false
            ),
            at: 0
        )
    }

    func updateCareNote(noteID: UUID, message: String, category: CareCategory, attachmentName: String?) {
        guard let index = notes.firstIndex(where: { $0.id == noteID }) else { return }

        let trimmedMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAttachment = attachmentName?.trimmingCharacters(in: .whitespacesAndNewlines)
        notes[index].message = trimmedMessage.isEmpty ? notes[index].message : trimmedMessage
        notes[index].category = category
        notes[index].attachmentName = trimmedAttachment?.isEmpty == false ? trimmedAttachment : nil
        if notes[index].attachmentName == nil {
            notes[index].attachmentFileURL = nil
            notes[index].attachmentImageData = nil
        }
    }

    func deleteCareNote(_ note: CareNote) {
        notes.removeAll { $0.id == note.id }
    }

    func addQuickExpense(
        title: String,
        amount: Double,
        paidBy: UUID,
        category: ExpenseCategory = .pharmacy,
        dateText: String = "Oggi",
        receiptName: String = "scontrino-farmacia.jpg",
        notes: String = "Caricata dalla famiglia.",
        splitBetween: [UUID]? = nil,
        receiptFileURL: URL? = nil,
        receiptImageData: Data? = nil
    ) {
        let expenseID = UUID()
        let resolvedSplit = resolvedExpenseSplit(splitBetween, paidBy: paidBy)
        let expense = Expense(
            id: expenseID,
            title: title,
            amount: amount,
            category: category,
            dateText: dateText,
            paidBy: paidBy,
            receiptName: receiptName,
            notes: notes,
            splitBetween: resolvedSplit,
            receiptFileURL: receiptFileURL,
            receiptImageData: receiptImageData
        )
        expenses.insert(expense, at: 0)
        rebuildReimbursements(for: expense)
        addActivity(
            author: paidBy,
            message: "Nuova spesa caricata: \(title), \(amount.euro).",
            category: .casa,
            attachmentName: expense.receiptName,
            attachmentFileURL: receiptFileURL,
            attachmentImageData: receiptImageData
        )
        notifications.insert(
            NotificationItem(
                id: UUID(),
                kind: .expense,
                title: "Spesa da verificare",
                detail: "\(memberName(for: paidBy)) ha aggiunto \(amount.euro)",
                timeText: "Ora",
                isRead: false,
                relatedItemID: expenseID
            ),
            at: 0
        )
    }

    func updateExpense(
        expenseID: UUID,
        title: String,
        amount: Double,
        paidBy: UUID,
        category: ExpenseCategory,
        dateText: String,
        receiptName: String,
        notes: String,
        splitBetween: [UUID],
        receiptFileURL: URL? = nil,
        receiptImageData: Data? = nil,
        updateReceiptAttachment: Bool = false
    ) {
        guard let index = expenses.firstIndex(where: { $0.id == expenseID }) else { return }

        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDate = dateText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedReceipt = receiptName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        expenses[index].title = trimmedTitle.isEmpty ? expenses[index].title : trimmedTitle
        expenses[index].amount = max(0, amount)
        expenses[index].paidBy = paidBy
        expenses[index].category = category
        expenses[index].dateText = trimmedDate.isEmpty ? "Oggi" : trimmedDate
        expenses[index].receiptName = trimmedReceipt.isEmpty ? "Ricevuta spesa" : trimmedReceipt
        expenses[index].notes = trimmedNotes.isEmpty ? "Spesa aggiornata dalla famiglia." : trimmedNotes
        expenses[index].splitBetween = resolvedExpenseSplit(splitBetween, paidBy: paidBy)
        if updateReceiptAttachment {
            expenses[index].receiptFileURL = receiptFileURL
            expenses[index].receiptImageData = receiptImageData
        }
        rebuildReimbursements(for: expenses[index])

        addActivity(
            author: paidBy,
            message: "Spesa aggiornata: \(expenses[index].title), \(expenses[index].amount.euro).",
            category: .casa,
            attachmentName: expenses[index].receiptName,
            attachmentFileURL: expenses[index].receiptFileURL,
            attachmentImageData: expenses[index].receiptImageData
        )
    }

    func deleteExpense(_ expense: Expense) {
        guard expenses.contains(where: { $0.id == expense.id }) else { return }
        expenses.removeAll { $0.id == expense.id }
        reimbursements.removeAll { $0.sourceExpenseID == expense.id }
        addActivity(author: expense.paidBy, message: "Spesa eliminata: \(expense.title).", category: .casa, attachmentName: nil)
    }

    private func resolvedExpenseSplit(_ splitBetween: [UUID]?, paidBy: UUID) -> [UUID] {
        let rawIDs = splitBetween?.isEmpty == false ? splitBetween ?? [] : [paidBy]
        var seen: Set<UUID> = []
        let uniqueIDs = rawIDs.filter { seen.insert($0).inserted }
        return uniqueIDs.contains(paidBy) ? uniqueIDs : [paidBy] + uniqueIDs
    }

    private func rebuildReimbursements(for expense: Expense) {
        reimbursements.removeAll { $0.sourceExpenseID == expense.id }
        let participants = resolvedExpenseSplit(expense.splitBetween, paidBy: expense.paidBy)
        guard participants.count > 1, expense.amount > 0 else { return }

        let share = expense.amount / Double(participants.count)
        let generated = participants
            .filter { $0 != expense.paidBy }
            .map { participantID in
                Reimbursement(
                    id: UUID(),
                    debtor: participantID,
                    creditor: expense.paidBy,
                    amount: share,
                    note: "Quota \(expense.title)",
                    isPaid: false,
                    sourceExpenseID: expense.id
                )
            }
        reimbursements.insert(contentsOf: generated, at: 0)
    }

    func toggleReimbursementPaid(_ reimbursement: Reimbursement) {
        guard let index = reimbursements.firstIndex(where: { $0.id == reimbursement.id }) else { return }
        reimbursements[index].isPaid.toggle()

        if reimbursements[index].isPaid {
            addActivity(
                author: reimbursements[index].debtor,
                message: "Rimborso saldato: \(reimbursements[index].amount.euro) a \(memberName(for: reimbursements[index].creditor)).",
                category: .casa,
                attachmentName: nil
            )
        }
    }

    func addQuickAppointment(title: String, date: Date, location: String, assignedTo: UUID, priority: TaskPriority) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)
        addCalendarEvent(
            title: trimmedTitle.isEmpty ? "Nuovo evento" : trimmedTitle,
            category: .visitaMedica,
            dateText: AgendaCalendar.eventDateText(for: date),
            scheduledDate: date,
            timeText: AgendaCalendar.timeText(for: date),
            location: trimmedLocation,
            assignedTo: assignedTo,
            notes: "",
            attachments: [],
            priority: priority
        )
    }

    func addMedication(name: String, dosage: String, frequency: String, timeText: String, prescribingDoctorID: UUID, notes: String) {
        addMedication(
            name: name,
            dosage: dosage,
            frequency: frequency,
            timeTexts: [timeText],
            startDate: "Oggi",
            endDate: "Da confermare",
            prescribingDoctorID: prescribingDoctorID,
            notes: notes
        )
    }

    func addMedication(name: String, dosage: String, frequency: String, timeTexts: [String], startDate: String, endDate: String, prescribingDoctorID: UUID, notes: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedTimes = timeTexts
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let fallbackTimes = normalizedTimes.isEmpty ? ["08:00"] : normalizedTimes
        let medicationName = trimmedName.isEmpty ? "Nuova terapia" : trimmedName
        let medicationDosage = dosage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Dosaggio da completare" : dosage.trimmingCharacters(in: .whitespacesAndNewlines)
        let medicationFrequency = frequency.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Ogni giorno" : frequency.trimmingCharacters(in: .whitespacesAndNewlines)
        let medicationStart = startDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Oggi" : startDate.trimmingCharacters(in: .whitespacesAndNewlines)
        let medicationEnd = endDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Continuativa" : endDate.trimmingCharacters(in: .whitespacesAndNewlines)
        let medicationNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Terapia aggiunta dalla famiglia." : notes.trimmingCharacters(in: .whitespacesAndNewlines)

        let newMedications = fallbackTimes.map { timeText in
            Medication(
                id: UUID(),
                name: medicationName,
                dosage: medicationDosage,
                frequency: medicationFrequency,
                timeText: timeText,
                startDate: medicationStart,
                endDate: medicationEnd,
                prescribingDoctorID: prescribingDoctorID,
                notes: medicationNotes,
                notifyMembers: members.filter(\.notificationsEnabled).map(\.id),
                todayStatus: .pending
            )
        }

        medications.insert(contentsOf: newMedications.reversed(), at: 0)
        let doseText = fallbackTimes.count == 1 ? fallbackTimes[0] : fallbackTimes.joined(separator: ", ")
        addActivity(author: FiloCuraSeed.annaID, message: "Nuova terapia aggiunta: \(medicationName) alle \(doseText).", category: .farmaci, attachmentName: nil)
        notifications.insert(
            NotificationItem(
                id: UUID(),
                kind: .medication,
                title: "Nuova terapia",
                detail: "\(medicationName) alle \(doseText)",
                timeText: "Ora",
                isRead: false,
                relatedItemID: newMedications.first?.id
            ),
            at: 0
        )
    }

    func updateMedication(medicationID: UUID, name: String, dosage: String, frequency: String, timeText: String, startDate: String, endDate: String, prescribingDoctorID: UUID, notes: String) {
        guard let index = medications.firstIndex(where: { $0.id == medicationID }) else { return }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDosage = dosage.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedFrequency = frequency.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTime = timeText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedStart = startDate.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEnd = endDate.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        medications[index].name = trimmedName.isEmpty ? medications[index].name : trimmedName
        medications[index].dosage = trimmedDosage.isEmpty ? medications[index].dosage : trimmedDosage
        medications[index].frequency = trimmedFrequency.isEmpty ? medications[index].frequency : trimmedFrequency
        medications[index].timeText = trimmedTime.isEmpty ? medications[index].timeText : trimmedTime
        medications[index].startDate = trimmedStart.isEmpty ? medications[index].startDate : trimmedStart
        medications[index].endDate = trimmedEnd.isEmpty ? medications[index].endDate : trimmedEnd
        medications[index].prescribingDoctorID = prescribingDoctorID
        medications[index].notes = trimmedNotes.isEmpty ? medications[index].notes : trimmedNotes

        addActivity(author: FiloCuraSeed.annaID, message: "Terapia aggiornata: \(medications[index].name).", category: .farmaci, attachmentName: nil)
    }

    func deleteMedication(_ medication: Medication) {
        guard medications.contains(where: { $0.id == medication.id }) else { return }
        medications.removeAll { $0.id == medication.id }
        addActivity(author: FiloCuraSeed.annaID, message: "Terapia rimossa: \(medication.name).", category: .farmaci, attachmentName: nil)
    }

    func addCalendarEvent(
        title: String,
        category: EventCategory,
        dateText: String,
        scheduledDate: Date? = nil,
        timeText: String,
        location: String,
        assignedTo: UUID,
        notes: String,
        attachments: [String],
        priority: TaskPriority = .medium
    ) {
        let event = CareEvent(
            id: UUID(),
            title: title,
            category: category,
            dateText: dateText,
            scheduledDate: scheduledDate,
            timeText: timeText,
            location: location,
            assignedTo: assignedTo,
            notes: notes,
            attachments: attachments,
            status: .pending,
            priority: priority
        )
        events.insert(event, at: 0)
        addActivity(author: assignedTo, message: "Aggiunta visita in agenda: \(title).", category: .visita, attachmentName: nil)
    }

    func updateCalendarEventPriority(_ event: CareEvent, priority: TaskPriority) {
        guard let index = events.firstIndex(where: { $0.id == event.id }) else { return }
        events[index].priority = priority
        addActivity(author: events[index].assignedTo, message: "Priorita aggiornata per \(events[index].title): \(priority.rawValue).", category: .casa, attachmentName: nil)
    }

    func markCalendarEventCompleted(_ event: CareEvent) {
        guard let index = events.firstIndex(where: { $0.id == event.id }),
              events[index].status != .completed else { return }

        events[index].status = .completed
        addActivity(author: events[index].assignedTo, message: "Evento completato: \(events[index].title).", category: .visita, attachmentName: nil)
    }

    func updateCalendarEvent(
        eventID: UUID,
        title: String,
        category: EventCategory,
        dateText: String,
        scheduledDate: Date?,
        timeText: String,
        location: String,
        assignedTo: UUID,
        notes: String,
        attachments: [String],
        priority: TaskPriority
    ) {
        guard let index = events.firstIndex(where: { $0.id == eventID }) else { return }

        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDate = dateText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTime = timeText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        events[index].title = trimmedTitle.isEmpty ? events[index].title : trimmedTitle
        events[index].category = category
        events[index].dateText = trimmedDate.isEmpty ? events[index].dateText : trimmedDate
        events[index].scheduledDate = scheduledDate
        events[index].timeText = trimmedTime.isEmpty ? events[index].timeText : trimmedTime
        events[index].location = trimmedLocation.isEmpty ? events[index].location : trimmedLocation
        events[index].assignedTo = assignedTo
        events[index].notes = trimmedNotes
        events[index].attachments = attachments
        events[index].priority = priority
        addActivity(author: assignedTo, message: "Appuntamento aggiornato: \(events[index].title).", category: .visita, attachmentName: attachments.first)
    }

    func deleteCalendarEvent(_ event: CareEvent) {
        guard events.contains(where: { $0.id == event.id }) else { return }
        events.removeAll { $0.id == event.id }
        addActivity(author: event.assignedTo, message: "Appuntamento rimosso dall'agenda: \(event.title).", category: .visita, attachmentName: nil)
    }

    func markNotificationRead(_ notification: NotificationItem) {
        guard let index = notifications.firstIndex(where: { $0.id == notification.id }) else { return }
        notifications[index].isRead = true
    }

    func markNotificationUnread(_ notification: NotificationItem) {
        guard let index = notifications.firstIndex(where: { $0.id == notification.id }) else { return }
        notifications[index].isRead = false
    }

    func markAllNotificationsRead() {
        for index in notifications.indices {
            notifications[index].isRead = true
        }
    }

    @discardableResult
    func handleNotificationPrimaryAction(_ notification: NotificationItem) -> String {
        switch notification.kind {
        case .medication:
            guard let medication = medicationMatching(notification) else {
                markNotificationRead(notification)
                return "Notifica segnata come letta."
            }
            markMedicationTaken(medication)
            markNotificationRead(notification)
            return "\(medication.name) segnata come presa."
        case .task:
            if let task = taskMatching(notification) {
                markTaskDone(task)
                markNotificationRead(notification)
                return "Compito completato."
            }
            markNotificationRead(notification)
            return "Notifica segnata come letta."
        case .appointment, .doctorNote, .expense:
            markNotificationRead(notification)
            return "Notifica segnata come letta."
        }
    }

    func primaryActionTitle(for notification: NotificationItem) -> String {
        switch notification.kind {
        case .medication:
            if let medication = medicationMatching(notification), medication.todayStatus == .taken {
                return "Presa"
            }
            return "Segna presa"
        case .task:
            if let task = taskMatching(notification), task.status == .done {
                return "Fatto"
            }
            return "Completa"
        case .appointment, .doctorNote, .expense:
            return notification.isRead ? "Letta" : "Segna letta"
        }
    }

    func isPrimaryNotificationActionComplete(_ notification: NotificationItem) -> Bool {
        switch notification.kind {
        case .medication:
            return medicationMatching(notification)?.todayStatus == .taken
        case .task:
            return taskMatching(notification)?.status == .done
        case .appointment, .doctorNote, .expense:
            return notification.isRead
        }
    }

    private func markMedicationTaken(_ medication: Medication) {
        setMedicationStatus(medicationID: medication.id, status: .taken)
    }

    private func medicationMatching(_ notification: NotificationItem) -> Medication? {
        if let relatedItemID = notification.relatedItemID,
           let medication = medications.first(where: { $0.id == relatedItemID }) {
            return medication
        }

        let notificationText = normalizedNotificationText(notification)
        let candidates = medications.filter { medication in
            let name = Self.normalizedMatchText(medication.name)
            let time = Self.normalizedMatchText(medication.timeText)
            return (!name.isEmpty && notificationText.contains(name)) ||
                (!time.isEmpty && notificationText.contains(time))
        }

        return candidates.sorted { lhs, rhs in
            medicationActionRank(lhs, for: notification) < medicationActionRank(rhs, for: notification)
        }.first
    }

    private func medicationActionRank(_ medication: Medication, for notification: NotificationItem) -> Int {
        var rank = 0
        if medication.todayStatus == .taken {
            rank += 20
        }
        if notification.timeText != medication.timeText {
            rank += 5
        }
        if normalizedNotificationText(notification).contains(Self.normalizedMatchText(medication.name)) {
            rank -= 2
        }
        return rank
    }

    private func taskMatching(_ notification: NotificationItem) -> CareTask? {
        if let relatedItemID = notification.relatedItemID,
           let task = tasks.first(where: { $0.id == relatedItemID }) {
            return task
        }

        let notificationText = normalizedNotificationText(notification)
        return tasks.first { task in
            let title = Self.normalizedMatchText(task.title)
            return !title.isEmpty && notificationText.contains(title)
        }
    }

    private func normalizedNotificationText(_ notification: NotificationItem) -> String {
        Self.normalizedMatchText("\(notification.title) \(notification.detail) \(notification.timeText)")
    }

    private static func normalizedMatchText(_ text: String) -> String {
        text
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func addDoctorDocument(doctorID: UUID, name: String, detail: String, kind: DoctorDocumentKind, isFavorite: Bool = false, fileURL: URL? = nil, imageData: Data? = nil, tags: [DocumentTag] = []) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        doctorDocuments.insert(
            DoctorDocument(
                id: UUID(),
                doctorID: doctorID,
                name: trimmedName.isEmpty ? "Nuovo documento.pdf" : trimmedName,
                detail: trimmedDetail.isEmpty ? "Documento caricato nel fascicolo." : trimmedDetail,
                kind: kind,
                fileURL: fileURL,
                imageData: imageData,
                isFavorite: isFavorite,
                tags: tags
            ),
            at: 0
        )
        addActivity(author: FiloCuraSeed.annaID, message: "Documento caricato nel fascicolo: \(trimmedName.isEmpty ? "Nuovo documento.pdf" : trimmedName).", category: .visita, attachmentName: trimmedName.isEmpty ? "Nuovo documento.pdf" : trimmedName)
    }

    func updateDoctorDocument(documentID: UUID, doctorID: UUID, name: String, detail: String, kind: DoctorDocumentKind, tags: [DocumentTag]? = nil) {
        guard let index = doctorDocuments.firstIndex(where: { $0.id == documentID }) else { return }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        doctorDocuments[index].doctorID = doctorID
        doctorDocuments[index].name = trimmedName.isEmpty ? doctorDocuments[index].name : trimmedName
        doctorDocuments[index].detail = trimmedDetail.isEmpty ? doctorDocuments[index].detail : trimmedDetail
        doctorDocuments[index].kind = kind
        if let tags {
            doctorDocuments[index].tags = tags
        }
        addActivity(author: FiloCuraSeed.annaID, message: "Documento aggiornato: \(doctorDocuments[index].name).", category: .visita, attachmentName: doctorDocuments[index].name)
    }

    func deleteDoctorDocument(_ document: DoctorDocument) {
        guard doctorDocuments.contains(where: { $0.id == document.id }) else { return }
        doctorDocuments.removeAll { $0.id == document.id }
        addActivity(author: FiloCuraSeed.annaID, message: "Documento eliminato dal fascicolo: \(document.name).", category: .visita, attachmentName: nil)
    }

    func addDoctorNote(doctorID: UUID, note: String, author: UUID = FiloCuraSeed.annaID) {
        guard let index = doctors.firstIndex(where: { $0.id == doctorID }) else { return }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        doctors[index].lastNotes = trimmed
        addActivity(
            author: author,
            message: "Nota per \(doctors[index].name): \(trimmed)",
            category: .visita,
            attachmentName: nil
        )
    }

    func addClinicalVisit(doctorID: UUID, dateText: String, reason: String, notes: String, diagnosis: String, nextSteps: String, prescribedMedicines: String, attachmentName: String?, isFavorite: Bool = false) {
        let medicines = prescribedMedicines
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let attachment = attachmentName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let visit = ClinicalVisit(
            id: UUID(),
            doctorID: doctorID,
            dateText: dateText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Oggi" : dateText.trimmingCharacters(in: .whitespacesAndNewlines),
            reason: reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Nuova visita" : reason.trimmingCharacters(in: .whitespacesAndNewlines),
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Nota visita da completare." : notes.trimmingCharacters(in: .whitespacesAndNewlines),
            diagnosis: diagnosis.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Diagnosi da completare." : diagnosis.trimmingCharacters(in: .whitespacesAndNewlines),
            nextSteps: nextSteps.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Prossimi passi da definire." : nextSteps.trimmingCharacters(in: .whitespacesAndNewlines),
            prescribedMedicines: medicines,
            attachments: attachment?.isEmpty == false ? [attachment!] : [],
            relatedExpenseID: nil,
            isFavorite: isFavorite
        )

        visits.insert(visit, at: 0)
        addActivity(author: FiloCuraSeed.annaID, message: "Visita aggiunta al fascicolo: \(visit.reason).", category: .visita, attachmentName: visit.attachments.first)
    }

    func updateClinicalVisit(visitID: UUID, doctorID: UUID, dateText: String, reason: String, notes: String, diagnosis: String, nextSteps: String, prescribedMedicines: String, attachmentsText: String) {
        guard let index = visits.firstIndex(where: { $0.id == visitID }) else { return }

        let medicines = prescribedMedicines
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let attachments = attachmentsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let trimmedDate = dateText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDiagnosis = diagnosis.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNextSteps = nextSteps.trimmingCharacters(in: .whitespacesAndNewlines)

        visits[index].doctorID = doctorID
        visits[index].dateText = trimmedDate.isEmpty ? visits[index].dateText : trimmedDate
        visits[index].reason = trimmedReason.isEmpty ? visits[index].reason : trimmedReason
        visits[index].notes = trimmedNotes.isEmpty ? visits[index].notes : trimmedNotes
        visits[index].diagnosis = trimmedDiagnosis.isEmpty ? visits[index].diagnosis : trimmedDiagnosis
        visits[index].nextSteps = trimmedNextSteps.isEmpty ? visits[index].nextSteps : trimmedNextSteps
        visits[index].prescribedMedicines = medicines
        visits[index].attachments = attachments
        addActivity(author: FiloCuraSeed.annaID, message: "Visita aggiornata: \(visits[index].reason).", category: .visita, attachmentName: visits[index].attachments.first)
    }

    func deleteClinicalVisit(_ visit: ClinicalVisit) {
        guard visits.contains(where: { $0.id == visit.id }) else { return }
        visits.removeAll { $0.id == visit.id }
        addActivity(author: FiloCuraSeed.annaID, message: "Visita rimossa dal fascicolo: \(visit.reason).", category: .visita, attachmentName: nil)
    }

    func addSavedPlace(name: String, kind: SavedPlaceKind, address: String, notes: String, addedBy: UUID = FiloCuraSeed.annaID, isFavorite: Bool = false) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = SavedPlace(
            id: UUID(),
            name: trimmedName.isEmpty ? "Nuovo posto" : trimmedName,
            kind: kind,
            address: trimmedAddress.isEmpty ? "Indirizzo da completare" : trimmedAddress,
            notes: trimmedNotes.isEmpty ? "Salvato nel fascicolo." : trimmedNotes,
            addedBy: addedBy,
            isFavorite: isFavorite
        )

        places.insert(place, at: 0)
        addActivity(
            author: addedBy,
            message: "Nuovo posto salvato: \(place.name).",
            category: .casa,
            attachmentName: nil
        )
    }

    func updateSavedPlace(placeID: UUID, name: String, kind: SavedPlaceKind, address: String, notes: String) {
        guard let index = places.firstIndex(where: { $0.id == placeID }) else { return }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        places[index].name = trimmedName.isEmpty ? places[index].name : trimmedName
        places[index].kind = kind
        places[index].address = trimmedAddress.isEmpty ? places[index].address : trimmedAddress
        places[index].notes = trimmedNotes.isEmpty ? places[index].notes : trimmedNotes
        addActivity(author: places[index].addedBy, message: "Posto aggiornato: \(places[index].name).", category: .casa, attachmentName: nil)
    }

    func deleteSavedPlace(_ place: SavedPlace) {
        guard places.contains(where: { $0.id == place.id }) else { return }
        places.removeAll { $0.id == place.id }
        addActivity(author: place.addedBy, message: "Posto rimosso dal fascicolo: \(place.name).", category: .casa, attachmentName: nil)
    }

    func togglePlaceFavorite(_ place: SavedPlace) {
        guard let index = places.firstIndex(where: { $0.id == place.id }) else { return }
        places[index].isFavorite.toggle()
    }

    func toggleDoctorFavorite(_ doctor: DoctorContact) {
        guard let index = doctors.firstIndex(where: { $0.id == doctor.id }) else { return }
        doctors[index].isFavorite.toggle()
    }

    func toggleVisitFavorite(_ visit: ClinicalVisit) {
        guard let index = visits.firstIndex(where: { $0.id == visit.id }) else { return }
        visits[index].isFavorite.toggle()
    }

    func toggleDoctorDocumentFavorite(_ document: DoctorDocument) {
        guard let index = doctorDocuments.firstIndex(where: { $0.id == document.id }) else { return }
        doctorDocuments[index].isFavorite.toggle()
    }

    private static func medicationScheduledDate(from timeText: String, on date: Date) -> Date? {
        let cleaned = timeText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ".", with: ":")
        let parts = cleaned.split(separator: ":")
        guard let hourPart = parts.first else { return nil }

        let hourDigits = hourPart.filter(\.isNumber)
        let minuteDigits = parts.dropFirst().first?.filter(\.isNumber) ?? "0"
        guard let hour = Int(hourDigits),
              let minute = Int(minuteDigits),
              (0...23).contains(hour),
              (0...59).contains(minute) else {
            return nil
        }

        var calendar = Calendar.current
        calendar.locale = Locale(identifier: "it_IT")
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components)
    }

    private func addActivity(author: UUID, message: String, category: CareCategory, attachmentName: String?, attachmentFileURL: URL? = nil, attachmentImageData: Data? = nil, relatedTaskID: UUID? = nil) {
        notes.insert(
            CareNote(
                id: UUID(),
                authorID: author,
                dateText: "Ora",
                message: message,
                category: category,
                attachmentName: attachmentName,
                attachmentFileURL: attachmentFileURL,
                attachmentImageData: attachmentImageData,
                relatedTaskID: relatedTaskID
            ),
            at: 0
        )
    }

    private static let earlyDoseConfirmationThreshold: TimeInterval = 60 * 60
}

struct FiloCuraSeed {
    static let sample = FiloCuraSeed()

    static func starter(personName: String, relationName: String, city: String, userName: String, userRole: MemberRole, additionalMembers: [FamilyMember] = []) -> FiloCuraSeed {
        let cleanPersonName = personName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanRelation = relationName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCity = city.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanUserName = userName.trimmingCharacters(in: .whitespacesAndNewlines)

        let person = CarePerson(
            id: personID,
            name: cleanPersonName.isEmpty ? "Persona assistita" : cleanPersonName,
            age: 0,
            relationName: cleanRelation.isEmpty ? "Persona cara" : cleanRelation,
            city: cleanCity.isEmpty ? "Citta da completare" : cleanCity,
            summary: "Profilo appena creato. Aggiungi farmaci, visite, documenti e persone quando sei pronto."
        )

        let owner = FamilyMember(
            id: annaID,
            name: cleanUserName.isEmpty ? "Io" : cleanUserName,
            relation: userRole.rawValue,
            role: userRole,
            phone: "",
            email: "",
            avatarSeed: "anna",
            notificationsEnabled: true
        )

        return FiloCuraSeed(
            person: person,
            members: [owner] + additionalMembers,
            events: [],
            doctors: [],
            visits: [],
            medications: [],
            expenses: [],
            reimbursements: [],
            tasks: [],
            notes: [],
            notifications: [],
            places: [],
            personDocuments: []
        )
    }

    static let personID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
    static let annaID = UUID(uuidString: "10000000-0000-0000-0000-000000000101")!
    static let lucaID = UUID(uuidString: "10000000-0000-0000-0000-000000000102")!
    static let marcoID = UUID(uuidString: "10000000-0000-0000-0000-000000000103")!
    static let olenaID = UUID(uuidString: "10000000-0000-0000-0000-000000000104")!
    static let bianchiID = UUID(uuidString: "10000000-0000-0000-0000-000000000201")!
    static let ferriID = UUID(uuidString: "10000000-0000-0000-0000-000000000202")!
    static let farmaciaID = UUID(uuidString: "10000000-0000-0000-0000-000000000203")!
    static let expenseVisitID = UUID(uuidString: "10000000-0000-0000-0000-000000000301")!
    static let transportTaskID = UUID(uuidString: "10000000-0000-0000-0000-000000000401")!

    private static func date(day: Int, hour: Int = 0, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "it_IT")
        let offsetFromDemoToday = day - 14
        let dayDate = calendar.date(byAdding: .day, value: offsetFromDemoToday, to: calendar.startOfDay(for: Date())) ?? Date()
        var components = calendar.dateComponents([.year, .month, .day], from: dayDate)
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components) ?? dayDate
    }

    private static func relativeDateText(day: Int) -> String {
        let date = date(day: day)
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Oggi"
        }
        if calendar.isDateInTomorrow(date) {
            return "Domani"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "EEE d"
        return formatter.string(from: date).capitalized
    }

    private static func longDateText(day: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "d MMMM yyyy"
        return formatter.string(from: date(day: day))
    }

    private static func shortDateText(day: Int) -> String {
        FiloDateText.absoluteDateString(from: date(day: day))
    }

    private static func noteDateText(day: Int, hour: Int, minute: Int) -> String {
        let date = date(day: day, hour: hour, minute: minute)
        let calendar = Calendar.current
        let dayText: String
        if calendar.isDateInToday(date) {
            dayText = "Oggi"
        } else if calendar.isDateInYesterday(date) {
            dayText = "Ieri"
        } else {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "it_IT")
            formatter.dateFormat = "d MMMM"
            dayText = formatter.string(from: date)
        }

        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "it_IT")
        timeFormatter.dateFormat = "HH:mm"
        return "\(dayText), \(timeFormatter.string(from: date))"
    }

    let person: CarePerson
    let members: [FamilyMember]
    let events: [CareEvent]
    let doctors: [DoctorContact]
    let visits: [ClinicalVisit]
    let medications: [Medication]
    let expenses: [Expense]
    let reimbursements: [Reimbursement]
    let tasks: [CareTask]
    let notes: [CareNote]
    let notifications: [NotificationItem]
    let places: [SavedPlace]
    let personDocuments: [PersonDocument]

    private init(
        person: CarePerson,
        members: [FamilyMember],
        events: [CareEvent],
        doctors: [DoctorContact],
        visits: [ClinicalVisit],
        medications: [Medication],
        expenses: [Expense],
        reimbursements: [Reimbursement],
        tasks: [CareTask],
        notes: [CareNote],
        notifications: [NotificationItem],
        places: [SavedPlace],
        personDocuments: [PersonDocument]
    ) {
        self.person = person
        self.members = members
        self.events = events
        self.doctors = doctors
        self.visits = visits
        self.medications = medications
        self.expenses = expenses
        self.reimbursements = reimbursements
        self.tasks = tasks
        self.notes = notes
        self.notifications = notifications
        self.places = places
        self.personDocuments = personDocuments
    }

    init() {
        person = CarePerson(
            id: Self.personID,
            name: "Maria Rossi",
            age: 82,
            relationName: "La mamma",
            city: "Milano",
            summary: "Vive in zona Porta Venezia. Cammina con bastone, serve aiuto per visite e farmaci."
        )

        members = [
            FamilyMember(id: Self.annaID, name: "Anna Rossi", relation: "Figlia", role: .referente, phone: "+39 333 112 7788", email: "anna.rossi@example.it", avatarSeed: "anna", notificationsEnabled: true),
            FamilyMember(id: Self.lucaID, name: "Luca Rossi", relation: "Figlio", role: .familiare, phone: "+39 347 884 2190", email: "luca.rossi@example.it", avatarSeed: "luca", notificationsEnabled: true),
            FamilyMember(id: Self.marcoID, name: "Marco Rossi", relation: "Figlio", role: .familiare, phone: "+39 339 441 0201", email: "marco.rossi@example.it", avatarSeed: "marco", notificationsEnabled: true),
            FamilyMember(id: Self.olenaID, name: "Olena Petrenko", relation: "Assistente", role: .badante, phone: "+39 351 202 1180", email: "olena.p@example.it", avatarSeed: "olena", notificationsEnabled: true)
        ]

        let orthoEventID = UUID()
        let bisoprololoMedicationID = UUID()
        let cardiologyTaskID = UUID()

        events = [
            CareEvent(id: orthoEventID, title: "Visita ortopedica", category: .visitaMedica, dateText: Self.relativeDateText(day: 14), scheduledDate: Self.date(day: 14), timeText: "15:30", location: "Studio Medico Bianchi, Via Roma 12, Milano", assignedTo: Self.lucaID, notes: "Portare referto radiografia e lista farmaci aggiornata.", attachments: ["Referto_ginocchio.pdf"], status: .urgent, priority: .high),
            CareEvent(id: UUID(), title: "Cardioaspirina 100 mg", category: .farmaco, dateText: Self.relativeDateText(day: 14), scheduledDate: Self.date(day: 14), timeText: "08:00", location: "Casa di Maria", assignedTo: Self.annaID, notes: "Somministrare dopo colazione.", attachments: [], status: .completed, priority: .medium),
            CareEvent(id: UUID(), title: "CUP - prenotare ecografia", category: .esame, dateText: Self.relativeDateText(day: 14), scheduledDate: Self.date(day: 14), timeText: "10:30", location: "CUP Milano", assignedTo: Self.marcoID, notes: "Ecografia anche e spalle.", attachments: [], status: .pending, priority: .medium),
            CareEvent(id: UUID(), title: "Turno serale Olena", category: .turnoAssistenza, dateText: Self.relativeDateText(day: 14), scheduledDate: Self.date(day: 14), timeText: "18:00", location: "Casa di Maria", assignedTo: Self.olenaID, notes: "Compagnia serale e cena.", attachments: [], status: .confirmed, priority: .low),
            CareEvent(id: UUID(), title: "Ritiro farmaci", category: .farmaco, dateText: Self.relativeDateText(day: 15), scheduledDate: Self.date(day: 15), timeText: "09:00", location: "Farmacia Centrale, Piazza del Duomo 5", assignedTo: Self.annaID, notes: "Verificare anche Bisoprololo.", attachments: [], status: .pending, priority: .medium),
            CareEvent(id: UUID(), title: "Taxi ospedale", category: .trasporto, dateText: Self.relativeDateText(day: 16), scheduledDate: Self.date(day: 16), timeText: "08:45", location: "Casa -> Ospedale San Raffaele", assignedTo: Self.marcoID, notes: "Prenotare taxi con pedana se disponibile.", attachments: [], status: .pending, priority: .medium)
        ]

        doctors = [
            DoctorContact(id: Self.bianchiID, name: "Dott. Paolo Bianchi", specialty: "Ortopedico", location: "Studio: Via Roma 12, Milano", phone: "+39 02 4455 1880", email: "studio.bianchi@example.it", lastNotes: "Ginocchio destro: controllo tra 30 giorni, nuova terapia caricata.", symbol: "stethoscope"),
            DoctorContact(id: Self.ferriID, name: "Dott.ssa Elena Ferri", specialty: "Cardiologa", location: "Ospedale San Raffaele", phone: "+39 02 2643 2211", email: "elena.ferri@hsr.example.it", lastNotes: "Pressione stabile, continuare terapia e monitoraggio serale.", symbol: "heart.text.square"),
            DoctorContact(id: Self.farmaciaID, name: "Farmacia Centrale", specialty: "Farmacia", location: "Piazza del Duomo 5, Milano", phone: "+39 02 8844 1200", email: "info@farmaciacentrale.example.it", lastNotes: "Tiene disponibili Cardioaspirina e Bisoprololo.", symbol: "cross.case")
        ]

        visits = [
            ClinicalVisit(id: UUID(), doctorID: Self.bianchiID, dateText: Self.longDateText(day: 14), reason: "Dolore al ginocchio destro", notes: "Maria riferisce dolore quando sale le scale.", diagnosis: "Infiammazione articolare senza segni acuti.", nextSteps: "Controllo tra 30 giorni. Valutare fisioterapia dolce.", prescribedMedicines: ["Gel antinfiammatorio locale"], attachments: ["Referto.pdf", "Ricetta.jpg"], relatedExpenseID: Self.expenseVisitID),
            ClinicalVisit(id: UUID(), doctorID: Self.ferriID, dateText: Self.longDateText(day: 2), reason: "Controllo pressione", notes: "Pressione in studio 128/76.", diagnosis: "Quadro stabile.", nextSteps: "Continuare diario pressione mattina/sera.", prescribedMedicines: ["Bisoprololo"], attachments: ["Visita_cardiologica.pdf"], relatedExpenseID: nil)
        ]

        medications = [
            Medication(id: UUID(), name: "Cardioaspirina", dosage: "1 compressa", frequency: "Ogni mattina", timeText: "08:00", startDate: Self.shortDateText(day: 1), endDate: "Continuativa", prescribingDoctorID: Self.ferriID, notes: "Dopo colazione, con un bicchiere d'acqua.", notifyMembers: [Self.annaID, Self.lucaID], todayStatus: .taken),
            Medication(id: bisoprololoMedicationID, name: "Bisoprololo", dosage: "mezza compressa", frequency: "Ogni sera", timeText: "20:00", startDate: Self.shortDateText(day: 2), endDate: "Continuativa", prescribingDoctorID: Self.ferriID, notes: "Controllare pressione se appare stanca.", notifyMembers: [Self.annaID, Self.marcoID], todayStatus: .pending),
            Medication(id: UUID(), name: "Vitamina D", dosage: "10 gocce", frequency: "Lunedi e giovedi", timeText: "13:00", startDate: Self.shortDateText(day: -4), endDate: Self.shortDateText(day: 61), prescribingDoctorID: Self.bianchiID, notes: "Durante il pranzo.", notifyMembers: [Self.olenaID], todayStatus: .missed)
        ]

        expenses = [
            Expense(id: UUID(), title: "Farmacia Centrale", amount: 38.90, category: .pharmacy, dateText: Self.shortDateText(day: 15), paidBy: Self.annaID, receiptName: "Scontrino farmacia", notes: "Cardioaspirina e integratore.", splitBetween: [Self.annaID, Self.lucaID, Self.marcoID]),
            Expense(id: Self.expenseVisitID, title: "Visita ortopedica", amount: 120, category: .privateVisit, dateText: Self.shortDateText(day: 14), paidBy: Self.lucaID, receiptName: "Fattura poliambulatorio", notes: "Dott. Bianchi.", splitBetween: [Self.annaID, Self.lucaID, Self.marcoID]),
            Expense(id: UUID(), title: "Turno Olena", amount: 80, category: .assistance, dateText: Self.shortDateText(day: 13), paidBy: Self.marcoID, receiptName: "Ricevuta turno", notes: "Turno extra serale.", splitBetween: [Self.annaID, Self.lucaID, Self.marcoID]),
            Expense(id: UUID(), title: "Taxi ospedale", amount: 24, category: .transport, dateText: Self.shortDateText(day: 12), paidBy: Self.annaID, receiptName: "Ricevuta taxi", notes: "Andata visita.", splitBetween: [Self.annaID, Self.lucaID, Self.marcoID]),
            Expense(id: UUID(), title: "Spesa alimentare", amount: 82.50, category: .groceries, dateText: Self.shortDateText(day: 10), paidBy: Self.annaID, receiptName: "Esselunga", notes: "Spesa casa per Maria.", splitBetween: [Self.annaID, Self.lucaID, Self.marcoID]),
            Expense(id: UUID(), title: "Esami sangue", amount: 140.60, category: .exams, dateText: Self.shortDateText(day: 8), paidBy: Self.marcoID, receiptName: "Laboratorio Milano", notes: "Esami prescritti dalla cardiologa.", splitBetween: [Self.annaID, Self.lucaID, Self.marcoID])
        ]

        reimbursements = [
            Reimbursement(id: UUID(), debtor: Self.lucaID, creditor: Self.annaID, amount: 42, note: "Quota farmaci e spesa casa"),
            Reimbursement(id: UUID(), debtor: Self.marcoID, creditor: Self.lucaID, amount: 18, note: "Conguaglio visita ortopedica")
        ]

        tasks = [
            CareTask(id: Self.transportTaskID, title: "Portare mamma alla visita", dueText: "\(Self.relativeDateText(day: 14)), 14:30", dueDate: Self.date(day: 14, hour: 14, minute: 30), assignedTo: Self.lucaID, priority: .high, status: .open, comments: ["Anna: ricordati tessera sanitaria", "Luca: passo alle 14:00"], relatedCategory: .visita),
            CareTask(id: cardiologyTaskID, title: "Prenotare visita cardiologica", dueText: "\(Self.relativeDateText(day: 15)), 09:00", dueDate: Self.date(day: 15, hour: 9, minute: 0), assignedTo: Self.marcoID, priority: .medium, status: .open, comments: ["Chiamare CUP o San Raffaele"], relatedCategory: .salute),
            CareTask(id: UUID(), title: "Ritirare farmaci", dueText: "\(Self.relativeDateText(day: 16)), 09:00", dueDate: Self.date(day: 16, hour: 9, minute: 0), assignedTo: Self.annaID, priority: .medium, status: .inProgress, comments: ["Olena segnala Bisoprololo quasi finito"], relatedCategory: .farmaci),
            CareTask(id: UUID(), title: "Pagare turno Olena", dueText: "\(Self.relativeDateText(day: 28)), 18:00", dueDate: Self.date(day: 28, hour: 18, minute: 0), assignedTo: Self.marcoID, priority: .low, status: .open, comments: [], relatedCategory: .casa),
            CareTask(id: UUID(), title: "Caricare referto sangue", dueText: "Completato ieri", dueDate: Self.date(day: 13, hour: 17, minute: 0), assignedTo: Self.annaID, priority: .medium, status: .done, comments: ["Caricato in Fascicolo"], relatedCategory: .visita)
        ]

        notes = [
            CareNote(id: UUID(), authorID: Self.olenaID, dateText: Self.noteDateText(day: 14, hour: 13, minute: 15), message: "Ha mangiato poco a pranzo.", category: .pasti, attachmentName: nil, relatedTaskID: nil),
            CareNote(id: UUID(), authorID: Self.lucaID, dateText: Self.noteDateText(day: 14, hour: 11, minute: 8), message: "Pressione ok, 125/78.", category: .salute, attachmentName: nil, relatedTaskID: nil),
            CareNote(id: UUID(), authorID: Self.annaID, dateText: Self.noteDateText(day: 13, hour: 18, minute: 42), message: "Nuova ricetta caricata.", category: .visita, attachmentName: "Ricetta dermatologo.pdf", relatedTaskID: nil),
            CareNote(id: UUID(), authorID: Self.marcoID, dateText: Self.noteDateText(day: 13, hour: 9, minute: 21), message: "Farmaco terminato, da comprare.", category: .farmaci, attachmentName: nil, relatedTaskID: nil),
            CareNote(id: UUID(), authorID: Self.annaID, dateText: Self.noteDateText(day: 12, hour: 9, minute: 15), message: "Esami del sangue caricati nel fascicolo.", category: .visita, attachmentName: "Esami sangue.pdf", relatedTaskID: nil)
        ]

        notifications = [
            NotificationItem(id: UUID(), kind: .appointment, title: "Visita tra 2 ore", detail: "Dott. Bianchi, Via Roma 12. Assegnata a Luca.", timeText: "13:30", isRead: false, relatedItemID: orthoEventID),
            NotificationItem(id: UUID(), kind: .medication, title: "Farmaco ore 20:00", detail: "Bisoprololo: mezza compressa dopo cena.", timeText: "20:00", isRead: false, relatedItemID: bisoprololoMedicationID),
            NotificationItem(id: UUID(), kind: .task, title: "Compito assegnato", detail: "Marco deve prenotare la visita cardiologica.", timeText: Self.relativeDateText(day: 14), isRead: false, relatedItemID: cardiologyTaskID),
            NotificationItem(id: UUID(), kind: .doctorNote, title: "Nuova nota medica", detail: "Anna ha caricato una ricetta nel Fascicolo.", timeText: Self.relativeDateText(day: 13), isRead: true),
            NotificationItem(id: UUID(), kind: .expense, title: "Spesa da rivedere", detail: "Visita ortopedica: 120 euro pagati da Luca.", timeText: Self.relativeDateText(day: 13), isRead: false, relatedItemID: Self.expenseVisitID)
        ]

        places = [
            SavedPlace(id: UUID(), name: "Farmacia Centrale", kind: .pharmacy, address: "Piazza del Duomo 5, Milano", notes: "Tiene spesso disponibili i farmaci di Maria.", addedBy: Self.annaID, isFavorite: true),
            SavedPlace(id: UUID(), name: "Ospedale San Raffaele", kind: .hospital, address: "Via Olgettina 60, Milano", notes: "Ingresso visite ambulatoriali, portare tessera sanitaria.", addedBy: Self.lucaID, isFavorite: true),
            SavedPlace(id: UUID(), name: "Parco Indro Montanelli", kind: .wellness, address: "Bastioni di Porta Venezia, Milano", notes: "Percorso comodo con panchine all'ombra.", addedBy: Self.olenaID, isFavorite: false)
        ]

        personDocuments = [
            PersonDocument(id: UUID(), name: "Tessera sanitaria", detail: "Documento personale aggiornato", kind: .fiscalCode, sourceKind: .photo)
        ]
    }
}
