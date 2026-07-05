import Foundation
import UserNotifications

enum FiloNotificationUserInfoKey {
    static let category = "filocura.category"
    static let categoryLabel = "filocura.categoryLabel"
    static let priority = "filocura.priority"
    static let priorityLabel = "filocura.priorityLabel"
    static let memberName = "filocura.memberName"
    static let meta = "filocura.meta"
    static let primaryActionTitle = "filocura.primaryActionTitle"
    static let secondaryActionTitle = "filocura.secondaryActionTitle"
    static let relatedItemID = "filocura.relatedItemID"
}

enum FiloNotificationPriority: String, Equatable {
    case low
    case medium
    case high
    case critical

    init(taskPriority: TaskPriority, status: PrototypeStatus?) {
        if status == .urgent || status == .missed {
            self = .high
            return
        }

        switch taskPriority {
        case .low: self = .low
        case .medium: self = .medium
        case .high: self = .high
        }
    }

    var label: String {
        switch self {
        case .low: "Bassa"
        case .medium: "Media"
        case .high: "Alta"
        case .critical: "Critica"
        }
    }

    var relevanceScore: Double {
        switch self {
        case .low: 0.25
        case .medium: 0.55
        case .high: 0.9
        case .critical: 1
        }
    }

    var prefersTimeSensitive: Bool {
        self == .medium || self == .high || self == .critical
    }
}

private struct FiloNotificationCapabilities {
    let allowsTimeSensitive: Bool
    let allowsCritical: Bool
}

struct FiloScheduledNotification: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let body: String
    let triggerComponents: DateComponents
    let repeats: Bool
    let kind: NotificationKind
    let priority: FiloNotificationPriority
    let threadIdentifier: String
    let relatedItemID: UUID?
    let memberName: String
    let meta: String
    let primaryActionTitle: String
    let secondaryActionTitle: String?

    var userInfo: [String: String] {
        var values = [
            FiloNotificationUserInfoKey.category: kind.visualCategoryKey,
            FiloNotificationUserInfoKey.categoryLabel: kind.notificationSummaryArgument.uppercased(),
            FiloNotificationUserInfoKey.priority: priority.rawValue,
            FiloNotificationUserInfoKey.priorityLabel: priority.label,
            FiloNotificationUserInfoKey.memberName: memberName,
            FiloNotificationUserInfoKey.meta: meta,
            FiloNotificationUserInfoKey.primaryActionTitle: primaryActionTitle
        ]
        if let secondaryActionTitle {
            values[FiloNotificationUserInfoKey.secondaryActionTitle] = secondaryActionTitle
        }
        if let relatedItemID {
            values[FiloNotificationUserInfoKey.relatedItemID] = relatedItemID.uuidString
        }
        return values
    }

    var privacySafeTitle: String {
        switch kind {
        case .appointment: "Promemoria agenda"
        case .medication: "Promemoria farmaco"
        case .task: "Compito in scadenza"
        case .doctorNote: "Aggiornamento familiare"
        case .expense: "Aggiornamento spese"
        }
    }

    var privacySafeSubtitle: String {
        priority == .high || priority == .critical ? "\(priority.label) priorita" : kind.notificationSummaryArgument
    }

    var privacySafeBody: String {
        switch kind {
        case .appointment:
            "Apri FiloCura per vedere dettagli, orario e indicazioni."
        case .medication:
            "Apri FiloCura per vedere la terapia e segnare la presa."
        case .task:
            "Apri FiloCura per vedere il compito e completarlo."
        case .doctorNote:
            "Apri FiloCura per leggere l'aggiornamento."
        case .expense:
            "Apri FiloCura per controllare spese e rimborsi."
        }
    }

    var privacySafeUserInfo: [String: String] {
        var values = userInfo
        values[FiloNotificationUserInfoKey.memberName] = "Famiglia"
        values[FiloNotificationUserInfoKey.meta] = "Dettagli disponibili solo nell'app."
        return values
    }
}

final class FiloLocalNotificationScheduler {
    static let shared = FiloLocalNotificationScheduler()

