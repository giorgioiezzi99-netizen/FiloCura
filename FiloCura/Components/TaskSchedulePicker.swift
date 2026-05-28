import SwiftUI

struct TaskSchedulePicker: View {
    @Binding var selection: Date

    var body: some View {
        FiloCalendarPicker(
            title: "Scadenza",
            selection: $selection,
            displayedComponents: [.date, .hourAndMinute],
            summary: TaskDueDateText.string(from: selection)
        )
    }
}

struct FiloCalendarPicker: View {
    let title: String
    @Binding var selection: Date
    var displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    var summary: String? = nil

    private var showsTime: Bool {
        displayedComponents.contains(.hourAndMinute)
    }

    private var resolvedSummary: String {
        summary ?? (showsTime ? FiloDateText.dateTimeString(from: selection) : FiloDateText.dateString(from: selection))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label(title, systemImage: "calendar")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Spacer()
                Text(resolvedSummary)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(FCTheme.tealSoft))
            }

            DatePicker("Giorno", selection: $selection, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .environment(\.locale, Locale(identifier: "it_IT"))
                .tint(FCTheme.teal)

            if showsTime {
                Divider().overlay(FCTheme.border.opacity(0.45))

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("Orario", systemImage: "clock")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Spacer()
                        DatePicker("Ora esatta", selection: $selection, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .environment(\.locale, Locale(identifier: "it_IT"))
                            .tint(FCTheme.teal)
                    }
                }
            }
        }
    }
}

struct FiloDateText {
    static func date(from text: String, defaultHour: Int = 9, defaultMinute: Int = 0) -> Date {
        let calendar = Calendar.current
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowercased = trimmed.lowercased()
        let baseDate: Date

        if lowercased.localizedCaseInsensitiveContains("domani") {
            baseDate = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        } else if lowercased.localizedCaseInsensitiveContains("ieri") {
            baseDate = calendar.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        } else if lowercased.localizedCaseInsensitiveContains("oggi") || lowercased.localizedCaseInsensitiveContains("ora") {
            baseDate = Date()
        } else if let parsed = parsedItalianDate(from: trimmed) {
            baseDate = parsed
        } else {
            baseDate = Date()
        }

        let time = timeComponents(from: lowercased) ?? (hour: defaultHour, minute: defaultMinute)
        return date(baseDate, settingHour: time.hour, minute: time.minute)
    }

    static func dateString(from date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Oggi"
        }
        if calendar.isDateInTomorrow(date) {
            return "Domani"
        }
        return dateFormatter.string(from: date)
    }

    static func absoluteDateString(from date: Date) -> String {
        absoluteDateFormatter.string(from: date)
    }

    static func dateTimeString(from date: Date) -> String {
        "\(dateString(from: date)), \(timeFormatter.string(from: date))"
    }

    static func date(_ date: Date, settingHour hour: Int, minute: Int) -> Date {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components) ?? date
    }

    private static func parsedItalianDate(from text: String) -> Date? {
        let normalized = text
            .replacingOccurrences(of: ",", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        for formatter in fullDateFormatters {
            if let date = formatter.date(from: normalized) {
                return date
            }
        }

        let lowercased = normalized.lowercased()
        let tokens = lowercased.split(separator: " ")
        let numbers = tokens.compactMap { token -> Int? in
            let digits = token.filter(\.isNumber)
            return digits.isEmpty ? nil : Int(digits)
        }

        guard let day = numbers.first(where: { (1...31).contains($0) }) else {
            return nil
        }

        let currentComponents = Calendar.current.dateComponents([.year], from: Date())
        let month = tokens.compactMap { monthNumbers[String($0)] }.first
        let year = numbers.first(where: { $0 > 31 }) ?? currentComponents.year

        guard let month, let year else { return nil }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return Calendar.current.date(from: components)
    }

    private static func timeComponents(from text: String) -> (hour: Int, minute: Int)? {
        if let range = text.range(of: #"\d{1,2}[:.]\d{2}"#, options: .regularExpression) {
            let value = String(text[range]).replacingOccurrences(of: ".", with: ":")
            let parts = value.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 {
                return (min(max(parts[0], 0), 23), min(max(parts[1], 0), 59))
            }
        }

        if text.localizedCaseInsensitiveContains("sera") {
            return (18, 0)
        }

        if text.localizedCaseInsensitiveContains("pomeriggio") {
            return (14, 30)
        }

        if text.localizedCaseInsensitiveContains("mattina") {
            return (9, 0)
        }

        return nil
    }

    private static let fullDateFormatters: [DateFormatter] = {
        ["d MMM yyyy", "d MMMM yyyy", "dd/MM/yyyy", "d/M/yyyy"].map { format in
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "it_IT")
            formatter.dateFormat = format
            return formatter
        }
    }()

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()

    private static let absoluteDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "dd/MM/yyyy"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let monthNumbers = [
        "gen": 1, "gennaio": 1,
        "feb": 2, "febbraio": 2,
        "mar": 3, "marzo": 3,
        "apr": 4, "aprile": 4,
        "mag": 5, "maggio": 5,
        "giu": 6, "giugno": 6,
        "lug": 7, "luglio": 7,
        "ago": 8, "agosto": 8,
        "set": 9, "sett": 9, "settembre": 9,
        "ott": 10, "ottobre": 10,
        "nov": 11, "novembre": 11,
        "dic": 12, "dicembre": 12
    ]
}

