import SwiftUI
import UniformTypeIdentifiers

// Foglio 'aggiungi rapido' (visita, spesa, nota, compito) con ricevute
// da camera, PDF o scanner. Estratto da DashboardView.

struct QuickActionSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let action: QuickAction

    @State private var title = ""
    @State private var detail = ""
    @State private var amount = ""
    @State private var appointmentDate = FiloDateText.date(Date(), settingHour: 11, minute: 30)
    @State private var expenseDate = Date()
    @State private var taskDueDate = TaskDueDateText.defaultDate()
    @State private var receiptOption: ExpenseReceiptOption = .scan
    @State private var receiptName = ""
    @State private var receiptFileURL: URL?
    @State private var receiptImageData: Data?
    @State private var showReceiptCamera = false
    @State private var showReceiptScanner = false
    @State private var showReceiptPDFImporter = false
    @State private var selectedMember = FiloCuraSeed.annaID
    @State private var selectedCategory: CareCategory = .salute
    @State private var selectedPriority: TaskPriority = .medium

    init(action: QuickAction) {
        self.action = action
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    QuickFormSection {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(fieldTitle)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                            TextField(placeholderTitle, text: $title, axis: action == .note ? .vertical : .horizontal)
                                .font(.system(size: 17, weight: .semibold))
                                .fcInputText()
                                .lineLimit(action == .note ? 2...4 : 1...1)
                        }

                        if action == .expense {
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            HStack {
                                Label("Importo", systemImage: "eurosign.circle")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(FCTheme.text)
                                Spacer()
                                TextField("0,00", text: $amount)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .font(.system(size: 20, weight: .bold, design: .rounded))
                                    .fcInputText()
                                    .frame(width: 120)
                            }
                        } else if action != .note && action != .task {
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            VStack(alignment: .leading, spacing: 8) {
                                Text(detailTitle)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(FCTheme.mutedText)
                                TextField(placeholderDetail, text: $detail, axis: .vertical)
                                    .font(.system(size: 16, weight: .medium))
                                    .fcInputText()
                                    .lineLimit(2...4)
                            }
                        }
                    }

                    if action == .task {
                        QuickFormSection {
                            TaskSchedulePicker(selection: $taskDueDate)
                        }
                    }

                    if action == .appointment {
                        QuickFormSection {
                            FiloCalendarPicker(
                                title: "Data visita",
                                selection: $appointmentDate,
                                displayedComponents: [.date, .hourAndMinute],
                                summary: FiloDateText.dateTimeString(from: appointmentDate)
                            )
                        }
                    }

                    if action == .task || action == .appointment {
                        QuickFormSection {
                            QuickPrioritySelector(selection: $selectedPriority)
                        }
                    }

                    if action == .expense {
                        QuickFormSection {
                            FiloCalendarPicker(
                                title: "Data spesa",
                                selection: $expenseDate,
                                displayedComponents: [.date],
                                summary: FiloDateText.dateString(from: expenseDate)
                            )
                        }

                        ReceiptPickerSection(
                            selectedOption: $receiptOption,
                            receiptName: receiptName,
                            hasAttachment: receiptFileURL != nil || receiptImageData != nil,
                            openCamera: {
                                showReceiptCamera = true
                            },
                            openScanner: {
                                showReceiptScanner = true
                            },
                            openPDF: {
                                showReceiptPDFImporter = true
                            }
                        )
                    }

                    if action == .note {
                        QuickFormSection {
                            Picker("Categoria", selection: $selectedCategory) {
                                ForEach(store.spaceProfile.noteCategories(including: selectedCategory)) { category in
                                    Label(category.rawValue, systemImage: category.symbol).tag(category)
                                }
                            }
                        }
                    }

                    QuickFormSection {
                        HStack {
                            Label(action == .expense ? "Pagato da" : "Responsabile", systemImage: "person.circle")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(FCTheme.text)
                            Spacer()
                            Picker(action == .expense ? "Pagato da" : "Responsabile", selection: $selectedMember) {
                                ForEach(store.members) { member in
                                    Text(member.name).tag(member.id)
                                }
                            }
                            .labelsHidden()
                            .tint(FCTheme.teal)
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, formBottomPadding)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Aggiungi \(action.rawValue.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        save()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(!canSave)
                }
            }
        }
        .presentationDetents(sheetDetents)
        .presentationBackground(FCTheme.background)
        .fullScreenCover(isPresented: $showReceiptCamera) {
            FiloCameraCaptureView { image in
                attachPhotoReceipt(image)
                receiptOption = .photo
            } onCancel: {
                showReceiptCamera = false
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showReceiptPDFImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            handleReceiptPDFImport(result)
        }
        .sheet(isPresented: $showReceiptScanner) {
            receiptScannerSheet
        }
        .onAppear {
            if title.isEmpty {
                title = defaultTitle
                detail = defaultDetail
                selectedCategory = store.spaceProfile.defaultNoteCategory
                selectedMember = store.members.first { $0.id == store.currentUserID }?.id ?? store.members.first?.id ?? selectedMember
            }
        }
    }

    @ViewBuilder
    private var receiptScannerSheet: some View {
        #if canImport(VisionKit)
        if FiloCameraTools.isDocumentScannerAvailable {
            FiloDocumentScannerView { scan in
                attachScannedReceipt(scan)
                receiptOption = .scan
            } onCancel: {
                showReceiptScanner = false
            }
            .ignoresSafeArea()
        } else {
            FiloScannerUnavailableSheet {
                showReceiptScanner = false
            } onCancel: {
                showReceiptScanner = false
            }
        }
        #else
        FiloScannerUnavailableSheet {
            showReceiptScanner = false
        } onCancel: {
            showReceiptScanner = false
        }
        #endif
    }

    private var sheetDetents: Set<PresentationDetent> {
        switch action {
        case .expense:
            [.large]
        case .note:
            [.height(430), .large]
        case .task:
            [.large]
        case .appointment:
            [.large]
        }
    }

    private var formBottomPadding: CGFloat {
        action == .expense ? 78 : 28
    }

    private var fieldTitle: String {
        switch action {
        case .appointment: "Titolo"
        case .expense: "Descrizione"
        case .note: "Messaggio"
        case .task: "Compito"
        }
    }

    private var detailTitle: String {
        switch action {
        case .appointment: "Luogo"
        case .expense: "Note"
        case .note: "Dettaglio"
        case .task: "Scadenza"
        }
    }

    private var placeholderTitle: String {
        switch action {
        case .appointment: "Titolo visita"
        case .expense: "Descrizione spesa"
        case .note: "Aggiornamento"
        case .task: "Titolo compito"
        }
    }

    private var placeholderDetail: String {
        switch action {
        case .appointment: "Studio, ospedale, indirizzo"
        case .expense: "Note"
        case .note: "Scrivi una nota per la famiglia"
        case .task: "Scadenza o commento"
        }
    }

    private var defaultTitle: String {
        switch action {
        case .appointment: ""
        case .expense: ""
        case .note: ""
        case .task: ""
        }
    }

    private var defaultDetail: String {
        switch action {
        case .appointment: ""
        case .expense: ""
        case .note: ""
        case .task: ""
        }
    }

    private func save() {
        switch action {
        case .appointment:
            store.addQuickAppointment(title: title, date: appointmentDate, location: detail, assignedTo: selectedMember, priority: selectedPriority)
        case .expense:
            let normalized = amount.replacingOccurrences(of: ",", with: ".")
            guard let parsedAmount = Double(normalized), parsedAmount > 0 else { return }
            store.addQuickExpense(
                title: title,
                amount: parsedAmount,
                paidBy: selectedMember,
                dateText: expenseDateText,
                date: expenseDate,
                receiptName: resolvedReceiptName,
                receiptFileURL: receiptFileURL,
                receiptImageData: receiptImageData
            )
        case .note:
            store.addQuickNote(message: title, category: selectedCategory)
        case .task:
            store.addQuickTask(title: title, assignee: selectedMember, dueText: TaskDueDateText.string(from: taskDueDate), dueDate: taskDueDate, priority: selectedPriority)
        }
    }

    private var canSave: Bool {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        switch action {
        case .expense:
            guard !trimmedTitle.isEmpty else { return false }
            let normalized = amount.replacingOccurrences(of: ",", with: ".")
            guard let parsedAmount = Double(normalized) else { return false }
            return parsedAmount > 0
        default:
            return !trimmedTitle.isEmpty
        }
    }

    private var expenseDateText: String {
        FiloDateText.dateString(from: expenseDate)
    }

    private var resolvedReceiptName: String {
        guard receiptFileURL != nil || receiptImageData != nil else { return "" }
        let trimmed = receiptName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? receiptOption.fileName : trimmed
    }

    private var receiptBaseName: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedTitle.isEmpty ? "Ricevuta spesa" : "Ricevuta \(trimmedTitle)"
    }

    #if canImport(UIKit)
    private func attachPhotoReceipt(_ image: UIImage) {
        let fileName = "\(receiptBaseName).jpg"
        let saved = FiloDocumentStorage.saveImage(image, preferredName: fileName)
        guard let fileURL = saved.fileURL else {
            showReceiptCamera = false
            return
        }
        receiptName = fileName
        receiptFileURL = fileURL
        receiptImageData = saved.imageData
        showReceiptCamera = false
    }
    #endif

    private func handleReceiptPDFImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        guard let copiedURL = FiloDocumentStorage.copyImportedFile(url) else { return }
        receiptName = copiedURL.lastPathComponent
        receiptFileURL = copiedURL
        receiptImageData = nil
        receiptOption = .pdf
    }

    private func attachScannedReceipt(_ scan: FiloScannedDocument) {
        guard let fileURL = scan.fileURL else {
            showReceiptScanner = false
            return
        }
        receiptName = fileURL.lastPathComponent
        receiptFileURL = fileURL
        receiptImageData = nil
        showReceiptScanner = false
    }

}

