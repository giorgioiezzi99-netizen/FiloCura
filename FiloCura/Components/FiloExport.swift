import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Esportazioni locali: CSV delle spese (detrazioni/commercialista) e
/// PDF riassuntivo da portare alla visita medica.
enum FiloExport {
    // MARK: CSV spese

    /// CSV con separatore ';' e decimali con virgola, il formato che
    /// Excel/Numbers italiani aprono senza configurare nulla.
    static func expensesCSV(_ expenses: [Expense], memberName: (UUID) -> String) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "it_IT")
        dateFormatter.dateFormat = "dd/MM/yyyy"

        var rows = ["Data;Titolo;Categoria;Importo;Pagato da;Note"]
        let sorted = expenses.sorted { $0.resolvedDate > $1.resolvedDate }
        for expense in sorted {
            let amount = String(format: "%.2f", expense.amount).replacingOccurrences(of: ".", with: ",")
            let fields = [
                dateFormatter.string(from: expense.resolvedDate),
                csvSafe(expense.title),
                csvSafe(expense.category.rawValue),
                amount,
                csvSafe(memberName(expense.paidBy)),
                csvSafe(expense.notes)
            ]
            rows.append(fields.joined(separator: ";"))
        }
        return rows.joined(separator: "\n")
    }

    private static func csvSafe(_ value: String) -> String {
        let cleaned = value.replacingOccurrences(of: "\n", with: " ")
        guard cleaned.contains(";") || cleaned.contains("\"") else { return cleaned }
        return "\"\(cleaned.replacingOccurrences(of: "\"", with: "\"\""))\""
    }

    static func writeTemporaryFile(named fileName: String, contents: Data) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try contents.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    // MARK: PDF per la visita

    #if canImport(UIKit)
    static func doctorReportPDF(
        person: CarePerson,
        medications: [Medication],
        adherence: [FiloCuraStore.DoseDayAdherence],
        measurements: [CareMeasurement],
        visits: [ClinicalVisit],
        doctorName: (UUID) -> String
    ) -> URL? {
        let pageBounds = CGRect(x: 0, y: 0, width: 595, height: 842) // A4
        let margin: CGFloat = 44
        let contentWidth = pageBounds.width - margin * 2

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "it_IT")
        dateFormatter.dateFormat = "d MMMM yyyy"

        let data = UIGraphicsPDFRenderer(bounds: pageBounds).pdfData { context in
            context.beginPage()
            var y: CGFloat = margin

            func draw(_ text: String, size: CGFloat, bold: Bool = false, color: UIColor = .black, spacingAfter: CGFloat = 6) {
                let font = bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size)
                let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
                let bounding = (text as NSString).boundingRect(
                    with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes,
                    context: nil
                )
                if y + bounding.height > pageBounds.height - margin {
                    context.beginPage()
                    y = margin
                }
                (text as NSString).draw(
                    with: CGRect(x: margin, y: y, width: contentWidth, height: bounding.height),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes,
                    context: nil
                )
                y += bounding.height + spacingAfter
            }

            func section(_ title: String) {
                y += 8
                draw(title.uppercased(), size: 11, bold: true, color: UIColor(red: 0.0, green: 0.45, blue: 0.45, alpha: 1), spacingAfter: 8)
            }

            draw("FiloCura — Scheda per la visita", size: 20, bold: true, spacingAfter: 2)
            draw("Preparata il \(dateFormatter.string(from: Date()))", size: 10, color: .darkGray, spacingAfter: 12)

            section("Persona")
            var personLine = person.name
            if person.age > 0 { personLine += ", \(person.age) anni" }
            personLine += " · \(person.city)"
            draw(personLine, size: 13, bold: true)
            if !person.fiscalCode.isEmpty {
                draw("Codice fiscale: \(person.fiscalCode)", size: 11)
            }
            if !person.summary.isEmpty {
                draw(person.summary, size: 11, color: .darkGray)
            }

            section("Terapie attuali")
            if medications.isEmpty {
                draw("Nessuna terapia registrata.", size: 11, color: .darkGray)
            }
            for medication in medications {
                draw("• \(medication.name) — \(medication.dosage), \(medication.frequency), ore \(medication.timeText)", size: 11)
                if !medication.notes.isEmpty {
                    draw("   \(medication.notes)", size: 10, color: .darkGray)
                }
            }

            let trackedDays = adherence.filter { $0.total > 0 }
            if !trackedDays.isEmpty {
                let taken = trackedDays.reduce(0) { $0 + $1.taken }
                let total = trackedDays.reduce(0) { $0 + $1.total }
                section("Aderenza ultimi 7 giorni")
                draw("\(taken) dosi prese su \(total) registrate (\(Int((Double(taken) / Double(total) * 100).rounded()))%).", size: 11)
            }

            if !measurements.isEmpty {
                section("Ultime misure")
                let measureFormatter = DateFormatter()
                measureFormatter.locale = Locale(identifier: "it_IT")
                measureFormatter.dateFormat = "d MMM, HH:mm"
                for kind in CareMeasurement.Kind.allCases {
                    let entries = measurements.filter { $0.kind == kind }.prefix(3)
                    guard !entries.isEmpty else { continue }
                    let values = entries
                        .map { "\($0.displayValue) (\(measureFormatter.string(from: $0.recordedAt)))" }
                        .joined(separator: ", ")
                    draw("• \(kind.rawValue): \(values) \(kind.unit)", size: 11)
                }
            }

            if !visits.isEmpty {
                section("Ultime visite")
                for visit in visits.prefix(3) {
                    draw("• \(visit.dateText) — \(visit.reason) (\(doctorName(visit.doctorID)))", size: 11)
                    draw("   Diagnosi: \(visit.diagnosis)", size: 10, color: .darkGray)
                    draw("   Prossimi passi: \(visit.nextSteps)", size: 10, color: .darkGray)
                }
            }

            y += 12
            draw("Documento generato da FiloCura sul dispositivo della famiglia. Non sostituisce la documentazione clinica.", size: 8, color: .gray)
        }

        return writeTemporaryFile(named: "filocura-scheda-visita.pdf", contents: data)
    }
    #endif
}

/// Elemento condivisibile per i fogli di export.
struct FiloExportItem: Identifiable {
    let id = UUID()
    let url: URL
}

#if canImport(UIKit)
struct FiloShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