struct TaskDueDateText {
    static func string(for task: CareTask) -> String {
        if let dueDate = task.dueDate {
            return string(from: dueDate)
        }
        return task.dueText
    }

    static func isDueToday(_ task: CareTask, calendar: Calendar = .current) -> Bool {
        if let dueDate = task.dueDate {
            return calendar.isDateInToday(dueDate)
        }

        let dueText = task.dueText.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        if dueText.localizedCaseInsensitiveContains("domani") || dueText.localizedCaseInsensitiveContains("ieri") {
            return false
        }

        let todayWords = [
            "oggi",
            "stamattina",
            "stasera",
            "questo pomeriggio",
            "questa sera"
        ]
        return todayWords.contains { dueText.localizedCaseInsensitiveContains($0) }
    }

    static func defaultDate() -> Date {
        date(Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date(), settingHour: 9, minute: 0)
    }

    static func date(from text: String) -> Date {
        let lowercased = text.lowercased()
        let calendar = Calendar.current
        let baseDate: Date

        if lowercased.localizedCaseInsensitiveContains("domani") {
            baseDate = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        } else if lowercased.localizedCaseInsensitiveContains("oggi") {
            baseDate = Date()
        } else {
            baseDate = defaultDate()
        }

        let time = timeComponents(from: lowercased)
        return FiloDateText.date(baseDate, settingHour: time.hour, minute: time.minute)
    }

    static func string(from date: Date) -> String {
        let calendar = Calendar.current
        let dayText: String

        if calendar.isDateInToday(date) {
            dayText = "Oggi"
        } else if calendar.isDateInTomorrow(date) {
            dayText = "Domani"
        } else {
            dayText = dateFormatter.string(from: date)
        }

        return "\(dayText), \(timeFormatter.string(from: date))"
    }

    static func date(_ date: Date, settingHour hour: Int, minute: Int) -> Date {
        FiloDateText.date(date, settingHour: hour, minute: minute)
    }

    private static func timeComponents(from text: String) -> (hour: Int, minute: Int) {
        if let range = text.range(of: #"\d{1,2}[:.]\d{2}"#, options: .regularExpression) {
            let value = String(text[range]).replacingOccurrences(of: ".", with: ":")
            let parts = value.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 {
                return (min(max(parts[0], 0), 23), min(max(parts[1], 0), 59))
            }
        }

        if text.localizedCaseInsensitiveContains("sera") {
            return (18, 0)
        }

        if text.localizedCaseInsensitiveContains("pomeriggio") {
            return (14, 30)
        }

        return (9, 0)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}
