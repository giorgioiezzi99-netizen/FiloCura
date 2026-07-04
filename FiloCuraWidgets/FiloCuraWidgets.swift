import AppIntents
import SwiftUI
import WidgetKit

private enum FCWidgetPalette {
    static let surface = Color(red: 1.000, green: 0.996, blue: 0.984)
    static let text = Color(red: 0.035, green: 0.055, blue: 0.060)
    static let mutedText = Color(red: 0.290, green: 0.330, blue: 0.350)
    static let border = Color(red: 0.870, green: 0.830, blue: 0.760)
    static let teal = Color(red: 0.000, green: 0.390, blue: 0.365)
    static let tealDark = Color(red: 0.000, green: 0.245, blue: 0.230)
    static let tealSoft = Color(red: 0.840, green: 0.925, blue: 0.905)
    static let coral = Color(red: 0.870, green: 0.260, blue: 0.165)
    static let coralSoft = Color(red: 1.000, green: 0.900, blue: 0.865)
    static let amber = Color(red: 0.910, green: 0.565, blue: 0.055)
    static let amberSoft = Color(red: 1.000, green: 0.925, blue: 0.740)
    static let blue = Color(red: 0.175, green: 0.470, blue: 0.640)
    static let blueSoft = Color(red: 0.875, green: 0.930, blue: 0.960)
}

private enum WidgetSymbol {
    static let farmaco = "pills"
    static let agenda = "calendar"
    static let compito = "checklist"
    static let famiglia = "person.2"
    static let spesa = "eurosign.circle"
    static let altro = "circle.grid.2x2"
}

private enum FiloCuraWidgetShared {
    static let appGroupIdentifier = "group.com.giorgio.iezzi.FiloCura"
    static let snapshotKey = "filocura.widget.snapshot.v1"
    static let actionQueueKey = "filocura.widget.actionQueue.v1"
}

private struct FiloCuraWidgetSnapshot: Codable {
    var generatedAt: Date
    var areaID: String?
    var areaName: String?
    var assistedPersonName: String
    var displayDate: String
    var nextMedication: FiloCuraWidgetMedication?
    var timelineItems: [FiloCuraWidgetTimelineItem]
    var nextAppointment: FiloCuraWidgetAppointment?
    var familyUpdate: FiloCuraWidgetFamilyUpdate?
    var quickCounts: FiloCuraWidgetQuickCounts

    static let fallback = FiloCuraWidgetSnapshot(
        generatedAt: .now,
        areaID: nil,
        areaName: "Cura di Maria",
        assistedPersonName: "Maria Rossi",
        displayDate: "Oggi",
        nextMedication: FiloCuraWidgetMedication(id: nil, name: "Metformina", time: "13:00", status: "Da prendere", isDone: false),
        timelineItems: [
            FiloCuraWidgetTimelineItem(referenceID: nil, time: "08:00", title: "Cardioaspirina", kind: .farmaco, isDone: true, sortValue: 8 * 60),
            FiloCuraWidgetTimelineItem(referenceID: nil, time: "13:00", title: "Metformina", kind: .farmaco, isDone: false, sortValue: 13 * 60),
            FiloCuraWidgetTimelineItem(referenceID: nil, time: "15:30", title: "Visita", kind: .agenda, isDone: false, sortValue: (15 * 60) + 30)
        ],
        nextAppointment: FiloCuraWidgetAppointment(title: "Visita cardiologica", time: "15:30", location: "Villa Salus"),
        familyUpdate: FiloCuraWidgetFamilyUpdate(
            authorInitial: "M",
            authorName: "Marco",
            message: "Marco ha aggiunto una nota",
            updateCount: 2,
            avatarInitials: ["A", "L", "M"],
            extraAvatarCount: 2
        ),
        quickCounts: FiloCuraWidgetQuickCounts(
            medicationTime: "13:00",
            appointmentTime: "15:30",
            taskProgress: FiloCuraWidgetTaskProgress(done: 2, total: 3, open: 1, value: "2/3", detail: "1 aperto"),
            familyUpdateCount: 2
        )
    )
}

private enum FiloCuraWidgetItemKind: String, Codable {
    case farmaco
    case agenda
    case compito
    case famiglia
    case spesa
    case altro

    var symbol: String {
        switch self {
        case .farmaco: WidgetSymbol.farmaco
        case .agenda: WidgetSymbol.agenda
        case .compito: WidgetSymbol.compito
        case .famiglia: WidgetSymbol.famiglia
        case .spesa: WidgetSymbol.spesa
        case .altro: WidgetSymbol.altro
        }
    }

