import Foundation
import WidgetKit

private enum FiloCuraWidgetShared {
    static let appGroupIdentifier = "group.com.giorgio.iezzi.FiloCura"
    static let snapshotKey = "filocura.widget.snapshot.v1"
    static let actionQueueKey = "filocura.widget.actionQueue.v1"
}

struct FiloCuraWidgetSnapshot: Codable {
    var generatedAt: Date
    var assistedPersonName: String
    var displayDate: String
    var nextMedication: FiloCuraWidgetMedication?
    var timelineItems: [FiloCuraWidgetTimelineItem]
    var nextAppointment: FiloCuraWidgetAppointment?
    var familyUpdate: FiloCuraWidgetFamilyUpdate?
    var quickCounts: FiloCuraWidgetQuickCounts
}

enum FiloCuraWidgetItemKind: String, Codable {
    case farmaco
    case agenda
    case compito
    case famiglia
    case spesa
    case altro
}

struct FiloCuraWidgetMedication: Codable {
    var id: String?
    var name: String
    var time: String
    var status: String
    var isDone: Bool
}

struct FiloCuraWidgetTimelineItem: Codable {
    var referenceID: String?
    var time: String
    var title: String
    var kind: FiloCuraWidgetItemKind
    var isDone: Bool
    var sortValue: Int
}

struct FiloCuraWidgetAppointment: Codable {
    var title: String
    var time: String
    var location: String
}

struct FiloCuraWidgetFamilyUpdate: Codable {
    var authorInitial: String
    var authorName: String
    var message: String
    var updateCount: Int
    var avatarInitials: [String]
    var extraAvatarCount: Int
}

struct FiloCuraWidgetTaskProgress: Codable {
    var done: Int
    var total: Int
    var open: Int
    var value: String
    var detail: String
}

struct FiloCuraWidgetQuickCounts: Codable {
    var medicationTime: String
    var appointmentTime: String
    var taskProgress: FiloCuraWidgetTaskProgress
    var familyUpdateCount: Int
}

private struct FiloCuraWidgetAction: Codable, Identifiable {
    var id: UUID
    var createdAt: Date
    var kind: Kind
    var medicationID: String?
    var medicationName: String?
    var medicationTime: String?

    enum Kind: String, Codable {
        case markMedicationTaken
    }
}

enum FiloCuraWidgetBridge {
    static func save(_ snapshot: FiloCuraWidgetSnapshot) {
        do {
            let data = try JSONEncoder().encode(snapshot)
            sharedDefaults?.set(data, forKey: FiloCuraWidgetShared.snapshotKey)
            sharedDefaults?.synchronize()
            UserDefaults.standard.set(data, forKey: FiloCuraWidgetShared.snapshotKey)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            #if DEBUG
            print("FiloCura widget snapshot save failed: \(error)")
            #endif
        }
    }

    fileprivate static func loadPendingActions() -> [FiloCuraWidgetAction] {
        guard let data = sharedDefaults?.data(forKey: FiloCuraWidgetShared.actionQueueKey) else { return [] }
        return (try? JSONDecoder().decode([FiloCuraWidgetAction].self, from: data)) ?? []
    }

    fileprivate static func removePendingActions(ids: Set<UUID>) {
        let remaining = loadPendingActions().filter { !ids.contains($0.id) }
        guard let data = try? JSONEncoder().encode(remaining) else { return }
        sharedDefaults?.set(data, forKey: FiloCuraWidgetShared.actionQueueKey)
        sharedDefaults?.synchronize()
    }

    private static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: FiloCuraWidgetShared.appGroupIdentifier)
    }
}

extension FiloCuraStore {
    func applyPendingWidgetActions() {
        let actions = FiloCuraWidgetBridge.loadPendingActions()
        guard !actions.isEmpty else { return }

        var consumedIDs = Set<UUID>()
        for action in actions {
            switch action.kind {
            case .markMedicationTaken:
                if applyWidgetMedicationTaken(action) {
                    consumedIDs.insert(action.id)
                }
            }
        }

        if !consumedIDs.isEmpty {
            FiloCuraWidgetBridge.removePendingActions(ids: consumedIDs)
            syncWidgetSnapshot()
        }
    }

