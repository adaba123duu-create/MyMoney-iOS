import SwiftUI
import SwiftData

struct TransactionsView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Query(sort: \Transaction.date, order: .reverse) private var all: [Transaction]
    @Query private var categories: [FinCategory]
    @State private var search = ""
    @State private var filter: TransactionType?
    @State private var monthFilter: Date?
    @State private var showingMonthPicker = false
    @State private var showingNew = false
    @State private var editing: Transaction?
    @State private var pendingDelete: Transaction?

    private var filtered: [Transaction] {
        all.filter { tx in
            tx.ownerEmail == auth.ownerEmail
            && (filter == nil || tx.type == filter)
            && (monthFilter == nil
                || Calendar.current.isDate(tx.date, equalTo: monthFilter!, toGranularity: .month))
            && (search.isEmpty || tx.title.localizedCaseInsensitiveContains(search)
                || tx.displayCategoryName.localizedCaseInsensitiveContains(search))
        }
    }
    /// Limite de 300, como no web.
    private var mine: [Transaction] { Array(filtered.prefix(300)) }
    private var result: Double { mine.reduce(0) { $0 + $1.signedAmount } }

    /// Agrupa por dia: "Hoje" no dia atual, dd/MM/aaaa nos demais.
    private var grouped: [(title: String, items: [Transaction])] {
        let groups = Dictionary(grouping: mine) { $0.date.startOfDay }
        return groups.keys.sorted(by: >).map { day in
            (title: Calendar.current.isDateInToday(day) ? "Hoje" : day.ddMMyyyy,
             items: groups[day] ?? [])
        }
    }
    private func category(named name: String) -> FinCategory? {
        categories.first { $0.ownerEmail == auth.ownerEmail && $0.name == name }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                filterChips
                    .padding(.horizontal, 20)
                    .padding(.top, 4)

                Text("\(mine.count) movimentações · resultado \(result.brl(hidden: auth.currentUser?.hideValues ?? false))")
                    .font(.mmCaption)
                    .monospacedDigit()
                    .foregroundStyle(Color.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)

                if mine.isEmpty {
                    VStack(spacing: 12) {
                        IconBadge(icon: "arrow.left.arrow.right", color: .accent, size: 52)
                        Text("Nenhuma movimentação encontrada.")
                            .font(.mmBody)
                            .foregroundStyle(Color.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 20)
                } else {
                    List {
                        ForEach(grouped, id: \.title) { group in
                            Section {
                                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, tx in
                                    VStack(spacing: 0) {
                                        Button { editing = tx } label: {
                                            TransactionRow(transaction: tx,
                                                           hidden: auth.currentUser?.hideValues ?? false,
                                                           category: category(named: tx.categoryName))
                                        }
                                        .buttonStyle(.plain)
                                        if index < group.items.count - 1 {
                                            InsetDivider()
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .background(Color.surface)
                                    .premiumRow()
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            pendingDelete = tx
                                        } label: {
                                            Label("Excluir", systemImage: "trash")
                                        }
                                    }
                                }
                            } header: {
                                ListSectionHeader(title: group.title)
                            }
                        }
                        if filtered.count >= 300 {
                            Text("Mostrando as 300 mais recentes. Filtre por mês para ver as anteriores.")
                                .font(.mmCaption)
                                .foregroundStyle(Color.textSecondary)
                                .premiumRow()
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .scrollIndicators(.hidden)
                    .tabBarClearance()
                }
            }
            .navigationTitle("Extrato")
            .toolbarBackground(.hidden, for: .navigationBar)
            .searchable(text: $search, prompt: "Buscar")
            .sheet(isPresented: $showingNew) { TransactionEditorView() }
            .sheet(item: $editing) { TransactionEditorView(transaction: $0) }
            .sheet(isPresented: $showingMonthPicker) {
                MonthFilterView(selection: $monthFilter)
            }
            .confirmationDialog("Excluir movimentação?",
                                isPresented: Binding(get: { pendingDelete != nil },
                                                     set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible) {
                Button("Excluir", role: .destructive) {
                    if let pendingDelete { context.delete(pendingDelete) }
                    try? context.save()
                    pendingDelete = nil
                }
                Button("Cancelar", role: .cancel) { pendingDelete = nil }
            }
        }
    }

    private var filterChips: some View {
        VStack(spacing: 10) {
        HStack(spacing: 8) {
            FilterChip(title: "Tudo", selected: filter == nil) { filter = nil }
            FilterChip(title: "Receitas", icon: "arrow.down.left",
                       selected: filter == .income) { filter = .income }
            FilterChip(title: "Despesas", icon: "arrow.up.right",
                       selected: filter == .expense) { filter = .expense }
            Spacer()
            Button { showingNew = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Color.surfaceRaised, in: Circle())
                    .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Nova movimentação")
        }
            HStack(spacing: 8) {
                Button { showingMonthPicker = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                            .font(.system(size: 12, weight: .semibold))
                        Text(monthFilter.map { "Mês: \($0.monthLongYear)" } ?? "Filtrar por mês")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(monthFilter == nil ? Color.textSecondary : Color.textPrimary)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 40)
                    .background(monthFilter == nil ? Color.surface : Color.surfaceRaised, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                if monthFilter != nil {
                    Button {
                        monthFilter = nil
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .bold))
                            Text("Limpar").font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundStyle(Color.textSecondary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(Color.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
        }
    }
}

// MARK: - Filtro de mês/ano

struct MonthFilterView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: Date?
    @State private var month: Int
    @State private var year: Int

    init(selection: Binding<Date?>) {
        _selection = selection
        let base = selection.wrappedValue ?? Date()
        _month = State(initialValue: Calendar.current.component(.month, from: base))
        _year = State(initialValue: Calendar.current.component(.year, from: base))
    }

    private var years: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        return Array((current - 10)...(current + 1))
    }
    private var monthNames: [String] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        return formatter.monthSymbols.map { $0.capitalized }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 8) {
                            MicroLabel(text: "Mês")
                            Picker("Mês", selection: $month) {
                                ForEach(1...12, id: \.self) { value in
                                    Text(monthNames[value - 1]).tag(value)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassField()
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            MicroLabel(text: "Ano")
                            Picker("Ano", selection: $year) {
                                ForEach(years, id: \.self) { value in
                                    Text(String(value)).tag(value)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassField()
                        }
                    }
                    Button {
                        selection = Calendar.current.date(
                            from: DateComponents(year: year, month: month, day: 1))
                        dismiss()
                    } label: {
                        Text("Filtrar")
                    }
                    .buttonStyle(GradientButtonStyle())
                    Button {
                        selection = nil
                        dismiss()
                    } label: {
                        Text("Limpar filtro")
                    }
                    .buttonStyle(GlassButtonStyle())
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }
            .navigationTitle("Filtrar por mês")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Editor de movimentação

struct TransactionEditorView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var categories: [FinCategory]

    var transaction: Transaction?
    var initialType: TransactionType = .expense

    @State private var title = ""
    @State private var amountText = ""
    @State private var type: TransactionType = .expense
    @State private var categoryName = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var errorMessage: String?
    @State private var confirmingDelete = false
    @FocusState private var focusedField: Field?

    private enum Field { case title, amount, note }

    private var myCategories: [FinCategory] {
        categories.filter { $0.ownerEmail == auth.ownerEmail && $0.isExpense == (type == .expense) }
            .sorted { $0.name < $1.name }
    }
    private var selectedCategory: FinCategory? {
        categories.first { $0.ownerEmail == auth.ownerEmail && $0.name == categoryName }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        PremiumSegmented(
                            options: TransactionType.allCases.map { ($0, $0.rawValue) },
                            selection: $type)

                        LabeledField(label: "Valor") {
                            HStack(spacing: 8) {
                                Text("R$")
                                    .font(.mmHeadline)
                                    .foregroundStyle(Color.textSecondary)
                                TextField("0,00", text: $amountText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .tracking(-0.5)
                                    .monospacedDigit()
                                    .focused($focusedField, equals: .amount)
                            }
                            .glassField(focused: focusedField == .amount)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            MicroLabel(text: type == .income ? "Recebi de" : "Gastei com")
                            ScrollView(.horizontal) {
                                HStack(spacing: 8) {
                                    ForEach(myCategories) { category in
                                        categoryChip(category)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                            .scrollIndicators(.hidden)
                        }

                        LabeledField(label: "Descrição") {
                            TextField("Opcional", text: $title)
                                .focused($focusedField, equals: .title)
                                .glassField(focused: focusedField == .title)
                                .onChange(of: title) { _, newValue in
                                    if newValue.count > 80 { title = String(newValue.prefix(80)) }
                                }
                        }

                        LabeledField(label: "Data") {
                            HStack {
                                Image(systemName: "calendar")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Color.textTertiary)
                                DatePicker("", selection: $date, displayedComponents: .date)
                                    .labelsHidden()
                                    .tint(.accent)
                                Spacer()
                            }
                            .glassField()
                        }

                        LabeledField(label: "Observação (opcional)") {
                            TextField("Detalhes", text: $note)
                                .focused($focusedField, equals: .note)
                                .glassField(focused: focusedField == .note)
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.mmBody)
                                .foregroundStyle(Color.expense)
                        }

                        Button {
                            save()
                        } label: {
                            Text(transaction == nil ? "Salvar movimentação" : "Salvar alterações")
                        }
                        .buttonStyle(GradientButtonStyle())

                        if transaction != nil {
                            Button(role: .destructive) {
                                confirmingDelete = true
                            } label: {
                                Text("Excluir movimentação")
                            }
                            .buttonStyle(GlassButtonStyle())
                            .foregroundStyle(Color.expense)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(transaction == nil ? "Nova movimentação" : "Editar movimentação")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                        .foregroundStyle(Color.textSecondary)
                }
            }
            .onAppear(perform: load)
            .onChange(of: type) { _, _ in
                if selectedCategory?.isExpense != (type == .expense) {
                    categoryName = ""
                }
            }
            .confirmationDialog("Excluir movimentação?",
                                isPresented: $confirmingDelete,
                                titleVisibility: .visible) {
                Button("Excluir", role: .destructive) {
                    if let transaction { context.delete(transaction) }
                    try? context.save()
                    dismiss()
                }
                Button("Cancelar", role: .cancel) {}
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func categoryChip(_ category: FinCategory) -> some View {
        let selected = categoryName == category.name
        let color = Color(hex: category.colorHex)
        return Button {
            Haptics.tap()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                categoryName = category.name
                // O tipo vem da categoria escolhida.
                type = category.isExpense ? .expense : .income
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: category.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(color)
                Text(category.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(selected ? Color.textPrimary : Color.textSecondary)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(selected ? Color.surfaceRaised : Color.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? color.opacity(0.55) : Color.hairline,
                                            lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func load() {
        if let transaction {
            title = transaction.title
            amountText = MoneyParser.fieldText(transaction.amount)
            type = transaction.type
            categoryName = transaction.categoryName
            date = transaction.date
            note = transaction.note
        } else {
            type = initialType
            categoryName = ""
            date = Date()
        }
    }

    private func save() {
        guard let amount = MoneyParser.parse(amountText), amount > 0 else {
            errorMessage = "Digite um valor válido."
            return
        }
        guard let category = selectedCategory else {
            errorMessage = "Escolha uma categoria."
            return
        }
        errorMessage = nil
        Haptics.success()
        let description = title.trimmingCharacters(in: .whitespaces)
        let finalTitle = description.isEmpty ? category.name : description
        let finalType: TransactionType = category.isExpense ? .expense : .income
        if let transaction {
            transaction.title = finalTitle
            transaction.amount = amount
            transaction.typeRaw = finalType.rawValue
            transaction.categoryName = category.name
            transaction.date = date
            transaction.note = note
        } else {
            context.insert(Transaction(ownerEmail: auth.ownerEmail, title: finalTitle, amount: amount,
                                       type: finalType, categoryName: category.name, date: date, note: note))
        }
        try? context.save()
        dismiss()
    }
}