    var tint: Color {
        switch self {
        case .farmaco: FCWidgetPalette.coral
        case .agenda: FCWidgetPalette.amber
        case .compito: FCWidgetPalette.blue
        case .famiglia: FCWidgetPalette.teal
        case .spesa: FCWidgetPalette.teal
        case .altro: FCWidgetPalette.mutedText
        }
    }
}

private struct FiloCuraWidgetMedication: Codable {
    var id: String?
    var name: String
    var time: String
    var status: String
    var isDone: Bool
}

private struct FiloCuraWidgetTimelineItem: Codable {
    var referenceID: String?
    var time: String
    var title: String
    var kind: FiloCuraWidgetItemKind
    var isDone: Bool
    var sortValue: Int
}

private struct FiloCuraWidgetAppointment: Codable {
    var title: String
    var time: String
    var location: String
}

private struct FiloCuraWidgetFamilyUpdate: Codable {
    var authorInitial: String
    var authorName: String
    var message: String
    var updateCount: Int
    var avatarInitials: [String]
    var extraAvatarCount: Int
}

private struct FiloCuraWidgetTaskProgress: Codable {
    var done: Int
    var total: Int
    var open: Int
    var value: String
    var detail: String
}

private struct FiloCuraWidgetQuickCounts: Codable {
    var medicationTime: String
    var appointmentTime: String
    var taskProgress: FiloCuraWidgetTaskProgress
    var familyUpdateCount: Int
}

private struct FiloCuraWidgetAction: Codable, Identifiable {
    var id: UUID
    var createdAt: Date
    var kind: Kind
    var areaID: String?
    var medicationID: String?
    var medicationName: String?
    var medicationTime: String?

    enum Kind: String, Codable {
        case markMedicationTaken
    }
}

private enum FiloCuraWidgetBridge {
    private static let overdueMedicationStatus = "In ritardo"

    static func loadSnapshot() -> FiloCuraWidgetSnapshot {
        let sharedData = sharedDefaults?.data(forKey: FiloCuraWidgetShared.snapshotKey)
        guard let data = sharedData,
              let snapshot = try? JSONDecoder().decode(FiloCuraWidgetSnapshot.self, from: data) else {
            return resolvedSnapshot(.fallback, now: .now)
        }

        return resolvedSnapshot(snapshot, now: .now)
    }

    static func markNextMedicationTaken() {
        var snapshot = loadSnapshot()
        guard let medication = snapshot.nextMedication else { return }

        for index in snapshot.timelineItems.indices where snapshot.timelineItems[index].kind == .farmaco {
            let item = snapshot.timelineItems[index]
            if item.referenceID == medication.id || (item.title == medication.name && item.time == medication.time) {
                snapshot.timelineItems[index].isDone = true
            }
        }

        if let nextMedication = nextMedication(in: snapshot, now: .now) {
            snapshot.nextMedication = nextMedication
            snapshot.quickCounts.medicationTime = nextMedication.time
        } else {
            snapshot.nextMedication = nil
            snapshot.quickCounts.medicationTime = "--"
        }

        save(snapshot)
        enqueue(
            FiloCuraWidgetAction(
                id: UUID(),
                createdAt: .now,
                kind: .markMedicationTaken,
                areaID: snapshot.areaID,
                medicationID: medication.id,
                medicationName: medication.name,
                medicationTime: medication.time
            )
        )
    }

