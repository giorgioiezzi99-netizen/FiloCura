import SwiftUI
import UniformTypeIdentifiers

struct SpeseView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @State private var showAddExpense = false
    @State private var showFilters = false
    @State private var selectedCategory: ExpenseCategory?
    @State private var selectedExpense: Expense?
    @State private var onlyCurrentMonth = false
    @State private var exportItem: FiloExportItem?

    private var visibleExpenses: [Expense] {
        let baseExpenses = onlyCurrentMonth ? store.monthlyExpenses : store.expenses
        guard let selectedCategory else {
            return onlyCurrentMonth ? baseExpenses : Array(baseExpenses.prefix(5))
        }
        return baseExpenses.filter { $0.category == selectedCategory }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Spese")
                                    .font(.system(size: 38, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.tealDark)
                                Text("Costi condivisi e rimborsi")
                                    .font(.system(size: 18, weight: .regular))
                                    .foregroundStyle(FCTheme.mutedText)
                                FiloAreaSwitcherPlacement()
                                    .padding(.top, 8)
                            }
                            Spacer()
                            HStack(spacing: 10) {
                                HeaderIconButton(symbol: "plus") { showAddExpense = true }
                                HeaderIconButton(symbol: "line.3.horizontal.decrease.circle") { showFilters = true }
                                HeaderIconButton(symbol: "square.and.arrow.up") { exportCSV() }
                            }
                        }
                        .padding(.top, 10)

                        if store.expenses.isEmpty {
                            FirstUseTipCard(
                                title: "Tieni traccia della prima spesa",
                                detail: "Aggiungi importo, categoria, chi ha pagato e una ricevuta foto o PDF. I rimborsi restano chiari.",
                                symbol: "wallet.pass.fill",
                                tint: FCTheme.green,
                                actionTitle: "Aggiungi spesa",
                                action: {
                                showAddExpense = true
                                }
                            )
                        }

                        ExpenseSummaryCard {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) {
                                proxy.scrollTo("rimborsi", anchor: .top)
                            }
                        }

                        ExpenseBreakdownCard(selectedCategory: $selectedCategory)

                        SectionTitle(
                            title: expenseListTitle,
                            actionTitle: selectedCategory == nil && !onlyCurrentMonth ? nil : "Tutte"
                        ) {
                            selectedCategory = nil
                            onlyCurrentMonth = false
                        }

                        LazyVStack(spacing: 10) {
                            if visibleExpenses.isEmpty {
                                EmptyExpenseList()
                            } else {
                                ForEach(visibleExpenses) { expense in
                                    Button {
                                        selectedExpense = expense
                                    } label: {
                                        ExpenseRow(expense: expense)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        SectionTitle(title: "Rimborsi da saldare")
                            .id("rimborsi")
                        VStack(spacing: 0) {
                            if store.reimbursements.isEmpty {
                                EmptyReimbursementList()
                            } else {
                                ForEach(store.reimbursements) { reimbursement in
                                    ReimbursementRow(reimbursement: reimbursement)
                                    if reimbursement.id != store.reimbursements.last?.id {
                                        Divider().overlay(FCTheme.border.opacity(0.45)).padding(.leading, 62)
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: FCTheme.cardRadius, style: .continuous).fill(FCTheme.tealSoft))
                        .overlay(RoundedRectangle(cornerRadius: FCTheme.cardRadius, style: .continuous).stroke(FCTheme.teal.opacity(0.12), lineWidth: 1))
                    }
                    .padding(.horizontal, FCTheme.screenPadding)
                    .padding(.bottom, 88)
                }
                .fcKeyboardDismissal()
                .fcScreenBackground()
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showAddExpense) {
            AddExpenseSheet()
                .environmentObject(store)
        }
        .sheet(item: $selectedExpense) { expense in
            ExpenseDetailSheet(expense: expense)
                .environmentObject(store)
        }
        .sheet(isPresented: $showFilters) {
            ExpenseFiltersSheet(
                onlyCurrentMonth: $onlyCurrentMonth,
                selectedCategory: $selectedCategory
            )
            .environmentObject(store)
        }
        .sheet(item: $exportItem) { item in
            FiloShareSheet(items: [item.url])
        }
    }

    private var expenseListTitle: String {
        var title = selectedCategory == nil ? "Ultime spese" : "Spese: \(selectedCategory?.rawValue ?? "")"
        if onlyCurrentMonth {
            title += " · questo mese"
        }
        return title
    }

    /// Esporta tutte le spese della gestione in CSV (per 730/commercialista).
    private func exportCSV() {
        let csv = FiloExport.expensesCSV(store.expenses) { store.memberName(for: $0) }
        guard let url = FiloExport.writeTemporaryFile(named: "filocura-spese.csv", contents: Data(csv.utf8)) else { return }
        exportItem = FiloExportItem(url: url)
    }
}

private struct ExpenseSummaryCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let openReimbursements: () -> Void

    @State private var budget: Double = ExpenseBudget.defaultAmount
    @State private var showBudgetEditor = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Riepilogo mese")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Button {
                        showBudgetEditor = true
                    } label: {
                        HStack(spacing: 4) {
                            Text("Budget famiglia \(budget.euro)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(FCTheme.mutedText)
                            Image(systemName: "pencil")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(FCTheme.teal)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Modifica budget mensile")
                }
                Spacer()
                Image(systemName: "chart.pie.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(FCTheme.green)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(FCTheme.greenSoft))
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .lastTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Speso finora")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        Text(store.monthlyTotal.euro)
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.tealDark)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Residuo")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        Text(max(0.0, budget - store.monthlyTotal).euro)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.green)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }

                ProgressView(value: min(store.monthlyTotal / budget, 1))
                    .tint(store.monthlyTotal > budget ? FCTheme.coral : FCTheme.teal)
                    .scaleEffect(x: 1, y: 1.35, anchor: .center)

                HStack(spacing: 8) {
                    ExpenseSummaryPill(title: "\(store.monthlyExpenses.count) spese nel mese", symbol: "list.bullet.rectangle", tint: FCTheme.teal)
                    Button(action: openReimbursements) {
                        ExpenseSummaryPill(title: "\(store.pendingReimbursementTotal.euro) rimborsi", symbol: "arrow.clockwise", tint: FCTheme.amber)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Rimborsi \(store.pendingReimbursementTotal.euro)")
                    Spacer(minLength: 0)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.tealSoft.opacity(0.75)))
        }
        .padding(16)
        .fcCard()
        .onAppear {
            budget = ExpenseBudget.amount(forAreaID: store.selectedAreaID)
        }
        .onChange(of: store.selectedAreaID) { _, newAreaID in
            budget = ExpenseBudget.amount(forAreaID: newAreaID)
        }
        .sheet(isPresented: $showBudgetEditor) {
            ExpenseBudgetEditorSheet(budget: budget) { newBudget in
                budget = newBudget
                ExpenseBudget.setAmount(newBudget, forAreaID: store.selectedAreaID)
            }
        }
    }
}

