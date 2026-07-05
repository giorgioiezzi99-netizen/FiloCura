import Foundation

/// Orario del giorno tipizzato: l'unico punto che interpreta i `timeText`
/// ("08:00", "8.30", "ore 14:30"...) per store, scheduler e widget bridge.
/// Sostituisce i parser duplicati che erano sparsi in quattro file.
struct FiloTimeOfDay: Equatable, Comparable, Hashable {
    let hour: Int
    let minute: Int

    init?(hour: Int, minute: Int) {
        guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        self.hour = hour
        self.minute = minute
    }

    /// Interpreta un testo che contiene solo un orario ("08:00", "8.30", "8").
    static func parse(_ text: String) -> FiloTimeOfDay? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ".", with: ":")
        let parts = cleaned.split(separator: ":")
        guard let hourPart = parts.first else { return nil }

        let hourDigits = hourPart.filter(\.isNumber)
        let minuteDigits = parts.dropFirst().first?.filter(\.isNumber) ?? "0"
        guard let hour = Int(hourDigits), let minute = Int(minuteDigits) else { return nil }
        return FiloTimeOfDay(hour: hour, minute: minute)
    }

    /// Trova il primo orario dentro un testo piu lungo ("Oggi, 14:30").
    static func firstIn(_ text: String) -> FiloTimeOfDay? {
        guard let range = text.range(of: #"\d{1,2}[:.]\d{2}"#, options: .regularExpression) else {
            return nil
        }
        return parse(String(text[range]))
    }

    /// Valore di ordinamento in minuti; i testi non interpretabili finiscono
    /// in fondo (24h) invece di essere ordinati alfabeticamente.
    static func sortValue(of text: String) -> Int {
        parse(text)?.minutesFromMidnight ?? 24 * 60
    }

    var minutesFromMidnight: Int {
        hour * 60 + minute
    }

    /// Testo normalizzato "HH:mm".
    var text: String {
        String(format: "%02d:%02d", hour, minute)
    }

    /// Normalizza un testo orario se interpretabile, altrimenti lo lascia com'e.
    static func normalized(_ text: String) -> String {
        parse(text)?.text ?? text
    }

    func date(on day: Date, calendar: Calendar = .current) -> Date? {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
    }

    static func < (lhs: FiloTimeOfDay, rhs: FiloTimeOfDay) -> Bool {
        lhs.minutesFromMidnight < rhs.minutesFromMidnight
    }
}