    private static func save(_ snapshot: FiloCuraWidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        sharedDefaults?.set(data, forKey: FiloCuraWidgetShared.snapshotKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func resolvedSnapshot(_ snapshot: FiloCuraWidgetSnapshot, now: Date) -> FiloCuraWidgetSnapshot {
        var snapshot = snapshot
        if let nextMedication = nextMedication(in: snapshot, now: now) {
            snapshot.nextMedication = nextMedication
            snapshot.quickCounts.medicationTime = nextMedication.time
        } else if let currentMedication = snapshot.nextMedication.map({ resolvedMedication($0, now: now) }), !currentMedication.isDone {
            snapshot.nextMedication = currentMedication
            snapshot.quickCounts.medicationTime = currentMedication.time
        } else {
            snapshot.nextMedication = nil
            snapshot.quickCounts.medicationTime = "--"
        }
        return snapshot
    }

    private static func nextMedication(in snapshot: FiloCuraWidgetSnapshot, now: Date) -> FiloCuraWidgetMedication? {
        snapshot.timelineItems
            .filter { $0.kind == .farmaco && !$0.isDone }
            .sorted { medicationTimelineItemPrecedes($0, $1, now: now) }
            .first
            .map { item in
                FiloCuraWidgetMedication(
                    id: item.referenceID,
                    name: item.title,
                    time: item.time,
                    status: medicationStatus(for: item, now: now),
                    isDone: false
                )
            }
    }

    private static func resolvedMedication(_ medication: FiloCuraWidgetMedication, now: Date) -> FiloCuraWidgetMedication {
        var medication = medication
        if medicationIsOverdue(medication, now: now) {
            medication.status = overdueMedicationStatus
        }
        return medication
    }

    private static func medicationStatus(for item: FiloCuraWidgetTimelineItem, now: Date) -> String {
        medicationItemIsOverdue(item, now: now) ? overdueMedicationStatus : "Da prendere"
    }

    private static func medicationTimelineItemPrecedes(_ lhs: FiloCuraWidgetTimelineItem, _ rhs: FiloCuraWidgetTimelineItem, now: Date) -> Bool {
        let lhsRank = medicationTimelineRank(lhs, now: now)
        let rhsRank = medicationTimelineRank(rhs, now: now)
        if lhsRank != rhsRank {
            return lhsRank < rhsRank
        }
        if lhs.sortValue != rhs.sortValue {
            return lhs.sortValue < rhs.sortValue
        }
        return lhs.title < rhs.title
    }

    private static func medicationTimelineRank(_ item: FiloCuraWidgetTimelineItem, now: Date) -> Int {
        if medicationItemIsOverdue(item, now: now) {
            return 0
        }
        if item.sortValue >= sortValue(for: now) {
            return 1
        }
        return 2
    }

    private static func medicationItemIsOverdue(_ item: FiloCuraWidgetTimelineItem, now: Date) -> Bool {
        !item.isDone && item.sortValue < 24 * 60 && item.sortValue <= sortValue(for: now)
    }

    private static func medicationIsOverdue(_ medication: FiloCuraWidgetMedication, now: Date) -> Bool {
        guard !medication.isDone, let medicationSortValue = sortValue(from: medication.time) else { return false }
        return medicationSortValue <= sortValue(for: now)
    }

    private static func sortValue(for date: Date) -> Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return ((components.hour ?? 24) * 60) + (components.minute ?? 0)
    }

    private static func sortValue(from timeText: String) -> Int? {
        let cleaned = timeText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ".", with: ":")
        let parts = cleaned.split(separator: ":")
        guard let hourPart = parts.first else { return nil }
        let hourDigits = hourPart.filter(\.isNumber)
        let minuteDigits = parts.dropFirst().first?.filter(\.isNumber) ?? "0"
        guard let hour = Int(hourDigits), let minute = Int(minuteDigits), (0...23).contains(hour), (0...59).contains(minute) else {
            return nil
        }
        return (hour * 60) + minute
    }

    private static func enqueue(_ action: FiloCuraWidgetAction) {
        var actions = pendingActions()
        actions.append(action)
        guard let data = try? JSONEncoder().encode(actions) else { return }
        sharedDefaults?.set(data, forKey: FiloCuraWidgetShared.actionQueueKey)
    }

    private static func pendingActions() -> [FiloCuraWidgetAction] {
        guard let data = sharedDefaults?.data(forKey: FiloCuraWidgetShared.actionQueueKey) else { return [] }
        return (try? JSONDecoder().decode([FiloCuraWidgetAction].self, from: data)) ?? []
    }

    private static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: FiloCuraWidgetShared.appGroupIdentifier)
    }
}

struct MarkNextMedicationTakenIntent: AppIntent {
    static var title: LocalizedStringResource = "Segna farmaco preso"
    static var description = IntentDescription("Segna il prossimo farmaco come preso.")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        FiloCuraWidgetBridge.markNextMedicationTaken()
        return .result()
    }
}

private enum FiloCuraWidgetKind {
    case prossimoFarmaco
    case oggi
    case agenda
    case famiglia
    case vistaRapida
    case lockFarmaco
    case lockAgenda
    case lockCompiti
}

private enum WidgetDeepLink {
    static func oggi(for snapshot: FiloCuraWidgetSnapshot) -> URL {
        url(for: "oggi", snapshot: snapshot)
    }

    static func farmaci(for snapshot: FiloCuraWidgetSnapshot) -> URL {
        url(for: "farmaci", snapshot: snapshot)
    }

    static func agenda(for snapshot: FiloCuraWidgetSnapshot) -> URL {
        url(for: "agenda", snapshot: snapshot)
    }

    static func famiglia(for snapshot: FiloCuraWidgetSnapshot) -> URL {
        url(for: "famiglia", snapshot: snapshot)
    }

    static func compiti(for snapshot: FiloCuraWidgetSnapshot) -> URL {
        url(for: "compiti", snapshot: snapshot)
    }

    private static func url(for route: String, snapshot: FiloCuraWidgetSnapshot) -> URL {
        var components = URLComponents()
        components.scheme = "filocura"
        components.host = route
        if let areaID = snapshot.areaID, !areaID.isEmpty {
            components.queryItems = [URLQueryItem(name: "area", value: areaID)]
        }
        return components.url ?? URL(string: "filocura://\(route)")!
    }
}