enum ExpenseBudget {
    static let defaultAmount: Double = 700

    private static func key(forAreaID areaID: UUID) -> String {
        "filocura.monthlyBudget.\(areaID.uuidString)"
    }

    static func amount(forAreaID areaID: UUID, defaults: UserDefaults = .standard) -> Double {
        let stored = defaults.double(forKey: key(forAreaID: areaID))
        return stored > 0 ? stored : defaultAmount
    }

    static func setAmount(_ amount: Double, forAreaID areaID: UUID, defaults: UserDefaults = .standard) {
        guard amount > 0 else { return }
        defaults.set(amount, forKey: key(forAreaID: areaID))
    }
}

private struct ExpenseBudgetEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    let budget: Double
    let onSave: (Double) -> Void
    @State private var budgetText = ""

    private var parsedBudget: Double? {
        let normalized = budgetText.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value > 0 else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Budget mensile della gestione") {
                    HStack {
                        TextField("700", text: $budgetText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                        Text("€")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(FCTheme.mutedText)
                    }
                    Text("Serve solo come riferimento per la barra del riepilogo. Ogni gestione ha il suo budget.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
            }
            .navigationTitle("Budget mese")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        if let parsedBudget {
                            onSave(parsedBudget)
                        }
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(parsedBudget == nil)
                }
            }
            .onAppear {
                budgetText = budget.truncatingRemainder(dividingBy: 1) == 0
                    ? String(Int(budget))
                    : String(budget)
            }
        }
        .presentationDetents([.height(280), .medium])
    }
}

private struct ExpenseSummaryPill: View {
    let title: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.text)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Capsule().fill(tint.opacity(0.12)))
        .overlay(Capsule().stroke(tint.opacity(0.18), lineWidth: 1))
    }
}