    func syncWidgetSnapshot(now: Date = Date()) {
        FiloCuraWidgetBridge.save(makeWidgetSnapshot(now: now))
    }

    private func makeWidgetSnapshot(now: Date) -> FiloCuraWidgetSnapshot {
        let nextMedication = nextWidgetMedication(now: now).map {
            FiloCuraWidgetMedication(
                id: $0.id.uuidString,
                name: widgetMedicationTitle($0),
                time: $0.timeText,
                status: widgetMedicationStatus($0, now: now),
                isDone: $0.todayStatus == .taken
            )
        }
        let nextAppointment = nextWidgetAppointment(now: now).map {
            FiloCuraWidgetAppointment(
                title: $0.title,
                time: $0.timeText,
                location: compactLocation($0.location)
            )
        }
        let taskProgress = widgetTaskProgress(now: now)
        let familyUpdate = widgetFamilyUpdate()

        return FiloCuraWidgetSnapshot(
            generatedAt: now,
            assistedPersonName: person.name,
            displayDate: widgetDisplayDate(for: now),
            nextMedication: nextMedication,
            timelineItems: widgetTimelineItems(now: now),
            nextAppointment: nextAppointment,
            familyUpdate: familyUpdate,
            quickCounts: FiloCuraWidgetQuickCounts(
                medicationTime: nextMedication?.time ?? "--",
                appointmentTime: nextAppointment?.time ?? "--",
                taskProgress: taskProgress,
                familyUpdateCount: familyUpdate?.updateCount ?? 0
            )
        )
    }

    private func nextWidgetMedication(now: Date) -> Medication? {
        let notTaken = medications
            .filter { $0.todayStatus != .taken }
            .sorted { widgetSortValue(for: $0.timeText) < widgetSortValue(for: $1.timeText) }

        if let overdueMedication = notTaken.first(where: { widgetMedicationIsOverdue($0, now: now) || $0.todayStatus == .missed }) {
            return overdueMedication
        }

        if let futureMedication = notTaken.first(where: { widgetDate(for: $0.timeText, on: now) >= now }) {
            return futureMedication
        }

        return notTaken.first
    }

    private func widgetTimelineItems(now: Date) -> [FiloCuraWidgetTimelineItem] {
        var items = medications.map { medication in
            FiloCuraWidgetTimelineItem(
                referenceID: medication.id.uuidString,
                time: medication.timeText,
                title: widgetMedicationTitle(medication),
                kind: .farmaco,
                isDone: medication.todayStatus == .taken,
                sortValue: widgetSortValue(for: medication.timeText)
            )
        }

        let eventItems = events
            .filter { isWidgetEventToday($0, now: now) }
            .map { event in
                FiloCuraWidgetTimelineItem(
                    referenceID: event.id.uuidString,
                    time: event.timeText,
                    title: widgetEventTitle(event),
                    kind: widgetKind(for: event),
                    isDone: event.status == .completed,
                    sortValue: widgetSortValue(for: event.timeText)
                )
            }
        items.append(contentsOf: eventItems)

        let taskItems = tasks
            .filter { isWidgetTaskToday($0, now: now) }
            .map { task in
                let sortValue = widgetTaskSortValue(task)
                return FiloCuraWidgetTimelineItem(
                    referenceID: task.id.uuidString,
                    time: widgetTaskTimeText(task, sortValue: sortValue),
                    title: widgetTaskTitle(task),
                    kind: .compito,
                    isDone: task.status == .done,
                    sortValue: sortValue
                )
            }
        items.append(contentsOf: taskItems)

        let sortedItems = items
            .sorted { widgetTimelinePrecedes($0, $1, now: now) }
        return balancedWidgetTimelineItems(sortedItems, limit: 12)
    }

    private func nextWidgetAppointment(now: Date) -> CareEvent? {
        let appointmentEvents = events
            .filter { $0.category == .visitaMedica && $0.status != .completed }
            .sorted { widgetEventDate($0, now: now) < widgetEventDate($1, now: now) }

        if let upcoming = appointmentEvents.first(where: { widgetEventDate($0, now: now) >= now.addingTimeInterval(-60 * 30) }) {
            return upcoming
        }

        return appointmentEvents.first
    }