private struct FiloCuraWidgetEntry: TimelineEntry {
    let date: Date
    let kind: FiloCuraWidgetKind
    let snapshot: FiloCuraWidgetSnapshot
}

private struct FiloCuraTimelineProvider: TimelineProvider {
    let kind: FiloCuraWidgetKind

    func placeholder(in context: Context) -> FiloCuraWidgetEntry {
        FiloCuraWidgetEntry(date: .now, kind: kind, snapshot: .fallback)
    }

    func getSnapshot(in context: Context, completion: @escaping (FiloCuraWidgetEntry) -> Void) {
        completion(FiloCuraWidgetEntry(date: .now, kind: kind, snapshot: FiloCuraWidgetBridge.loadSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FiloCuraWidgetEntry>) -> Void) {
        let entry = FiloCuraWidgetEntry(date: .now, kind: kind, snapshot: FiloCuraWidgetBridge.loadSnapshot())
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60))))
    }
}

@main
struct FiloCuraWidgetsBundle: WidgetBundle {
    var body: some Widget {
        FiloCuraProssimoFarmacoWidget()
        FiloCuraOggiWidget()
        FiloCuraAgendaWidget()
        FiloCuraFamigliaWidget()
        FiloCuraVistaRapidaWidget()
        FiloCuraLockFarmacoWidget()
        FiloCuraLockAgendaWidget()
        FiloCuraLockCompitiWidget()
    }
}

private struct FiloCuraProssimoFarmacoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FiloCura.ProssimoFarmaco", provider: FiloCuraTimelineProvider(kind: .prossimoFarmaco)) { entry in
            ProssimoFarmacoWidgetView(entry: entry)
        }
        .configurationDisplayName("Prossimo farmaco")
        .description("Mostra il prossimo farmaco da prendere.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

private struct FiloCuraOggiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FiloCura.Oggi", provider: FiloCuraTimelineProvider(kind: .oggi)) { entry in
            OggiWidgetView(entry: entry)
        }
        .configurationDisplayName("Oggi")
        .description("Timeline della giornata in formato piccolo o medio.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

private struct FiloCuraAgendaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FiloCura.Agenda", provider: FiloCuraTimelineProvider(kind: .agenda)) { entry in
            AgendaWidgetView(entry: entry)
        }
        .configurationDisplayName("Agenda")
        .description("Mostra il prossimo appuntamento.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

private struct FiloCuraFamigliaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FiloCura.Famiglia", provider: FiloCuraTimelineProvider(kind: .famiglia)) { entry in
            FamigliaWidgetView(entry: entry)
        }
        .configurationDisplayName("Famiglia")
        .description("Mostra gli ultimi aggiornamenti familiari in formato piccolo.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

private struct FiloCuraVistaRapidaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FiloCura.VistaRapida", provider: FiloCuraTimelineProvider(kind: .vistaRapida)) { entry in
            VistaRapidaWidgetView(entry: entry)
        }
        .configurationDisplayName("Vista rapida")
        .description("Accesso compatto a farmaci, agenda, compiti e famiglia.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

private struct FiloCuraLockFarmacoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FiloCura.LockFarmaco", provider: FiloCuraTimelineProvider(kind: .lockFarmaco)) { entry in
            LockAccessoryWidgetView(entry: entry, type: .farmaco)
                .widgetURL(WidgetDeepLink.farmaci(for: entry.snapshot))
        }
        .configurationDisplayName("Farmaco")
        .description("Promemoria farmaco per la schermata di blocco.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

private struct FiloCuraLockAgendaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FiloCura.LockAgenda", provider: FiloCuraTimelineProvider(kind: .lockAgenda)) { entry in
            LockAccessoryWidgetView(entry: entry, type: .agenda)
                .widgetURL(WidgetDeepLink.agenda(for: entry.snapshot))
        }
        .configurationDisplayName("Agenda")
        .description("Prossimo appuntamento per la schermata di blocco.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

private struct FiloCuraLockCompitiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FiloCura.LockCompiti", provider: FiloCuraTimelineProvider(kind: .lockCompiti)) { entry in
            LockAccessoryWidgetView(entry: entry, type: .compiti)
                .widgetURL(WidgetDeepLink.compiti(for: entry.snapshot))
        }
        .configurationDisplayName("Compiti")
        .description("Avanzamento dei compiti di oggi.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

private struct ProssimoFarmacoWidgetView: View {
    let entry: FiloCuraWidgetEntry

    private var medication: FiloCuraWidgetMedication? {
        entry.snapshot.nextMedication
    }

    private var hasMedication: Bool {
        medication != nil
    }

    private var isOverdue: Bool {
        let status = medication?.status ?? ""
        return status.localizedCaseInsensitiveContains("ritardo") || status.localizedCaseInsensitiveContains("saltata")
    }

    private var headlineText: String {
        isOverdue ? "Da prendere ora" : "Prossimo farmaco"
    }

    private var headlineColor: Color {
        isOverdue ? FCWidgetPalette.coral : FCWidgetPalette.teal
    }

    private var medicationTitle: String {
        medication?.name ?? "Tutto preso"
    }

    private var medicationDetail: String {
        medication?.time ?? "Oggi"
    }

    private var accent: Color {
        hasMedication ? FCWidgetPalette.coral : FCWidgetPalette.teal
    }

    private var softAccent: Color {
        hasMedication ? FCWidgetPalette.coralSoft : FCWidgetPalette.tealSoft
    }

    var body: some View {
        WidgetSurface {
            VStack(alignment: .leading, spacing: 0) {
                Text(headlineText)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(headlineColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.86)

                Spacer(minLength: 8)

                ZStack {
                    Circle()
                        .fill(softAccent.opacity(hasMedication ? 0.46 : 0.58))
                        .frame(width: 36, height: 36)

                    Image(systemName: WidgetSymbol.farmaco)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(accent)
                        .accessibilityHidden(true)
                }

                Spacer(minLength: 8)

                Text(medicationTitle)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(FCWidgetPalette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(medicationDetail)
                            .font(.system(size: hasMedication ? (isOverdue ? 21 : 24) : 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)

                        if isOverdue {
                            Text("in ritardo")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(FCWidgetPalette.coral)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 8)

                    if hasMedication {
                        Button(intent: MarkNextMedicationTakenIntent()) {
                            CheckIndicator(size: 32)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .widgetURL(WidgetDeepLink.farmaci(for: entry.snapshot))
    }
}

private struct OggiWidgetView: View {
    @Environment(\.widgetFamily) private var family

    let entry: FiloCuraWidgetEntry

    private var items: [TimelineItem] {
        balancedTimelineItems.prefix(3).map { item in
            let overdue = timelineItemIsOverdue(item)
            return TimelineItem(
                time: item.time,
                title: item.title,
                icon: item.kind.symbol,
                tint: item.kind.tint,
                textTint: overdue ? FCWidgetPalette.coral : item.kind.tint,
                isDone: item.isDone,
                isOverdue: overdue
            )
        }
    }

    private var currentSortValue: Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: entry.date)
        return ((components.hour ?? 24) * 60) + (components.minute ?? 0)
    }

    private func timelineItemIsOverdue(_ item: FiloCuraWidgetTimelineItem) -> Bool {
        !item.isDone && item.sortValue < 24 * 60 && item.sortValue <= currentSortValue
    }

    private func timelineItemPrecedes(_ lhs: FiloCuraWidgetTimelineItem, _ rhs: FiloCuraWidgetTimelineItem) -> Bool {
        let lhsRank = timelineRank(lhs)
        let rhsRank = timelineRank(rhs)
        if lhsRank != rhsRank {
            return lhsRank < rhsRank
        }
        if lhs.sortValue != rhs.sortValue {
            return lhs.sortValue < rhs.sortValue
        }
        return lhs.title < rhs.title
    }

    private func timelineRank(_ item: FiloCuraWidgetTimelineItem) -> Int {
        if timelineItemIsOverdue(item) {
            return 0
        }
        if !item.isDone {
            return 1
        }
        return 2
    }

    private var balancedTimelineItems: [FiloCuraWidgetTimelineItem] {
        let allItems = entry.snapshot.timelineItems.sorted { timelineItemPrecedes($0, $1) }
        let activeItems = allItems.filter { !$0.isDone }
        let prioritySource = activeItems.isEmpty ? allItems : activeItems
        let categoryOrder: [FiloCuraWidgetItemKind] = [.farmaco, .agenda, .compito, .spesa, .famiglia, .altro]
        var selected: [FiloCuraWidgetTimelineItem] = []
        var selectedKeys = Set<String>()

        func appendIfNeeded(_ item: FiloCuraWidgetTimelineItem) {
            let key = item.referenceID ?? "\(item.kind.rawValue)-\(item.time)-\(item.title)-\(item.sortValue)"
            guard !selectedKeys.contains(key) else { return }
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

        for item in allItems {
            appendIfNeeded(item)
        }

        return selected
    }

    var body: some View {
        switch family {
        case .systemMedium:
            mediumLayout
        default:
            smallLayout
        }
    }

    private var smallLayout: some View {
        WidgetSurface(horizontalPadding: 13, verticalPadding: 13) {
            VStack(alignment: .leading, spacing: 7) {
                Text("Oggi")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(FCWidgetPalette.text)
                    .lineLimit(1)

                VStack(alignment: .leading, spacing: 3) {
                    if items.isEmpty {
                        Text("Nessun evento oggi")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(FCWidgetPalette.mutedText)
                    } else {
                        ForEach(items) { item in
                            CompactTimelineRow(item: item)
                        }
                    }
                }
            }
        }
        .widgetURL(WidgetDeepLink.oggi(for: entry.snapshot))
    }

    private var mediumLayout: some View {
        WidgetSurface(horizontalPadding: 24, verticalPadding: 18) {
            VStack(alignment: .leading, spacing: 13) {
                HStack(alignment: .center) {
                    Text("Oggi")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(FCWidgetPalette.text)
                }

                VStack(spacing: 0) {
                    if items.isEmpty {
                        Text("Nessun evento oggi")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCWidgetPalette.mutedText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                            TimelineRow(item: item, isFirst: index == 0, isLast: index == items.count - 1)
                        }
                    }
                }
            }
        }
        .widgetURL(WidgetDeepLink.oggi(for: entry.snapshot))
    }
}

private struct AgendaWidgetView: View {
    let entry: FiloCuraWidgetEntry

    private var appointment: FiloCuraWidgetAppointment? {
        entry.snapshot.nextAppointment
    }

    var body: some View {
        WidgetSurface {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    Image(systemName: "calendar")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(FCWidgetPalette.teal)
                        .accessibilityHidden(true)

                    Text("Agenda")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(FCWidgetPalette.teal)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                Text(appointment?.title ?? "Nessuna visita")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(FCWidgetPalette.text)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Text(appointment?.time ?? "Oggi")
                    .font(.system(size: 27, weight: .semibold, design: .rounded))
                    .foregroundStyle(FCWidgetPalette.amber)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                    .padding(.top, 6)

                Spacer(minLength: 10)

                Label(appointment?.location ?? "Luogo da definire", systemImage: "mappin")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FCWidgetPalette.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
        }
        .widgetURL(WidgetDeepLink.agenda(for: entry.snapshot))
    }
}

private struct FamigliaWidgetView: View {
    let entry: FiloCuraWidgetEntry

    private var update: FiloCuraWidgetFamilyUpdate? {
        entry.snapshot.familyUpdate
    }

    var body: some View {
        WidgetSurface(horizontalPadding: 14, verticalPadding: 14) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .center) {
                    Text("Famiglia")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(FCWidgetPalette.teal)
                        .lineLimit(1)

                    Spacer()

                    Image(systemName: "person.3")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(FCWidgetPalette.teal)
                        .accessibilityHidden(true)
                }

                HStack(alignment: .center, spacing: 9) {
                    AvatarCircle(initials: update?.authorInitial ?? "F", tint: FCWidgetPalette.teal, size: 34)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(update?.message ?? "Nessun aggiornamento")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(FCWidgetPalette.text)
                            .lineLimit(2)
                            .minimumScaleFactor(0.78)
                    }

                    Spacer(minLength: 4)
                }

                HStack(spacing: -6) {
                    ForEach(Array((update?.avatarInitials ?? ["A", "L", "M"]).enumerated()), id: \.offset) { item in
                        AvatarCircle(initials: item.element, tint: avatarTint(for: item.offset), size: 26)
                    }
                    if let extraCount = update?.extraAvatarCount, extraCount > 0 {
                        ExtraAvatar(count: extraCount, size: 28)
                    }
                }

                Text(updateCountText)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(FCWidgetPalette.teal)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
        }
        .widgetURL(WidgetDeepLink.famiglia(for: entry.snapshot))
    }

    private var updateCountText: String {
        let count = update?.updateCount ?? 0
        if count == 1 { return "1 aggiornamento" }
        if count > 9 { return "+9 aggiornamenti" }
        return "\(count) aggiornamenti"
    }

    private func avatarTint(for index: Int) -> Color {
        switch index % 3 {
        case 0: FCWidgetPalette.amber
        case 1: FCWidgetPalette.coral
        default: FCWidgetPalette.teal
        }
    }
}

private struct VistaRapidaWidgetView: View {
    let entry: FiloCuraWidgetEntry

    private var items: [QuickWidgetAction] {
        [
            QuickWidgetAction(title: "Farmaci", value: medicationBadge, icon: WidgetSymbol.farmaco, tint: FCWidgetPalette.coral, softTint: FCWidgetPalette.coralSoft, url: WidgetDeepLink.farmaci(for: entry.snapshot)),
            QuickWidgetAction(title: "Agenda", value: entry.snapshot.quickCounts.appointmentTime, icon: WidgetSymbol.agenda, tint: FCWidgetPalette.amber, softTint: FCWidgetPalette.amberSoft, url: WidgetDeepLink.agenda(for: entry.snapshot)),
            QuickWidgetAction(title: "Compiti", value: entry.snapshot.quickCounts.taskProgress.value, icon: WidgetSymbol.compito, tint: FCWidgetPalette.blue, softTint: FCWidgetPalette.blueSoft, url: WidgetDeepLink.compiti(for: entry.snapshot)),
            QuickWidgetAction(title: "Famiglia", value: familyUpdateBadge, icon: WidgetSymbol.famiglia, tint: FCWidgetPalette.teal, softTint: FCWidgetPalette.tealSoft, url: WidgetDeepLink.famiglia(for: entry.snapshot))
        ]
    }

    private var medicationBadge: String {
        let value = entry.snapshot.quickCounts.medicationTime
        return value == "--" ? "Ok" : value
    }

    private var familyUpdateBadge: String {
        let count = entry.snapshot.quickCounts.familyUpdateCount
        if count == 0 { return "0" }
        if count > 9 { return "+9" }
        return "+\(count)"
    }

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        WidgetSurface(horizontalPadding: 13, verticalPadding: 13) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Vista rapida")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(FCWidgetPalette.teal)
                    .lineLimit(1)

                LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                    ForEach(items) { item in
                        Link(destination: item.url) {
                            QuickWidgetActionTile(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .widgetURL(WidgetDeepLink.oggi(for: entry.snapshot))
    }
}

private enum LockAccessoryType: Equatable {
    case farmaco
    case agenda
    case compiti

    func content(from snapshot: FiloCuraWidgetSnapshot) -> LockAccessoryContent {
        switch self {
        case .farmaco:
            let medication = snapshot.nextMedication
            let title = medication?.time ?? "Oggi"
            let subtitle = medication?.name ?? "Tutto preso"
            let isOverdue = medication?.status.localizedCaseInsensitiveContains("ritardo") == true
            return LockAccessoryContent(
                icon: WidgetSymbol.farmaco,
                title: title,
                subtitle: subtitle,
                footnote: isOverdue ? "In ritardo" : "",
                tint: medication == nil ? FCWidgetPalette.teal : FCWidgetPalette.coral,
                inlineText: "\(title) \(subtitle)"
            )
        case .agenda:
            let appointment = snapshot.nextAppointment
            let title = appointment?.time ?? "--"
            let subtitle = appointment?.title ?? "Nessuna visita"
            return LockAccessoryContent(
                icon: WidgetSymbol.agenda,
                title: title,
                subtitle: subtitle,
                footnote: appointment?.location ?? "",
                tint: FCWidgetPalette.amber,
                inlineText: "\(title) \(subtitle)"
            )
        case .compiti:
            let progress = snapshot.quickCounts.taskProgress
            return LockAccessoryContent(
                icon: WidgetSymbol.compito,
                title: progress.value,
                subtitle: "Compiti oggi",
                footnote: progress.detail,
                tint: FCWidgetPalette.blue,
                inlineText: "\(progress.value) compiti oggi"
            )
        }
    }
}

private struct LockAccessoryContent {
    let icon: String
    let title: String
    let subtitle: String
    let footnote: String
    let tint: Color
    let inlineText: String
}

private struct LockAccessoryWidgetView: View {
    @Environment(\.widgetFamily) private var family

    let entry: FiloCuraWidgetEntry
    let type: LockAccessoryType

    private var content: LockAccessoryContent {
        type.content(from: entry.snapshot)
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                circular
            case .accessoryInline:
                Label(content.inlineText, systemImage: content.icon)
            default:
                rectangular
            }
        }
        .privacySensitive()
    }

    private var rectangular: some View {
        HStack(spacing: 10) {
            Image(systemName: content.icon)
                .font(.system(size: 23, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(content.title)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .lineLimit(1)

                Text(content.subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)

                if !content.footnote.isEmpty {
                    Text(content.footnote)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Circle()
                .fill(content.tint)
                .frame(width: 6, height: 6)
        }
        .containerBackground(for: .widget) {
            Color.clear
        }
    }

    private var circular: some View {
        ZStack {
            Circle()
                .stroke(content.tint.opacity(0.45), lineWidth: 4)

            if type == .compiti {
                Text(content.title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .minimumScaleFactor(0.7)
            } else {
                Image(systemName: content.icon)
                    .font(.system(size: 23, weight: .medium))
            }
        }
        .containerBackground(for: .widget) {
            Color.clear
        }
    }
}

private struct WidgetSurface<Content: View>: View {
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let content: Content

    init(horizontalPadding: CGFloat = 18, verticalPadding: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .privacySensitive()
            .background(FCWidgetPalette.surface)
            .containerBackground(for: .widget) {
                FCWidgetPalette.surface
            }
    }
}

private struct CheckIndicator: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(FCWidgetPalette.teal, lineWidth: 1.5)

            Image(systemName: "checkmark")
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundStyle(FCWidgetPalette.teal)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Completa")
    }
}

private struct TimelineItem: Identifiable {
    let time: String
    let title: String
    let icon: String
    let tint: Color
    let textTint: Color
    let isDone: Bool
    let isOverdue: Bool

    var id: String { "\(time)-\(title)-\(icon)" }
}

private struct CompactTimelineRow: View {
    let item: TimelineItem

    var body: some View {
        HStack(alignment: .center, spacing: 5) {
            Circle()
                .fill(item.isOverdue ? FCWidgetPalette.coral : item.tint)
                .frame(width: 7, height: 7)

            Text(item.time)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(item.textTint)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.88)
                .frame(width: 48, alignment: .leading)

            Image(systemName: item.icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(item.isOverdue ? FCWidgetPalette.coral : item.tint)
                .frame(width: 12)
                .accessibilityHidden(true)

            Text(item.title)
                .font(.system(size: 12, weight: item.isOverdue ? .semibold : .medium))
                .foregroundStyle(FCWidgetPalette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.68)

            if item.isDone {
                Text("✓")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FCWidgetPalette.teal)
                    .accessibilityLabel("Completato")
            } else if item.isOverdue {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(FCWidgetPalette.coral)
                    .accessibilityLabel("In ritardo")
            }
        }
        .frame(height: 24)
    }
}

private struct TimelineRow: View {
    let item: TimelineItem
    let isFirst: Bool
    let isLast: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(isFirst ? Color.clear : FCWidgetPalette.mutedText.opacity(0.35))
                    Rectangle()
                        .fill(isLast ? Color.clear : FCWidgetPalette.mutedText.opacity(0.35))
                }
                .frame(width: 1.5)

                Circle()
                    .fill(item.isOverdue ? FCWidgetPalette.coral : item.tint)
                    .frame(width: 10, height: 10)
            }
            .frame(width: 12, height: 28)

            Text(item.time)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(item.textTint)
                .monospacedDigit()
                .frame(width: 54, alignment: .leading)

            Image(systemName: item.icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(item.isOverdue ? FCWidgetPalette.coral : item.tint)
                .frame(width: 18)
                .accessibilityHidden(true)

            Text(item.title)
                .font(.system(size: 15, weight: item.isOverdue ? .semibold : .medium))
                .foregroundStyle(FCWidgetPalette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            if item.isDone {
                Text("✓")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(FCWidgetPalette.teal)
                    .accessibilityLabel("Completato")
            } else if item.isOverdue {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FCWidgetPalette.coral)
                    .accessibilityLabel("In ritardo")
            }
        }
        .frame(height: 28)
    }
}