private struct ExpenseFiltersSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @Binding var onlyCurrentMonth: Bool
    @Binding var selectedCategory: ExpenseCategory?

    var body: some View {
        NavigationStack {
            Form {
                Section("Periodo") {
                    Toggle("Solo questo mese", isOn: $onlyCurrentMonth)
                }
                Section("Categoria") {
                    Button {
                        selectedCategory = nil
                    } label: {
                        HStack {
                            Label("Tutte le categorie", systemImage: "square.grid.2x2")
                                .foregroundStyle(FCTheme.text)
                            Spacer()
                            if selectedCategory == nil {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(FCTheme.teal)
                            }
                        }
                    }
                    ForEach(store.spaceProfile.expenseCategories(including: selectedCategory)) { category in
                        Button {
                            selectedCategory = category
                        } label: {
                            HStack {
                                Label(category.rawValue, systemImage: category.symbol)
                                    .foregroundStyle(FCTheme.text)
                                Spacer()
                                if selectedCategory == category {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(FCTheme.teal)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Filtri spese")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct ExpenseBreakdownCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Binding var selectedCategory: ExpenseCategory?

    private var grouped: [(ExpenseCategory, Double)] {
        let monthlyExpenses = store.monthlyExpenses
        return ExpenseCategory.allCases.compactMap { category in
            let total = monthlyExpenses.filter { $0.category == category }.reduce(0) { $0 + $1.amount }
            return total > 0 ? (category, total) : nil
        }
        .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Categorie")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("Questo mese")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }

                Spacer()

                if selectedCategory != nil {
                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                            selectedCategory = nil
                        }
                    } label: {
                        Text("Tutte")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.teal)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(FCTheme.tealSoft))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(alignment: .top, spacing: 16) {
                DonutChart(data: grouped, total: store.monthlyTotal)
                    .frame(width: 86, height: 86)
                    .padding(.top, 3)

                VStack(spacing: 8) {
                    ForEach(grouped.prefix(5), id: \.0.id) { item in
                        Button {
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                                selectedCategory = selectedCategory == item.0 ? nil : item.0
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(FCTheme.tint(for: item.0))
                                        .frame(width: 9, height: 9)
                                    Text(item.0.rawValue)
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundStyle(FCTheme.text)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.82)
                                    Spacer()
                                    Text(item.1.euro)
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundStyle(FCTheme.text)
                                        .lineLimit(1)
                                }

                                GeometryReader { proxy in
                                    Capsule()
                                        .fill(FCTheme.border.opacity(0.35))
                                        .overlay(alignment: .leading) {
                                            Capsule()
                                                .fill(FCTheme.tint(for: item.0))
                                                .frame(width: proxy.size.width * categoryShare(for: item.1))
                                        }
                                }
                                .frame(height: 6)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(selectedCategory == item.0 ? FCTheme.tealSoft : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .fcCard()
    }

    private func categoryShare(for amount: Double) -> CGFloat {
        guard store.monthlyTotal > 0 else { return 0 }
        return CGFloat(min(amount / store.monthlyTotal, 1))
    }
}

private struct DonutChart: View {
    let data: [(ExpenseCategory, Double)]
    let total: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(FCTheme.border.opacity(0.35), lineWidth: 18)
            ForEach(Array(data.enumerated()), id: \.offset) { index, item in
                Circle()
                    .trim(from: start(for: index), to: end(for: index))
                    .stroke(FCTheme.tint(for: item.0), style: StrokeStyle(lineWidth: 18, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 1) {
                Text(total.euro)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text("totale")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
            }
            .padding(14)
        }
    }

    private func start(for index: Int) -> CGFloat {
        guard total > 0 else { return 0 }
        let previous = data.prefix(index).reduce(0) { $0 + $1.1 }
        return CGFloat(previous / total)
    }

    private func end(for index: Int) -> CGFloat {
        guard total > 0 else { return 0 }
        let current = data.prefix(index + 1).reduce(0) { $0 + $1.1 }
        return CGFloat(current / total)
    }
}

private struct ExpenseRow: View {
    @EnvironmentObject private var store: FiloCuraStore
    let expense: Expense

    var body: some View {
        HStack(alignment: .center, spacing: 13) {
            FCIconBubble(
                symbol: expense.category.symbol,
                tint: FCTheme.tint(for: expense.category),
                softTint: FCTheme.softTint(for: expense.category.eventProxy),
                size: 50
            )

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(expense.title)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)

                    Spacer(minLength: 8)

                    Text(expense.amount.euro)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .lineLimit(1)
                }

                Text("\(expense.dateText) · \(store.memberName(for: expense.paidBy))")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)

                HStack(spacing: 7) {
                    Text(expense.category.rawValue)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.tint(for: expense.category))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(FCTheme.softTint(for: expense.category.eventProxy)))

                    Text(ExpenseSplitText.rowSummary(expense, store: store))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.teal)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Spacer(minLength: 0)
                }
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(FCTheme.mutedText.opacity(0.75))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
    }
}

private struct EmptyExpenseList: View {
    var body: some View {
        HStack(spacing: 12) {
            FCIconBubble(symbol: "tray", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text("Nessuna spesa")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("Cambia categoria o aggiungi una nuova spesa.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
            }
        }
        .padding(16)
    }
}

private struct EmptyReimbursementList: View {
    var body: some View {
        HStack(spacing: 12) {
            FCIconBubble(symbol: "checkmark.circle", tint: FCTheme.green, softTint: FCTheme.surface, size: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text("Nessun rimborso aperto")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("Quando una spesa sara divisa, i rimborsi compariranno qui.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
            }
        }
        .padding(16)
    }
}

private struct ExpenseDetailSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let expense: Expense
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var currentExpense: Expense {
        store.expenses.first(where: { $0.id == expense.id }) ?? expense
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top, spacing: 14) {
                            FCIconBubble(
                                symbol: currentExpense.category.symbol,
                                tint: FCTheme.tint(for: currentExpense.category),
                                softTint: FCTheme.softTint(for: currentExpense.category.eventProxy),
                                size: 58
                            )
                            VStack(alignment: .leading, spacing: 5) {
                                Text(currentExpense.title)
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.text)
                                Text(currentExpense.amount.euro)
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.tealDark)
                            }
                            Spacer()
                        }

                        DetailLine(symbol: "tag", text: currentExpense.category.rawValue)
                        DetailLine(symbol: "calendar", text: currentExpense.dateText)
                        DetailLine(symbol: "person.crop.circle", text: "Pagata da \(store.memberName(for: currentExpense.paidBy))")
                        DetailLine(symbol: "doc.text", text: currentExpense.receiptName)
                        Text(currentExpense.notes)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(18)
                    .fcCard()

                    FiloDocumentPreviewCard(
                        name: currentExpense.receiptName,
                        detail: "Ricevuta collegata a \(currentExpense.title)",
                        fileURL: currentExpense.receiptFileURL,
                        imageData: currentExpense.receiptImageData,
                        tint: FCTheme.tint(for: currentExpense.category)
                    )

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Azioni")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        HStack(spacing: 10) {
                            Button {
                                showEdit = true
                            } label: {
                                Label("Modifica", systemImage: "pencil")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(FCTheme.tealDark)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Capsule().fill(FCTheme.tealSoft))
                            }
                            .buttonStyle(.plain)

                            Button(role: .destructive) {
                                showDeleteConfirm = true
                            } label: {
                                Label("Elimina", systemImage: "trash")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(FCTheme.coral)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Capsule().fill(FCTheme.coral.opacity(0.12)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(18)
                    .fcCard()

                    ExpenseSplitDetailCard(expense: currentExpense)
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Dettaglio spesa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            ExpenseEditSheet(expense: currentExpense)
                .environmentObject(store)
        }
        .confirmationDialog("Eliminare \(currentExpense.title)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina spesa", role: .destructive) {
                store.deleteExpense(currentExpense)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(FCTheme.background)
    }
}

private struct ExpenseSplitDetailCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let expense: Expense

    private var participants: [UUID] {
        ExpenseSplitText.normalized(expense.splitBetween, paidBy: expense.paidBy, members: store.members)
    }

    private var share: Double {
        expense.amount / Double(max(participants.count, 1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                FCIconBubble(
                    symbol: participants.count > 1 ? "person.3.fill" : "person.fill.checkmark",
                    tint: FCTheme.teal,
                    softTint: FCTheme.tealSoft,
                    size: 46
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text("Divisione")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(ExpenseSplitText.detailSummary(expense, store: store))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(spacing: 8) {
                ForEach(participants, id: \.self) { memberID in
                    HStack(spacing: 10) {
                        AvatarView(
                            name: store.memberName(for: memberID),
                            seed: store.members.first(where: { $0.id == memberID })?.avatarSeed ?? "family",
                            size: 34
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.memberName(for: memberID))
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(FCTheme.text)
                            Text(memberID == expense.paidBy ? "Ha anticipato la spesa" : "Quota da rimborsare")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(FCTheme.mutedText)
                        }
                        Spacer()
                        Text(share.euro)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(memberID == expense.paidBy ? FCTheme.green : FCTheme.tealDark)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FCTheme.background.opacity(0.58)))
                }
            }
        }
        .padding(18)
        .fcCard()
    }
}

private enum ExpenseSplitMode: String, CaseIterable, Identifiable {
    case personal = "Solo chi ha pagato"
    case shared = "Condivisa"

    var id: String { rawValue }
}

private struct ExpenseSplitSection: View {
    let amount: Double
    let paidBy: UUID
    let members: [FamilyMember]
    @Binding var mode: ExpenseSplitMode
    @Binding var selectedMembers: Set<UUID>

    private var participants: [FamilyMember] {
        ExpenseSplitText.normalized(Array(selectedMembers), paidBy: paidBy, members: members)
            .compactMap { id in members.first { $0.id == id } }
    }

    private var share: Double {
        amount / Double(max(participants.count, 1))
    }

    var body: some View {
        ExpenseSheetSection(title: "Divisione") {
            Picker("Tipo divisione", selection: $mode) {
                ForEach(ExpenseSplitMode.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .tint(FCTheme.teal)
            .onChange(of: mode) { _, newMode in
                if newMode == .personal {
                    selectedMembers = [paidBy]
                } else {
                    selectedMembers.insert(paidBy)
                }
            }

            Divider().overlay(FCTheme.border.opacity(0.45))

            if mode == .personal {
                ExpenseSplitInfoBox(
                    symbol: "person.fill.checkmark",
                    title: "Nessun rimborso",
                    detail: "La spesa resta registrata come pagata da \(firstName(for: paidBy))."
                )
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Chi partecipa")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(FCTheme.mutedText)

                    ForEach(members) { member in
                        Button {
                            toggle(member.id)
                        } label: {
                            HStack(spacing: 11) {
                                Image(systemName: selectedMembers.contains(member.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(selectedMembers.contains(member.id) ? FCTheme.teal : FCTheme.mutedText.opacity(0.55))
                                AvatarView(name: member.name, seed: member.avatarSeed, size: 32)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(member.name)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(FCTheme.text)
                                    if member.id == paidBy {
                                        Text("Chi ha pagato")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(FCTheme.green)
                                    }
                                }
                                Spacer()
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider().overlay(FCTheme.border.opacity(0.45))

                ExpenseSplitInfoBox(
                    symbol: "arrow.left.arrow.right.circle.fill",
                    title: participants.count > 1 ? "Quota: \(share.euro) a persona" : "Aggiungi almeno un familiare",
                    detail: reimbursementSummary
                )
            }
        }
    }

    private var reimbursementSummary: String {
        guard participants.count > 1 else {
            return "Seleziona chi partecipa per preparare i rimborsi."
        }
        let debtors = participants
            .filter { $0.id != paidBy }
            .map { "\($0.name.components(separatedBy: " ").first ?? $0.name) \(share.euro)" }
        if debtors.isEmpty {
            return "Nessun rimborso necessario."
        }
        return "Da rimborsare a \(firstName(for: paidBy)): \(debtors.joined(separator: ", "))."
    }

    private func toggle(_ memberID: UUID) {
        guard memberID != paidBy else {
            selectedMembers.insert(memberID)
            return
        }
        if selectedMembers.contains(memberID) {
            selectedMembers.remove(memberID)
        } else {
            selectedMembers.insert(memberID)
        }
        selectedMembers.insert(paidBy)
    }

    private func firstName(for memberID: UUID) -> String {
        members.first { $0.id == memberID }?.name.components(separatedBy: " ").first ?? "chi ha pagato"
    }
}

private struct ExpenseSplitInfoBox: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .frame(width: 28, height: 28)
                .background(Circle().fill(FCTheme.tealSoft))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text(detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.tealSoft.opacity(0.58)))
    }
}

private enum ExpenseSplitText {
    static func normalized(_ selected: [UUID], paidBy: UUID, members: [FamilyMember]) -> [UUID] {
        var selectedSet = Set(selected)
        selectedSet.insert(paidBy)
        let ordered = members.map(\.id).filter { selectedSet.contains($0) }
        let missing = selected.filter { !ordered.contains($0) && $0 != paidBy }
        return ordered + missing
    }

    static func rowSummary(_ expense: Expense, store: FiloCuraStore) -> String {
        let participants = normalized(expense.splitBetween, paidBy: expense.paidBy, members: store.members)
        if participants.count <= 1 {
            return "Non condivisa"
        }
        let names = participants
            .filter { $0 != expense.paidBy }
            .map { store.memberName(for: $0).components(separatedBy: " ").first ?? store.memberName(for: $0) }
            .reduce(into: [String]()) { result, name in
                if !result.contains(name) {
                    result.append(name)
                }
            }
        guard !names.isEmpty else { return "Condivisa" }
        if names.count <= 2 {
            return "Condivisa con \(names.joined(separator: ", "))"
        }
        return "Condivisa con \(names.prefix(2).joined(separator: ", ")) +\(names.count - 2)"
    }

    static func detailSummary(_ expense: Expense, store: FiloCuraStore) -> String {
        let participants = normalized(expense.splitBetween, paidBy: expense.paidBy, members: store.members)
        if participants.count <= 1 {
            return "Registrata solo su \(store.memberName(for: expense.paidBy)). Nessun rimborso creato."
        }
        let share = expense.amount / Double(participants.count)
        return "\(participants.count) persone coinvolte, \(share.euro) a testa. I rimborsi sono verso \(store.memberName(for: expense.paidBy))."
    }
}

private struct ReimbursementRow: View {
    @EnvironmentObject private var store: FiloCuraStore
    let reimbursement: Reimbursement

    var body: some View {
        HStack(spacing: 13) {
            AvatarView(name: store.memberName(for: reimbursement.debtor), seed: store.members.first(where: { $0.id == reimbursement.debtor })?.avatarSeed ?? "family", size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(store.memberName(for: reimbursement.debtor).components(separatedBy: " ").first ?? "Qualcuno") deve \(reimbursement.amount.euro) ad \(store.memberName(for: reimbursement.creditor).components(separatedBy: " ").first ?? "famiglia")")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(reimbursement.isPaid ? FCTheme.mutedText : FCTheme.text)
                Text(reimbursement.note)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
            }
            Spacer()
            Button {
                store.toggleReimbursementPaid(reimbursement)
            } label: {
                Label(reimbursement.isPaid ? "Pagato" : "Segna pagato", systemImage: reimbursement.isPaid ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(reimbursement.isPaid ? FCTheme.green : FCTheme.teal)
                    .labelStyle(.titleAndIcon)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(reimbursement.isPaid ? FCTheme.greenSoft : FCTheme.surface))
                    .overlay(Capsule().stroke((reimbursement.isPaid ? FCTheme.green : FCTheme.teal).opacity(0.24), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .opacity(reimbursement.isPaid ? 0.72 : 1)
    }
}

private struct AddExpenseSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var amount = ""
    @State private var expenseDate = Date()
    @State private var paidBy = FiloCuraSeed.annaID
    @State private var splitMode: ExpenseSplitMode = .personal
    @State private var splitBetween: Set<UUID> = [FiloCuraSeed.annaID]
    @State private var category: ExpenseCategory = .pharmacy
    @State private var receiptName = ""
    @State private var notes = ""
    @State private var receiptFileURL: URL?
    @State private var receiptImageData: Data?
    @State private var showReceiptCamera = false
    @State private var showPDFImporter = false
    @State private var showReceiptScanner = false

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedAmount > 0
    }

    private var parsedAmount: Double {
        Double(amount.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var expenseMembers: [FamilyMember] {
        store.members.filter { $0.role != .badante }
    }

    private var resolvedSplitBetween: [UUID] {
        switch splitMode {
        case .personal:
            [paidBy]
        case .shared:
            ExpenseSplitText.normalized(Array(splitBetween), paidBy: paidBy, members: expenseMembers)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    ExpenseSheetSection(title: "Dettagli") {
                        ExpenseTextField(title: "Descrizione", placeholder: "Es. Farmacia Centrale", symbol: "text.alignleft", text: $title)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        ExpenseTextField(title: "Importo", placeholder: "38,90", symbol: "eurosign.circle", text: $amount, keyboard: .decimalPad)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        FiloCalendarPicker(
                            title: "Data spesa",
                            selection: $expenseDate,
                            displayedComponents: [.date],
                            summary: FiloDateText.dateString(from: expenseDate)
                        )
                    }

                    ExpenseSheetSection(title: "Categoria") {
                        Picker("Categoria", selection: $category) {
                            ForEach(store.spaceProfile.expenseCategories(including: category)) { category in
                                Label(category.rawValue, systemImage: category.symbol).tag(category)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Pagata da", selection: $paidBy) {
                            ForEach(store.members.filter { $0.role != .badante }) { member in
                                Text(member.name).tag(member.id)
                            }
                        }
                        .tint(FCTheme.teal)
                    }

                    ExpenseSheetSection(title: "Ricevuta e note") {
                        ExpenseReceiptInput(
                            receiptName: $receiptName,
                            receiptFileURL: receiptFileURL,
                            receiptImageData: receiptImageData,
                            takePhoto: { showReceiptCamera = true },
                            importPDF: { showPDFImporter = true },
                            scanDocument: { showReceiptScanner = true },
                            removeAttachment: {
                                receiptFileURL = nil
                                receiptImageData = nil
                                receiptName = ""
                            }
                        )
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        TextField("Note per la famiglia", text: $notes, axis: .vertical)
                            .font(.system(size: 16, weight: .medium))
                            .fcInputText()
                            .lineLimit(3...5)
                    }

                    ExpenseSplitSection(
                        amount: parsedAmount,
                        paidBy: paidBy,
                        members: expenseMembers,
                        mode: $splitMode,
                        selectedMembers: $splitBetween
                    )
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Nuova spesa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.addQuickExpense(
                            title: title,
                            amount: parsedAmount,
                            paidBy: paidBy,
                            category: category,
                            dateText: FiloDateText.dateString(from: expenseDate),
                            date: expenseDate,
                            receiptName: resolvedReceiptName,
                            notes: notes,
                            splitBetween: resolvedSplitBetween,
                            receiptFileURL: receiptFileURL,
                            receiptImageData: receiptImageData
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(!canSave)
                }
            }
        }
        .onAppear {
            if let currentMember = expenseMembers.first(where: { $0.id == store.currentUserID }) {
                paidBy = currentMember.id
            } else if !expenseMembers.contains(where: { $0.id == paidBy }), let firstMember = expenseMembers.first {
                paidBy = firstMember.id
            }
            splitBetween = [paidBy]
        }
        .onChange(of: paidBy) { _, newValue in
            if splitMode == .personal {
                splitBetween = [newValue]
            } else {
                splitBetween.insert(newValue)
            }
        }
        .fullScreenCover(isPresented: $showReceiptCamera) {
            FiloCameraCaptureView { image in
                attachPhotoReceipt(image)
            } onCancel: {
                showReceiptCamera = false
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showPDFImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            handlePDFImport(result)
        }
        .sheet(isPresented: $showReceiptScanner) {
            receiptScannerSheet
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }

    @ViewBuilder
    private var receiptScannerSheet: some View {
        #if canImport(VisionKit)
        if FiloCameraTools.isDocumentScannerAvailable {
            FiloDocumentScannerView { scan in
                attachScannedReceipt(scan)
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

    private var receiptBaseName: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedTitle.isEmpty ? "Ricevuta spesa" : "Ricevuta \(trimmedTitle)"
    }

    private var resolvedReceiptName: String {
        let trimmed = receiptName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard receiptFileURL != nil || receiptImageData != nil else { return "" }
        return trimmed.isEmpty ? "Ricevuta spesa" : trimmed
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

    private func handlePDFImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        guard let copiedURL = FiloDocumentStorage.copyImportedFile(url) else { return }
        receiptName = copiedURL.lastPathComponent
        receiptFileURL = copiedURL
        receiptImageData = nil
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

private struct ExpenseEditSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let expense: Expense
    @State private var title: String
    @State private var amount: String
    @State private var paidBy: UUID
    @State private var splitMode: ExpenseSplitMode
    @State private var splitBetween: Set<UUID>
    @State private var category: ExpenseCategory
    @State private var expenseDate: Date
    @State private var receiptName: String
    @State private var notes: String
    @State private var receiptFileURL: URL?
    @State private var receiptImageData: Data?
    @State private var receiptAttachmentChanged = false
    @State private var showReceiptCamera = false
    @State private var showPDFImporter = false
    @State private var showReceiptScanner = false

    init(expense: Expense) {
        self.expense = expense
        _title = State(initialValue: expense.title)
        _amount = State(initialValue: expense.amount == floor(expense.amount) ? String(format: "%.0f", expense.amount) : String(format: "%.2f", expense.amount).replacingOccurrences(of: ".", with: ","))
        _paidBy = State(initialValue: expense.paidBy)
        let initialSplit = Set(expense.splitBetween.isEmpty ? [expense.paidBy] : expense.splitBetween)
        _splitMode = State(initialValue: initialSplit.count > 1 ? .shared : .personal)
        _splitBetween = State(initialValue: initialSplit)
        _category = State(initialValue: expense.category)
        _expenseDate = State(initialValue: FiloDateText.date(from: expense.dateText))
        _receiptName = State(initialValue: expense.receiptName)
        _notes = State(initialValue: expense.notes)
        _receiptFileURL = State(initialValue: expense.receiptFileURL)
        _receiptImageData = State(initialValue: expense.receiptImageData)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var parsedAmount: Double {
        Double(amount.replacingOccurrences(of: ",", with: ".")) ?? expense.amount
    }

    private var expenseMembers: [FamilyMember] {
        store.members.filter { $0.role != .badante }
    }

    private var resolvedSplitBetween: [UUID] {
        switch splitMode {
        case .personal:
            [paidBy]
        case .shared:
            ExpenseSplitText.normalized(Array(splitBetween), paidBy: paidBy, members: expenseMembers)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    ExpenseSheetSection(title: "Dettagli") {
                        ExpenseTextField(title: "Descrizione", placeholder: "Es. Farmacia Centrale", symbol: "text.alignleft", text: $title)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        ExpenseTextField(title: "Importo", placeholder: "38,90", symbol: "eurosign.circle", text: $amount, keyboard: .decimalPad)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        FiloCalendarPicker(
                            title: "Data spesa",
                            selection: $expenseDate,
                            displayedComponents: [.date],
                            summary: FiloDateText.dateString(from: expenseDate)
                        )
                    }

                    ExpenseSheetSection(title: "Categoria") {
                        Picker("Categoria", selection: $category) {
                            ForEach(store.spaceProfile.expenseCategories(including: category)) { category in
                                Label(category.rawValue, systemImage: category.symbol).tag(category)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Pagata da", selection: $paidBy) {
                            ForEach(store.members.filter { $0.role != .badante }) { member in
                                Text(member.name).tag(member.id)
                            }
                        }
                        .tint(FCTheme.teal)
                    }

                    ExpenseSplitSection(
                        amount: parsedAmount,
                        paidBy: paidBy,
                        members: expenseMembers,
                        mode: $splitMode,
                        selectedMembers: $splitBetween
                    )

                    ExpenseSheetSection(title: "Ricevuta e note") {
                        ExpenseReceiptInput(
                            receiptName: $receiptName,
                            receiptFileURL: receiptFileURL,
                            receiptImageData: receiptImageData,
                            takePhoto: { showReceiptCamera = true },
                            importPDF: { showPDFImporter = true },
                            scanDocument: { showReceiptScanner = true },
                            removeAttachment: {
                                receiptFileURL = nil
                                receiptImageData = nil
                                receiptAttachmentChanged = true
                            }
                        )
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        TextField("Note per la famiglia", text: $notes, axis: .vertical)
                            .font(.system(size: 16, weight: .medium))
                            .fcInputText()
                            .lineLimit(3...5)
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Modifica spesa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.updateExpense(
                            expenseID: expense.id,
                            title: title,
                            amount: parsedAmount,
                            paidBy: paidBy,
                            category: category,
                            dateText: FiloDateText.dateString(from: expenseDate),
                            date: expenseDate,
                            receiptName: receiptName,
                            notes: notes,
                            splitBetween: resolvedSplitBetween,
                            receiptFileURL: receiptFileURL,
                            receiptImageData: receiptImageData,
                            updateReceiptAttachment: receiptAttachmentChanged
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(!canSave)
                }
            }
        }
        .onAppear {
            if !expenseMembers.contains(where: { $0.id == paidBy }), let firstMember = expenseMembers.first {
                paidBy = firstMember.id
            }
            splitBetween.insert(paidBy)
        }
        .onChange(of: paidBy) { _, newValue in
            if splitMode == .personal {
                splitBetween = [newValue]
            } else {
                splitBetween.insert(newValue)
            }
        }
        .fullScreenCover(isPresented: $showReceiptCamera) {
            FiloCameraCaptureView { image in
                attachPhotoReceipt(image)
            } onCancel: {
                showReceiptCamera = false
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showPDFImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            handlePDFImport(result)
        }
        .sheet(isPresented: $showReceiptScanner) {
            receiptScannerSheet
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }

    @ViewBuilder
    private var receiptScannerSheet: some View {
        #if canImport(VisionKit)
        if FiloCameraTools.isDocumentScannerAvailable {
            FiloDocumentScannerView { scan in
                attachScannedReceipt(scan)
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
        receiptAttachmentChanged = true
        showReceiptCamera = false
    }
    #endif

    private func handlePDFImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        guard let copiedURL = FiloDocumentStorage.copyImportedFile(url) else { return }
        receiptName = copiedURL.lastPathComponent
        receiptFileURL = copiedURL
        receiptImageData = nil
        receiptAttachmentChanged = true
    }

    private func attachScannedReceipt(_ scan: FiloScannedDocument) {
        guard let fileURL = scan.fileURL else {
            showReceiptScanner = false
            return
        }
        receiptName = fileURL.lastPathComponent
        receiptFileURL = fileURL
        receiptImageData = nil
        receiptAttachmentChanged = true
        showReceiptScanner = false
    }
}

private struct ExpenseSheetSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.mutedText)
            content
                .font(.system(size: 16, weight: .medium))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.035), radius: 12, x: 0, y: 6)
    }
}

private struct ExpenseReceiptInput: View {
    @Binding var receiptName: String
    let receiptFileURL: URL?
    let receiptImageData: Data?
    let takePhoto: () -> Void
    let importPDF: () -> Void
    let scanDocument: () -> Void
    let removeAttachment: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExpenseTextField(title: "Ricevuta", placeholder: "Nome file o foto", symbol: "doc.text.viewfinder", text: $receiptName)

            HStack(spacing: 9) {
                ExpenseReceiptAction(title: "Foto", symbol: "camera.fill", tint: FCTheme.green, action: takePhoto)
                ExpenseReceiptAction(title: "PDF", symbol: "doc.fill", tint: FCTheme.coral, action: importPDF)
                ExpenseReceiptAction(title: "Scan", symbol: "doc.viewfinder", tint: FCTheme.teal, action: scanDocument)
            }

            if hasAttachment {
                ExpenseReceiptPreviewLine(
                    name: receiptName,
                    fileURL: receiptFileURL,
                    imageData: receiptImageData,
                    removeAttachment: removeAttachment
                )
            }
        }
    }

    private var hasAttachment: Bool {
        receiptFileURL != nil || receiptImageData != nil
    }
}

private struct ExpenseReceiptAction: View {
    let title: String
    let symbol: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Capsule().fill(tint.opacity(0.12)))
                .overlay(Capsule().stroke(tint.opacity(0.22), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

private struct ExpenseReceiptPreviewLine: View {
    let name: String
    let fileURL: URL?
    let imageData: Data?
    let removeAttachment: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            previewIcon

            VStack(alignment: .leading, spacing: 3) {
                Text(previewTitle)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text(name.isEmpty ? "Ricevuta collegata" : name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
            }

            Spacer()

            Button(action: removeAttachment) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(FCTheme.mutedText)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Rimuovi ricevuta")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FCTheme.tealSoft.opacity(0.55)))
    }

    @ViewBuilder
    private var previewIcon: some View {
        #if canImport(UIKit)
        if let imageData, let image = UIImage(data: imageData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            iconBubble
        }
        #else
        iconBubble
        #endif
    }

    private var iconBubble: some View {
        FCIconBubble(symbol: fileURL == nil ? "photo" : "doc.richtext.fill", tint: FCTheme.teal, softTint: FCTheme.surface, size: 46)
    }

    private var previewTitle: String {
        if imageData != nil {
            return "Foto salvata"
        }
        if fileURL != nil {
            return "PDF salvato"
        }
        return "Ricevuta"
    }
}

private struct ExpenseTextField: View {
    let title: String
    let placeholder: String
    let symbol: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .frame(width: 24, height: 24)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                TextField(placeholder, text: $text)
                    .font(.system(size: 17, weight: .semibold))
                    .keyboardType(keyboard)
                    .fcInputText()
                    .lineLimit(1)
            }
        }
    }
}

private extension ExpenseCategory {
    var eventProxy: EventCategory {
        switch self {
        case .medicines, .pharmacy: .farmaco
        case .privateVisit: .visitaMedica
        case .exams: .esame
        case .assistance: .turnoAssistenza
        case .transport: .trasporto
        case .groceries: .scadenza
        case .other: .altro
        }
    }
}
