import SwiftUI

struct TaskSchedulePicker: View {
    @Binding var selection: Date

    private let timeOptions = [
        TaskTimeOption(label: "08:00", detail: "Mattina", symbol: "sunrise.fill", hour: 8, minute: 0),
        TaskTimeOption(label: "10:30", detail: "Meta mattina", symbol: "sun.max.fill", hour: 10, minute: 30),
        TaskTimeOption(label: "14:30", detail: "Pomeriggio", symbol: "sun.max", hour: 14, minute: 30),
        TaskTimeOption(label: "18:00", detail: "Sera", symbol: "sunset.fill", hour: 18, minute: 0),
        TaskTimeOption(label: "21:00", detail: "Notte", symbol: "moon.fill", hour: 21, minute: 0)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Scadenza", systemImage: "calendar")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Spacer()
                Text(TaskDueDateText.string(from: selection))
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

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(timeOptions) { option in
                            Button {
                                withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                    selection = TaskDueDateText.date(selection, settingHour: option.hour, minute: option.minute)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 7) {
                                    HStack(spacing: 6) {
                                        Image(systemName: option.symbol)
                                            .font(.system(size: 13, weight: .bold))
                                        Text(option.label)
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                    }
                                    Text(option.detail)
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .foregroundStyle(isSelected(option) ? .white : FCTheme.tealDark)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 11)
                                .frame(minWidth: 116, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(isSelected(option) ? FCTheme.teal : FCTheme.tealSoft)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(isSelected(option) ? FCTheme.teal : FCTheme.border.opacity(0.55), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func isSelected(_ option: TaskTimeOption) -> Bool {
        let components = Calendar.current.dateComponents([.hour, .minute], from: selection)
        return components.hour == option.hour && components.minute == option.minute
    }
}

struct TaskDueDateText {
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
        return date(baseDate, settingHour: time.hour, minute: time.minute)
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
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components) ?? date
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

private struct TaskTimeOption: Identifiable {
    let label: String
    let detail: String
    let symbol: String
    let hour: Int
    let minute: Int

    var id: String {
        "\(hour)-\(minute)"
    }
}