    private static let identifierPrefix = "filocura."
    private let center: UNUserNotificationCenter
    private var pendingSync: DispatchWorkItem?

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    @MainActor
    func syncSoon(store: FiloCuraStore) {
        pendingSync?.cancel()
        let workItem = DispatchWorkItem { [weak self, weak store] in
            guard let self, let store else { return }
            self.syncNow(store: store)
        }
        pendingSync = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: workItem)
    }

    @MainActor
    func syncNow(store: FiloCuraStore) {
        guard Self.shouldUseSystemNotifications else { return }

        let schedule = Self.makeSchedule(
            medications: store.medications,
            events: store.events,
            tasks: store.tasks,
            members: store.members,
            personDocuments: store.personDocuments,
            assistedPersonName: store.person.name,
            spaceProfile: store.spaceProfile,
            now: Date(),
            calendar: .current
        )

        center.getNotificationSettings { [weak self] settings in
            guard let self else { return }
            switch settings.authorizationStatus {
            case .notDetermined:
                self.center.requestAuthorization(options: Self.authorizationOptions) { granted, _ in
                    if granted {
                        self.replaceFiloNotifications(with: schedule)
                    }
                }
            case .authorized, .provisional, .ephemeral:
                self.replaceFiloNotifications(with: schedule)
            case .denied:
                self.removeFiloNotifications()
            @unknown default:
                break
            }
        }
    }

    static func makeSchedule(
        medications: [Medication],
        events: [CareEvent],
        tasks: [CareTask],
        members: [FamilyMember],
        personDocuments: [PersonDocument] = [],
        assistedPersonName: String = "",
        spaceProfile: SpaceProfile = SpaceProfile(mode: .care),
        now: Date,
        calendar: Calendar
    ) -> [FiloScheduledNotification] {
        let memberNames = Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.name) })
        let medicationItems = medications.flatMap { medicationSchedule(for: $0, assistedPersonName: assistedPersonName, spaceProfile: spaceProfile, now: now, calendar: calendar) }
        let eventItems = events
            .filter { $0.status != .completed }
            .flatMap { eventSchedule(for: $0, memberNames: memberNames, now: now, calendar: calendar) }
        let taskItems = tasks
            .filter { $0.status != .done }
            .compactMap { taskSchedule(for: $0, memberNames: memberNames, now: now, calendar: calendar) }
        let documentItems = personDocuments.flatMap { documentExpirySchedule(for: $0, now: now, calendar: calendar) }

        return Array((medicationItems + eventItems + taskItems + documentItems)
            .sorted { notificationSortDate($0, calendar: calendar) < notificationSortDate($1, calendar: calendar) }
            .prefix(60))
    }

    private func replaceFiloNotifications(with schedule: [FiloScheduledNotification]) {
        center.getNotificationSettings { [weak self] settings in
            guard let self else { return }
            self.center.getPendingNotificationRequests { [weak self] requests in
                guard let self else { return }
                let capabilities = FiloNotificationCapabilities(
                    allowsTimeSensitive: settings.timeSensitiveSetting == .enabled,
                    allowsCritical: settings.criticalAlertSetting == .enabled
                )
                let filoIdentifiers = Self.replaceableFiloIdentifiers(in: requests.map(\.identifier))
                self.center.removePendingNotificationRequests(withIdentifiers: filoIdentifiers)

                for item in schedule {
                    self.center.add(Self.request(for: item, capabilities: capabilities)) { error in
                        #if DEBUG
                        if let error {
                            print("FiloCura notification scheduling failed for \(item.id): \(error)")
                        }
                        #endif
                    }
                }
            }
        }
    }

    /// Identificatori da rimuovere quando lo scheduler rigenera il piano.
    /// Gli snooze ("Ricordamelo") sono richieste una tantum create dall'utente:
    /// non fanno parte del piano rigenerabile e devono sopravvivere al resync.
    static func replaceableFiloIdentifiers(in identifiers: [String]) -> [String] {
        identifiers.filter { $0.hasPrefix(identifierPrefix) && !$0.contains(".snooze.") }
    }

    private func removeFiloNotifications() {
        center.getPendingNotificationRequests { [weak self] requests in
            guard let self else { return }
            let filoIdentifiers = requests
                .map(\.identifier)
                .filter { $0.hasPrefix(Self.identifierPrefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: filoIdentifiers)
        }
    }

    private static func request(for item: FiloScheduledNotification, capabilities: FiloNotificationCapabilities) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = item.privacySafeTitle
        content.subtitle = item.privacySafeSubtitle
        content.body = item.privacySafeBody
        content.sound = .default
        content.threadIdentifier = item.threadIdentifier
        content.categoryIdentifier = item.kind.rawValue
        content.targetContentIdentifier = item.relatedItemID?.uuidString ?? item.kind.rawValue
        content.relevanceScore = item.priority.relevanceScore
        content.userInfo = item.privacySafeUserInfo

        if item.priority == .critical, capabilities.allowsCritical {
            content.interruptionLevel = .critical
            content.sound = .defaultCritical
        } else if item.priority.prefersTimeSensitive && capabilities.allowsTimeSensitive {
            content.interruptionLevel = .timeSensitive
        } else if item.priority == .low {
            content.interruptionLevel = .active
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: item.triggerComponents, repeats: item.repeats)
        return UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
    }

    private static func medicationSchedule(for medication: Medication, assistedPersonName: String, spaceProfile: SpaceProfile, now: Date, calendar: Calendar) -> [FiloScheduledNotification] {
        guard let time = timeComponents(from: medication.timeText),
              !hasEnded(medication.endDate, now: now, calendar: calendar) else {
            return []
        }

        let weekdays = weekdayComponents(from: medication.frequency)
        let memberName = assistedPersonName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Famiglia" : assistedPersonName.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = "\(medication.name) · \(medication.dosage) · ore \(medication.timeText)"
        let title = "Farmaco da prendere"
        let subtitle = spaceProfile.isHousehold ? "Promemoria farmaco" : "\(memberName) · Promemoria terapia"
        let startDay = medicationBoundaryDate(from: medication.startDate, referenceDate: now, fallback: now, calendar: calendar)
            .map { calendar.startOfDay(for: $0) }
        let endDay = medicationBoundaryDate(from: medication.endDate, referenceDate: now, fallback: nil, calendar: calendar)
            .map { calendar.startOfDay(for: $0) }

        return (0..<medicationLookaheadDays).flatMap { offset -> [FiloScheduledNotification] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else {
                return []
            }

            if let startDay, day < startDay { return [] }
            if let endDay, day > endDay { return [] }
            if !weekdays.isEmpty, weekdays.contains(calendar.component(.weekday, from: day)) == false {
                return []
            }
            if calendar.isDateInToday(day), medication.todayStatus == .taken {
                return []
            }

            guard var doseDate = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day) else {
                return []
            }

            if doseDate <= now {
                guard calendar.isDate(doseDate, equalTo: now, toGranularity: .minute) else {
                    return []
                }
                doseDate = now.addingTimeInterval(minimumTriggerLeadTime)
            }

            var items: [FiloScheduledNotification] = [
                oneTimeNotification(
                    id: "\(identifierPrefix)medication.\(medication.id.uuidString).\(notificationDateKey(for: doseDate, calendar: calendar))",
                    title: title,
                    subtitle: subtitle,
                    body: body,
                    date: doseDate,
                    calendar: calendar,
                    kind: .medication,
                    priority: .medium,
                    threadIdentifier: "filocura.medications",
                    relatedItemID: medication.id,
                    memberName: memberName,
                    meta: medication.notes,
                    primaryActionTitle: "Segna presa",
                    secondaryActionTitle: "Ricordamelo"
                )
            ]

            if let followUpDate = calendar.date(byAdding: .minute, value: 15, to: doseDate),
               followUpDate > now {
                items.append(
                    oneTimeNotification(
                        id: "\(identifierPrefix)medication.\(medication.id.uuidString).\(notificationDateKey(for: doseDate, calendar: calendar)).followup15",
                        title: "Farmaco ancora da prendere",
                        subtitle: spaceProfile.isHousehold ? "Secondo promemoria" : "\(memberName) · Secondo promemoria",
                        body: "\(medication.name) · non risulta presa dopo le \(medication.timeText)",
                        date: followUpDate,
                        calendar: calendar,
                        kind: .medication,
                        priority: .high,
                        threadIdentifier: "filocura.medications",
                        relatedItemID: medication.id,
                        memberName: memberName,
                        meta: "Verifica se la dose e stata presa. Se e gia stata data, usa Segna presa.",
                        primaryActionTitle: "Segna presa",
                        secondaryActionTitle: "Ricordamelo"
                    )
                )
            }

            return items
        }
    }

    private static func eventSchedule(
        for event: CareEvent,
        memberNames: [UUID: String],
        now: Date,
        calendar: Calendar
    ) -> [FiloScheduledNotification] {
        guard let eventDate = eventDate(for: event, now: now, calendar: calendar),
              eventDate > now else {
            return []
        }

        let assignedName = memberNames[event.assignedTo] ?? "Famiglia"
        let locationText = event.location.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseBodyParts = [
            locationText.isEmpty ? nil : locationText,
            "con \(assignedName)",
            AgendaCalendar.timeText(for: eventDate)
        ].compactMap { $0 }
        let baseBody = baseBodyParts.joined(separator: " · ")
        let priority = FiloNotificationPriority(taskPriority: event.priority, status: event.status)
        let categoryTitle = event.category.notificationCategoryTitle
        let titlePrefix = event.category == .visitaMedica || event.category == .esame ? event.title : "\(categoryTitle): \(event.title)"
        let reminderLeadMinutes = eventReminderLeadMinutes(for: event.notes)

        var items: [FiloScheduledNotification] = []
        for leadMinutes in reminderLeadMinutes {
            guard let reminderDate = calendar.date(byAdding: .minute, value: -leadMinutes, to: eventDate),
                  reminderDate > now else {
                continue
            }

            items.append(
                oneTimeNotification(
                    id: "\(identifierPrefix)event.\(event.id.uuidString).before\(leadMinutes)",
                    title: "\(titlePrefix) \(reminderLeadTitle(for: leadMinutes))",
                    subtitle: "\(assignedName) · \(categoryTitle)",
                    body: baseBody,
                    date: reminderDate,
                    calendar: calendar,
                    kind: .appointment,
                    priority: priority,
                    threadIdentifier: "filocura.events",
                    relatedItemID: event.id,
                    memberName: assignedName,
                    meta: event.notes,
                    primaryActionTitle: "Apri agenda",
                    secondaryActionTitle: locationText.isEmpty ? nil : "Indicazioni"
                )
            )
        }

        items.append(
            oneTimeNotification(
                id: "\(identifierPrefix)event.\(event.id.uuidString).atTime",
                title: titlePrefix,
                subtitle: "\(assignedName) · \(categoryTitle)",
                body: baseBody,
                date: eventDate,
                calendar: calendar,
                kind: .appointment,
                priority: priority == .low ? .medium : priority,
                threadIdentifier: "filocura.events",
                relatedItemID: event.id,
                memberName: assignedName,
                meta: event.notes,
                primaryActionTitle: "Apri agenda",
                secondaryActionTitle: locationText.isEmpty ? nil : "Indicazioni"
            )
        )
        return items
    }

    private static func eventReminderLeadMinutes(for notes: String) -> [Int] {
        let reminderLines = notes
            .components(separatedBy: .newlines)
            .filter {
                $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                    .contains("promemoria")
            }

        guard !reminderLines.isEmpty else { return [30] }

        let normalized = reminderLines
            .joined(separator: " ")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()

        let pattern = #"(\d+)\s*(min|mins|minuto|minuti|ora|ore|h|giorno|giorni)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        let range = NSRange(normalized.startIndex..<normalized.endIndex, in: normalized)
        let matches = regex.matches(in: normalized, range: range)
        let minutes = matches.compactMap { match -> Int? in
            guard let valueRange = Range(match.range(at: 1), in: normalized),
                  let unitRange = Range(match.range(at: 2), in: normalized),
                  let value = Int(normalized[valueRange]) else {
                return nil
            }

            let unit = String(normalized[unitRange])
            if unit.hasPrefix("giorn") {
                return value * 24 * 60
            }
            if unit == "ora" || unit == "ore" || unit == "h" {
                return value * 60
            }
            return value
        }
        .filter { $0 > 0 }

        return Array(Set(minutes)).sorted()
    }

    private static func reminderLeadTitle(for minutes: Int) -> String {
        if minutes >= 24 * 60, minutes % (24 * 60) == 0 {
            let days = minutes / (24 * 60)
            return days == 1 ? "tra 1 giorno" : "tra \(days) giorni"
        }

        if minutes >= 60, minutes % 60 == 0 {
            let hours = minutes / 60
            return hours == 1 ? "tra 1 ora" : "tra \(hours) ore"
        }

        return "tra \(minutes) min"
    }

    private static func taskSchedule(
        for task: CareTask,
        memberNames: [UUID: String],
        now: Date,
        calendar: Calendar
    ) -> FiloScheduledNotification? {
        guard let dueDate = task.dueDate, dueDate > now else { return nil }

        let assignedName = memberNames[task.assignedTo] ?? "Famiglia"
        return oneTimeNotification(
            id: "\(identifierPrefix)task.\(task.id.uuidString).due",
            title: "Compito in scadenza",
            subtitle: "\(assignedName) · \(task.priority.rawValue) priorita",
            body: "\(task.title) · \(TaskDueDateText.string(from: dueDate))",
            date: dueDate,
            calendar: calendar,
            kind: .task,
            priority: FiloNotificationPriority(taskPriority: task.priority, status: nil),
            threadIdentifier: "filocura.tasks",
            relatedItemID: task.id,
            memberName: assignedName,
            meta: task.comments.first ?? "Da completare entro la scadenza.",
            primaryActionTitle: "Completa",
            secondaryActionTitle: "Apri"
        )
    }

    /// Promemoria di scadenza documento: 30 e 7 giorni prima, piu il giorno
    /// stesso, sempre alle 9:00.
    private static func documentExpirySchedule(for document: PersonDocument, now: Date, calendar: Calendar) -> [FiloScheduledNotification] {
        guard let expiryDate = document.expiryDate else { return [] }

        return [30, 7, 0].compactMap { daysBefore -> FiloScheduledNotification? in
            guard let reminderDay = calendar.date(byAdding: .day, value: -daysBefore, to: calendar.startOfDay(for: expiryDate)),
                  let reminderDate = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: reminderDay),
                  reminderDate > now else {
                return nil
            }

            let whenText = daysBefore == 0 ? "scade oggi" : "scade tra \(daysBefore) giorni"
            return oneTimeNotification(
                id: "\(identifierPrefix)document.\(document.id.uuidString).expiry\(daysBefore)",
                title: "Documento in scadenza",
                subtitle: document.kind.rawValue,
                body: "\(document.name) \(whenText).",
                date: reminderDate,
                calendar: calendar,
                kind: .task,
                priority: daysBefore == 0 ? .high : .medium,
                threadIdentifier: "filocura.documents",
                relatedItemID: document.id,
                memberName: "Famiglia",
                meta: document.detail,
                primaryActionTitle: "Apri",
                secondaryActionTitle: nil
            )
        }
    }

    private static func oneTimeNotification(
        id: String,
        title: String,
        subtitle: String,
        body: String,
        date: Date,
        calendar: Calendar,
        kind: NotificationKind,
        priority: FiloNotificationPriority,
        threadIdentifier: String,
        relatedItemID: UUID?,
        memberName: String,
        meta: String,
        primaryActionTitle: String,
        secondaryActionTitle: String?
    ) -> FiloScheduledNotification {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return FiloScheduledNotification(
            id: id,
            title: title,
            subtitle: subtitle,
            body: body,
            triggerComponents: components,
            repeats: false,
            kind: kind,
            priority: priority,
            threadIdentifier: threadIdentifier,
            relatedItemID: relatedItemID,
            memberName: memberName,
            meta: meta,
            primaryActionTitle: primaryActionTitle,
            secondaryActionTitle: secondaryActionTitle
        )
    }

    private static func notificationSortDate(_ notification: FiloScheduledNotification, calendar: Calendar) -> Date {
        calendar.date(from: notification.triggerComponents) ?? .distantFuture
    }

    private static func eventDate(for event: CareEvent, now: Date, calendar: Calendar) -> Date? {
        if let scheduledDate = event.scheduledDate {
            let baseDate = calendar.startOfDay(for: scheduledDate)
            guard let time = timeComponents(from: event.timeText) else {
                return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: baseDate)
            }
            return calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: baseDate)
        }

        let normalizedDateText = event.dateText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)

        let baseDate: Date
        if normalizedDateText == "oggi" {
            baseDate = now
        } else if normalizedDateText == "domani" {
            baseDate = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        } else if let parsedDate = medicationBoundaryDate(from: event.dateText, referenceDate: now, fallback: nil, calendar: calendar) {
            baseDate = parsedDate
        } else {
            return nil
        }

        guard let time = timeComponents(from: event.timeText) else {
            return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: baseDate)
        }
        return calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: baseDate)
    }

    private static func timeComponents(from text: String) -> (hour: Int, minute: Int)? {
        guard let range = text.range(of: #"\d{1,2}[:.]\d{2}"#, options: .regularExpression) else {
            return nil
        }
        let value = String(text[range]).replacingOccurrences(of: ".", with: ":")
        let parts = value.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return (min(max(parts[0], 0), 23), min(max(parts[1], 0), 59))
    }

    private static func medicationBoundaryDate(from text: String, referenceDate: Date, fallback: Date?, calendar: Calendar) -> Date? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty,
              normalized.localizedCaseInsensitiveContains("continuativa") == false,
              normalized.localizedCaseInsensitiveContains("confermare") == false else {
            return fallback
        }

        let lowered = normalized.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        if lowered.contains("oggi") {
            return referenceDate
        }
        if lowered.contains("domani") {
            return calendar.date(byAdding: .day, value: 1, to: referenceDate)
        }

        for format in ["dd/MM/yyyy", "d/M/yyyy", "d MMM yyyy", "d MMMM yyyy", "d MMM", "d MMMM"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "it_IT")
            formatter.dateFormat = format
            formatter.defaultDate = referenceDate
            if let date = formatter.date(from: normalized) {
                return date
            }
        }

        return fallback
    }

    private static func notificationDateKey(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return [
            components.year,
            components.month,
            components.day,
            components.hour,
            components.minute
        ]
        .compactMap { $0 }
        .map(String.init)
        .joined(separator: "-")
    }

    private static func weekdayComponents(from frequency: String) -> [Int] {
        let normalized = frequency.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        if normalized.contains("ogni giorno")
            || normalized.contains("tutti i giorni")
            || normalized.contains("quotidian") {
            return []
        }

        let tokens = Set(
            normalized
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { !$0.isEmpty }
        )
        let weekdays: [(tokens: Set<String>, value: Int)] = [
            (["dom", "domenica"], 1),
            (["lun", "lunedi"], 2),
            (["mar", "martedi"], 3),
            (["mer", "mercoledi"], 4),
            (["gio", "giovedi"], 5),
            (["ven", "venerdi"], 6),
            (["sab", "sabato"], 7)
        ]
        let matches = weekdays.compactMap { !$0.tokens.isDisjoint(with: tokens) ? $0.value : nil }
        return Array(Set(matches)).sorted()
    }

    private static func hasEnded(_ endDateText: String, now: Date, calendar: Calendar) -> Bool {
        let normalized = endDateText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty,
              normalized.localizedCaseInsensitiveContains("continuativa") == false,
              normalized.localizedCaseInsensitiveContains("confermare") == false else {
            return false
        }

        guard let date = medicationBoundaryDate(from: normalized, referenceDate: now, fallback: nil, calendar: calendar) else {
            return false
        }
        return calendar.startOfDay(for: date) < calendar.startOfDay(for: now)
    }

    private static var shouldUseSystemNotifications: Bool {
        let process = ProcessInfo.processInfo
        if process.arguments.contains("-uiTestingSkipOnboarding") { return false }
        if process.environment["XCTestConfigurationFilePath"] != nil { return false }
        return true
    }

    private static var authorizationOptions: UNAuthorizationOptions {
        [.alert, .badge, .sound]
    }

    // 5 giorni bastano (lo scheduler risincronizza a ogni apertura) e tengono
    // il piano lontano dal limite iOS di 64 notifiche pendenti: con 14 giorni
    // bastavano 3 terapie (2 notifiche/dose/giorno) per espellere eventi e task.
    private static let medicationLookaheadDays = 5
    private static let minimumTriggerLeadTime: TimeInterval = 12
}

private extension NotificationKind {
    var visualCategoryKey: String {
        switch self {
        case .appointment: "appuntamento"
        case .medication: "farmaco"
        case .task: "compito"
        case .doctorNote: "post"
        case .expense: "spesa"
        }
    }

    var notificationSummaryArgument: String {
        switch self {
        case .appointment: "Appuntamento"
        case .medication: "Farmaco"
        case .task: "Compito"
        case .doctorNote: "Nuovo post"
        case .expense: "Spesa"
        }
    }
}

private extension EventCategory {
    var notificationCategoryTitle: String {
        switch self {
        case .visitaMedica: "Visita medica"
        case .esame: "Esame"
        case .farmaco: "Farmaco"
        case .turnoAssistenza: "Assistenza"
        case .scadenza: "Scadenza"
        case .trasporto: "Trasporto"
        case .altro: "Evento"
        }
    }
}