    private func widgetTaskProgress(now: Date) -> FiloCuraWidgetTaskProgress {
        let todayTasks = tasks.filter { isWidgetTaskToday($0, now: now) }
        let relevantTasks = todayTasks.isEmpty ? tasks.filter { $0.status != .done } : todayTasks
        let total = relevantTasks.count
        let done = relevantTasks.filter { $0.status == .done }.count
        let open = max(total - done, 0)

        return FiloCuraWidgetTaskProgress(
            done: done,
            total: total,
            open: open,
            value: total > 0 ? "\(done)/\(total)" : "0/0",
            detail: total > 0 ? "\(open) aperti" : "Nessun compito"
        )
    }

    private func widgetFamilyUpdate() -> FiloCuraWidgetFamilyUpdate? {
        guard let note = notes.first else { return nil }

        let authorName = memberName(for: note.authorID)
        let firstName = authorName.split(separator: " ").first.map(String.init) ?? authorName
        let avatarInitials = members.prefix(3).map(\.initials)

        return FiloCuraWidgetFamilyUpdate(
            authorInitial: memberInitials(for: note.authorID).prefix(1).uppercased(),
            authorName: firstName,
            message: "\(firstName) ha aggiunto una nota",
            updateCount: notes.count,
            avatarInitials: avatarInitials,
            extraAvatarCount: max(members.count - avatarInitials.count, 0)
        )
    }

    private func widgetDisplayDate(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "d MMMM"
        return formatter.string(from: date)
    }

    private func widgetTimeText(from date: Date?) -> String? {
        guard let date else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func widgetTimeText(from sortValue: Int) -> String {
        guard sortValue < 24 * 60 else { return "" }
        return String(format: "%02d:%02d", sortValue / 60, sortValue % 60)
    }

    private func widgetDate(for timeText: String, on date: Date) -> Date {
        let minutes = widgetSortValue(for: timeText)
        return widgetDate(for: minutes, on: date)
    }

    private func widgetDate(for minutes: Int, on date: Date) -> Date {
        guard minutes < 24 * 60 else { return date }

        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "it_IT")
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = minutes / 60
        components.minute = minutes % 60
        return calendar.date(from: components) ?? date
    }

    private func widgetEventDate(_ event: CareEvent, now: Date) -> Date {
        let baseDate = event.scheduledDate ?? now
        return widgetDate(for: event.timeText, on: baseDate)
    }

