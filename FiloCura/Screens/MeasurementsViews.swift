import SwiftUI

/// Misure ricorrenti (pressione, peso, glicemia, temperatura) in Bacheca:
/// ultimo valore per tipo, mini-andamento e inserimento rapido.
struct MeasurementsCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    @State private var showEditor = false

    private var trackedKinds: [CareMeasurement.Kind] {
        CareMeasurement.Kind.allCases.filter { !store.measurements(of: $0, limit: 1).isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Misure")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(trackedKinds.isEmpty ? "Pressione, peso e altri valori utili al medico." : "Ultimi valori registrati dalla famiglia.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
                Spacer()
                Button {
                    showEditor = true
                } label: {
                    Label("Aggiungi", systemImage: "plus")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(FCTheme.teal))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aggiungi misura")
            }

            if !trackedKinds.isEmpty {
                VStack(spacing: 10) {
                    ForEach(trackedKinds) { kind in
                        MeasurementKindRow(kind: kind, entries: store.measurements(of: kind))
                    }
                }
            }
        }
        .padding(16)
        .fcCard()
        .sheet(isPresented: $showEditor) {
            MeasurementEditorSheet()
                .environmentObject(store)
        }
    }
}

private struct MeasurementKindRow: View {
    let kind: CareMeasurement.Kind
    let entries: [CareMeasurement]

    private var latest: CareMeasurement? { entries.first }

    var body: some View {
        HStack(spacing: 12) {
            FCIconBubble(symbol: kind.symbol, tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.rawValue)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                if let latest {
                    Text(FiloDateText.dateTimeString(from: latest.recordedAt))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
            }
            Spacer(minLength: 8)

            // Mini andamento: dal più vecchio al più recente.
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(entries.reversed())) { entry in
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(FCTheme.teal.opacity(entry.id == latest?.id ? 0.95 : 0.4))
                        .frame(width: 5, height: barHeight(for: entry))
                }
            }
            .frame(height: 26, alignment: .bottom)

            if let latest {
                Text("\(latest.displayValue) \(kind.unit)")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(minWidth: 80, alignment: .trailing)
            }
        }
        .padding(.vertical, 2)
    }

    private func barHeight(for entry: CareMeasurement) -> CGFloat {
        let values = entries.map(\.value)
        guard let min = values.min(), let max = values.max(), max > min else { return 16 }
        let normalized = (entry.value - min) / (max - min)
        return CGFloat(8 + normalized * 18)
    }
}

private struct MeasurementEditorSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var kind: CareMeasurement.Kind = .pressure
    @State private var valueText = ""
    @State private var secondaryValueText = ""
    @State private var note = ""

    private var parsedValue: Double? {
        Double(valueText.replacingOccurrences(of: ",", with: "."))
    }

    private var parsedSecondaryValue: Double? {
        Double(secondaryValueText.replacingOccurrences(of: ",", with: "."))
    }

    private var canSave: Bool {
        guard let parsedValue, parsedValue > 0 else { return false }
        if kind.usesSecondaryValue {
            guard let parsedSecondaryValue, parsedSecondaryValue > 0 else { return false }
        }
        return true
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Tipo di misura") {
                    Picker("Tipo", selection: $kind) {
                        ForEach(CareMeasurement.Kind.allCases) { kind in
                            Label(kind.rawValue, systemImage: kind.symbol).tag(kind)
                        }
                    }
                }
                Section(kind.usesSecondaryValue ? "Valori (\(kind.unit))" : "Valore (\(kind.unit))") {
                    TextField(kind.usesSecondaryValue ? "Massima, es. 125" : "Es. 70", text: $valueText)
                        .keyboardType(.decimalPad)
                    if kind.usesSecondaryValue {
                        TextField("Minima, es. 78", text: $secondaryValueText)
                            .keyboardType(.decimalPad)
                    }
                }
                Section("Nota (facoltativa)") {
                    TextField("Es. misurata dopo colazione", text: $note)
                }
            }
            .navigationTitle("Nuova misura")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        if let parsedValue {
                            store.addMeasurement(
                                kind: kind,
                                value: parsedValue,
                                secondaryValue: kind.usesSecondaryValue ? parsedSecondaryValue : nil,
                                note: note
                            )
                        }
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