struct QuickFormSection<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            content
                .font(.system(size: 16, weight: .medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
    }
}

struct QuickPrioritySelector: View {
    @Binding var selection: TaskPriority

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Priorità", systemImage: "flag.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(FCTheme.text)

            HStack(spacing: 8) {
                ForEach(TaskPriority.allCases, id: \.self) { option in
                    Button {
                        selection = option
                    } label: {
                        Text(option.rawValue)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(option == selection ? .white : FCTheme.taskTint(option))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(option == selection ? FCTheme.taskTint(option) : FCTheme.taskTint(option).opacity(0.12)))
                            .overlay(Capsule().stroke(FCTheme.taskTint(option).opacity(option == selection ? 0 : 0.26), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Priorità \(option.rawValue)")
                }
            }
        }
    }
}

struct ReceiptPickerSection: View {
    @Binding var selectedOption: ExpenseReceiptOption
    let receiptName: String
    let hasAttachment: Bool
    let openCamera: () -> Void
    let openScanner: () -> Void
    let openPDF: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ricevuta")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)

            VStack(spacing: 10) {
                ForEach(ExpenseReceiptOption.allCases) { option in
                    Button {
                        selectedOption = option
                        switch option {
                        case .scan:
                            openScanner()
                        case .photo:
                            openCamera()
                        case .pdf:
                            openPDF()
                        }
                    } label: {
                        HStack(spacing: 12) {
                            FCIconBubble(symbol: option.symbol, tint: option.tint, softTint: option.tint.opacity(0.14), size: 42)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(option.title)
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.text)
                                Text(option.detail)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(FCTheme.mutedText)
                            }
                            Spacer()
                            Image(systemName: selectedOption == option ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(selectedOption == option ? FCTheme.teal : FCTheme.border)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selectedOption == option ? FCTheme.teal.opacity(0.35) : FCTheme.border.opacity(0.45), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            if hasAttachment {
                Label(receiptName.isEmpty ? "Ricevuta pronta" : receiptName, systemImage: "paperclip")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(FCTheme.tealSoft.opacity(0.75)))
            }
        }
        .padding(16)
        .fcCard(radius: 18)
    }
}

enum ExpenseReceiptOption: String, CaseIterable, Identifiable {
    case scan
    case photo
    case pdf

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scan: "Scansiona scontrino"
        case .photo: "Scatta foto"
        case .pdf: "Carica PDF"
        }
    }

    var detail: String {
        switch self {
        case .scan: "Per farmacia, visite o ricevute cartacee"
        case .photo: "Per una foto rapida della ricevuta"
        case .pdf: "Per fatture e documenti digitali"
        }
    }

    var symbol: String {
        switch self {
        case .scan: "doc.viewfinder"
        case .photo: "camera.fill"
        case .pdf: "doc.richtext.fill"
        }
    }

    var tint: Color {
        switch self {
        case .scan: FCTheme.teal
        case .photo: FCTheme.amber
        case .pdf: FCTheme.coral
        }
    }

    var fileName: String {
        switch self {
        case .scan: "scontrino-scansionato.jpg"
        case .photo: "foto-ricevuta.jpg"
        case .pdf: "ricevuta-spesa.pdf"
        }
    }
}