    private func widgetSortValue(for date: Date) -> Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return ((components.hour ?? 24) * 60) + (components.minute ?? 0)
    }

    private func widgetSortValue(for timeText: String) -> Int {
        let cleaned = timeText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ".", with: ":")
        let parts = cleaned.split(separator: ":")
        guard let hourPart = parts.first else { return 24 * 60 }

        let hourDigits = hourPart.filter(\.isNumber)
        let minuteDigits = parts.dropFirst().first?.filter(\.isNumber) ?? "0"
        guard let hour = Int(hourDigits), let minute = Int(minuteDigits), (0...23).contains(hour), (0...59).contains(minute) else {
            return 24 * 60
        }

        return hour * 60 + minute
    }

    private func isWidgetEventToday(_ event: CareEvent, now: Date) -> Bool {
        if let scheduledDate = event.scheduledDate {
            return Calendar.current.isDate(scheduledDate, inSameDayAs: now)
        }

        return event.dateText.localizedCaseInsensitiveContains("oggi")
    }

    private func isWidgetTaskToday(_ task: CareTask, now: Date) -> Bool {
        if let dueDate = task.dueDate {
            return Calendar.current.isDate(dueDate, inSameDayAs: now)
        }

        return task.dueText.localizedCaseInsensitiveContains("oggi")
    }

    private func compactLocation(_ location: String) -> String {
        let trimmed = location.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Luogo da definire" }
        return trimmed.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? trimmed
    }

    private func widgetMedicationTitle(_ medication: Medication) -> String {
        let trimmed = medication.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else { return "Farmaco" }
        return trimmed
    }

    private func widgetEventTitle(_ event: CareEvent) -> String {
        let trimmed = event.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? event.category.shortName : trimmed
    }

    private func widgetKind(for event: CareEvent) -> FiloCuraWidgetItemKind {
        .agenda
    }

    private func widgetMedicationStatus(_ medication: Medication, now: Date) -> String {
        if medication.todayStatus == .missed || widgetMedicationIsOverdue(medication, now: now) {
            return "In ritardo"
        }
        return medication.todayStatus.rawValue
    }

    private func widgetMedicationIsOverdue(_ medication: Medication, now: Date) -> Bool {
        guard medication.todayStatus != .taken else { return false }
        return widgetDate(for: medication.timeText, on: now) <= now
    }

    private func widgetTaskTitle(_ task: CareTask) -> String {
        let trimmed = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Compito" : trimmed
    }

    private func widgetTaskSortValue(_ task: CareTask) -> Int {
        if let dueDate = task.dueDate {
            return widgetSortValue(for: dueDate)
        }

        return widgetSortValue(for: task.dueText)
    }

    private func widgetTaskTimeText(_ task: CareTask, sortValue: Int) -> String {
        widgetTimeText(from: task.dueDate) ?? widgetTimeText(from: sortValue)
    }

    private func widgetTimelinePrecedes(_ lhs: FiloCuraWidgetTimelineItem, _ rhs: FiloCuraWidgetTimelineItem, now: Date) -> Bool {
        let lhsRank = widgetTimelineRank(lhs, now: now)
        let rhsRank = widgetTimelineRank(rhs, now: now)
        if lhsRank != rhsRank {
            return lhsRank < rhsRank
        }
        if lhs.sortValue != rhs.sortValue {
            return lhs.sortValue < rhs.sortValue
        }
        return lhs.title < rhs.title
    }

    private func widgetTimelineRank(_ item: FiloCuraWidgetTimelineItem, now: Date) -> Int {
        let itemDate = widgetDate(for: item.sortValue, on: now)
        let activeWindowStart = now.addingTimeInterval(-15 * 60)

        if !item.isDone && itemDate <= now {
            return 0
        }
        if !item.isDone && itemDate >= activeWindowStart {
            return 1
        }
        if !item.isDone {
            return 2
        }
        if itemDate >= activeWindowStart {
            return 3
        }
        return 4
    }

    private func balancedWidgetTimelineItems(_ items: [FiloCuraWidgetTimelineItem], limit: Int) -> [FiloCuraWidgetTimelineItem] {
        let activeItems = items.filter { !$0.isDone }
        let prioritySource = activeItems.isEmpty ? items : activeItems
        let categoryOrder: [FiloCuraWidgetItemKind] = [.farmaco, .agenda, .compito, .spesa, .famiglia, .altro]
        var selected: [FiloCuraWidgetTimelineItem] = []
        var selectedKeys = Set<String>()

        func appendIfNeeded(_ item: FiloCuraWidgetTimelineItem) {
            let key = widgetTimelineKey(for: item)
            guard !selectedKeys.contains(key), selected.count < limit else { return }
            selected.append(item)
            selectedKeys.insert(key)
        }

        if let firstItem = prioritySource.first {
            appendIfNeeded(firstItem)
        }

        for kind in categoryOrder {
            if let item = prioritySource.first(where: { $0.kind == kind }) {
                appendIfNeeded(item)
            }
        }

        for item in prioritySource {
            appendIfNeeded(item)
        }

        for item in items {
            appendIfNeeded(item)
        }

        return selected
    }

    private func widgetTimelineKey(for item: FiloCuraWidgetTimelineItem) -> String {
        item.referenceID ?? "\(item.kind.rawValue)-\(item.time)-\(item.title)-\(item.sortValue)"
    }

    private func applyWidgetMedicationTaken(_ action: FiloCuraWidgetAction) -> Bool {
        if let medicationID = action.medicationID,
           let uuid = UUID(uuidString: medicationID),
           let index = medications.firstIndex(where: { $0.id == uuid }) {
            guard medications[index].todayStatus != .taken else { return true }
            medications[index].todayStatus = .taken
            return true
        }

        guard let medicationName = action.medicationName,
              let medicationTime = action.medicationTime,
              let index = medications.firstIndex(where: {
                  $0.name.caseInsensitiveCompare(medicationName) == .orderedSame && $0.timeText == medicationTime
              }) else {
            return false
        }

        guard medications[index].todayStatus != .taken else { return true }
        medications[index].todayStatus = .taken
        return true
    }
}