private struct AvatarCircle: View {
    let initials: String
    let tint: Color
    let size: CGFloat

    var body: some View {
        Text(initials)
            .font(.system(size: size * 0.40, weight: .semibold, design: .rounded))
            .foregroundStyle(FCWidgetPalette.text)
            .frame(width: size, height: size)
            .background(Circle().fill(tint.opacity(0.18)))
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .overlay(alignment: .bottomTrailing) {
                Circle()
                    .fill(tint)
                    .frame(width: size * 0.22, height: size * 0.22)
                    .offset(x: -1, y: -1)
            }
    }
}

private struct ExtraAvatar: View {
    let count: Int
    var size: CGFloat = 32

    var body: some View {
        Text(count > 9 ? "+9" : "+\(count)")
            .font(.system(size: size * 0.40, weight: .semibold, design: .rounded))
            .foregroundStyle(FCWidgetPalette.mutedText)
            .frame(width: size, height: size)
            .background(Circle().fill(Color.gray.opacity(0.14)))
            .overlay(Circle().stroke(.white, lineWidth: 2))
    }
}

private struct QuickWidgetAction: Identifiable {
    let title: String
    let value: String
    let icon: String
    let tint: Color
    let softTint: Color
    let url: URL

    var id: String { title }
}

private struct QuickWidgetActionTile: View {
    let item: QuickWidgetAction

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: item.icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(item.tint)
                .frame(width: 17, height: 17)
                .background(Circle().fill(item.softTint.opacity(0.46)))
                .accessibilityHidden(true)

            Text(item.value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(item.tint)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.74)

            Text(item.title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(FCWidgetPalette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
        .padding(.horizontal, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 46)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(item.softTint.opacity(0.14))
        )
    }
}
