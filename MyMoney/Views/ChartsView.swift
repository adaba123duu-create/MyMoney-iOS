import SwiftUI
import SwiftData
import Charts

struct ChartsView: View {
    @EnvironmentObject private var auth: AuthService
    @Query(sort: \Transaction.date) private var all: [Transaction]
    @Query private var categories: [FinCategory]

    // Filtro aplicado (padrão: dia 1 do mês até hoje, todas as categorias)
    @State private var fromDate: Date = Calendar.current.date(
        from: Calendar.current.dateComponents([.year, .month], from: Date())) ?? Date()
    @State private var toDate: Date = Date()
    @State private var categoryFilter: String = ""
    // Rascunho editado nos campos; só vale ao tocar em Aplicar
    @State private var draftFrom: Date = Calendar.current.date(
        from: Calendar.current.dateComponents([.year, .month], from: Date())) ?? Date()
    @State private var draftTo: Date = Date()
    @State private var draftCategory: String = ""
    @State private var showingValues = false

    private var myCategories: [FinCategory] {
        categories.filter { $0.ownerEmail == auth.ownerEmail }.sorted { $0.name < $1.name }
    }
    private var mine: [Transaction] {
        all.filter { $0.ownerEmail == auth.ownerEmail }
    }
    private var periodTransactions: [Transaction] {
        mine.filter {
            $0.date.startOfDay >= fromDate.startOfDay
            && $0.date.startOfDay <= toDate.startOfDay
            && (categoryFilter.isEmpty || $0.categoryName == categoryFilter)
        }
    }
    private func categoryColor(_ name: String, fallbackIndex: Int) -> Color {
        if let category = categories.first(where: { $0.ownerEmail == auth.ownerEmail && $0.name == name }) {
            return Color(hex: category.colorHex)
        }
        if name == "Sem categoria" { return Color(hex: "64748B") }
        return Color.chartPalette[fallbackIndex % Color.chartPalette.count]
    }
    private var expenseByCategory: [(category: String, total: Double, color: Color)] {
        let grouped = Dictionary(grouping: periodTransactions.filter { $0.type == .expense },
                                 by: \.displayCategoryName)
            .map { (category: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
        return grouped.enumerated().map { index, item in
            (category: item.category, total: item.total,
             color: categoryColor(item.category, fallbackIndex: index))
        }
    }
    private var totalExpense: Double { expenseByCategory.reduce(0) { $0 + $1.total } }
    private var totalIncome: Double {
        periodTransactions.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
    }

    /// Últimos 6 meses (mês atual + 5 anteriores), sem datas futuras.
    private var lastSixMonths: [Date] {
        let cal = Calendar.current
        let currentStart = cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date()
        return (0..<6).reversed().compactMap {
            cal.date(byAdding: .month, value: -$0, to: currentStart)
        }
    }
    private var monthly: [(month: Date, income: Double, expense: Double)] {
        let cal = Calendar.current
        return lastSixMonths.map { monthStart in
            let txs = mine.filter {
                $0.date.isUpToToday
                && cal.isDate($0.date, equalTo: monthStart, toGranularity: .month)
            }
            return (month: monthStart,
                    income: txs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount },
                    expense: txs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount })
        }
    }
    /// Saldo acumulado até o fim de cada mês, limitado a hoje.
    private var balanceEvolution: [(month: Date, balance: Double)] {
        let cal = Calendar.current
        return lastSixMonths.map { monthStart in
            let end = cal.date(byAdding: .month, value: 1, to: monthStart) ?? monthStart
            let total = mine.filter { $0.date < end && $0.date.isUpToToday }
                .reduce(0) { $0 + $1.signedAmount }
            return (month: monthStart, balance: total)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                filterCard.fadeIn()
                summaryRow.fadeIn(delay: 0.06)
                donutCard.fadeIn(delay: 0.12)
                barsCard.fadeIn(delay: 0.18)
                evolutionCard.fadeIn(delay: 0.24)
                Spacer(minLength: 96)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .scrollIndicators(.hidden)
        .navigationTitle("Relatórios")
        .toolbarBackground(.hidden, for: .navigationBar)
    }

    // MARK: Filtro de período e categoria

    private var filterCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    MicroLabel(text: "De")
                    DatePicker("", selection: $draftFrom, displayedComponents: .date)
                        .labelsHidden()
                        .tint(.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassField()
                }
                VStack(alignment: .leading, spacing: 8) {
                    MicroLabel(text: "Até")
                    DatePicker("", selection: $draftTo, displayedComponents: .date)
                        .labelsHidden()
                        .tint(.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassField()
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                MicroLabel(text: "Categoria")
                Picker("Categoria", selection: $draftCategory) {
                    Text("Todas").tag("")
                    ForEach(myCategories) { category in
                        Text(category.name).tag(category.name)
                    }
                }
                .pickerStyle(.menu)
                .tint(.accent)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassField()
            }
            Button {
                Haptics.tap()
                withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) {
                    fromDate = draftFrom
                    toDate = draftTo
                    categoryFilter = draftCategory
                }
            } label: {
                Text("Aplicar")
            }
            .buttonStyle(GradientButtonStyle())
        }
        .glassCard()
    }

    // MARK: Resumo do período

    private var summaryRow: some View {
        HStack(spacing: 12) {
            periodCard(label: "Receitas", value: totalIncome, color: .income, icon: "arrow.down.left")
            periodCard(label: "Despesas", value: totalExpense, color: .expense, icon: "arrow.up.right")
            periodCard(label: "Resultado", value: totalIncome - totalExpense,
                       color: totalIncome >= totalExpense ? .income : .expense,
                       icon: "equal")
        }
    }

    private func periodCard(label: String, value: Double, color: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(color)
                MicroLabel(text: label)
            }
            Text(value.brl())
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .tracking(-0.3)
                .monospacedDigit()
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .contentTransition(.numericText())
        }
        .glassCard(cornerRadius: 20, padding: 16)
    }

    // MARK: Donut por categoria

    private var donutCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Para onde vai o dinheiro")
                .font(.mmHeadline)
                .foregroundStyle(Color.textPrimary)

            if expenseByCategory.isEmpty {
                Text("Sem despesas no período.")
                    .font(.mmBody)
                    .foregroundStyle(Color.textSecondary)
            } else {
                ZStack {
                    Chart(expenseByCategory, id: \.category) { item in
                        SectorMark(angle: .value("Total", item.total),
                                   innerRadius: .ratio(0.72),
                                   angularInset: 2)
                            .foregroundStyle(item.color)
                            .cornerRadius(3)
                    }
                    .frame(height: 220)
                    VStack(spacing: 2) {
                        MicroLabel(text: "Gastos")
                        Text(totalExpense.brl())
                            .font(.mmMoneyLarge)
                            .tracking(-0.4)
                            .monospacedDigit()
                            .foregroundStyle(Color.textPrimary)
                            .contentTransition(.numericText())
                    }
                }

                VStack(spacing: 0) {
                    ForEach(Array(expenseByCategory.enumerated()), id: \.element.category) { index, item in
                        HStack(spacing: 10) {
                            Circle().fill(item.color).frame(width: 8, height: 8)
                            Text(item.category)
                                .font(.mmBodyMedium)
                                .foregroundStyle(Color.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            Text("\(item.total.brl()) · \(totalExpense > 0 ? Int((item.total / totalExpense * 100).rounded()) : 0)%")
                                .font(.mmMoney)
                                .monospacedDigit()
                                .foregroundStyle(Color.textSecondary)
                        }
                        .frame(minHeight: 44)
                        if index < expenseByCategory.count - 1 {
                            InsetDivider(leadingInset: 18)
                        }
                    }
                }
            }
        }
        .glassCard()
    }

    // MARK: Ganhos x despesas (6 meses)

    private var barsCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top) {
                Text("Ganhos x despesas (6 meses)")
                    .font(.mmHeadline)
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                HStack(spacing: 14) {
                    legendDot(color: .income, label: "Receitas")
                    legendDot(color: .expense, label: "Despesas")
                }
            }

            Chart(monthly, id: \.month) { entry in
                BarMark(x: .value("Mês", entry.month, unit: .month),
                        y: .value("Valor", entry.income))
                    .foregroundStyle(LinearGradient.income)
                    .cornerRadius(4)
                    .position(by: .value("Tipo", "Receitas"))
                BarMark(x: .value("Mês", entry.month, unit: .month),
                        y: .value("Valor", entry.expense))
                    .foregroundStyle(LinearGradient.expense)
                    .cornerRadius(4)
                    .position(by: .value("Tipo", "Despesas"))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                        .font(.system(size: 11))
                        .foregroundStyle(Color.textTertiary)
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine().foregroundStyle(Color.textPrimary.opacity(0.05))
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text(amount.brlCompact)
                                .font(.system(size: 11))
                                .foregroundStyle(Color.textTertiary)
                        }
                    }
                }
            }
            .frame(height: 220)
        }
        .glassCard()
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label)
                .font(.mmCaption)
                .foregroundStyle(Color.textSecondary)
        }
    }

    // MARK: Evolução do saldo

    private var evolutionCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Evolução do saldo")
                    .font(.mmHeadline)
                    .foregroundStyle(Color.textPrimary)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text((balanceEvolution.last?.balance ?? 0).brl())
                        .font(.mmMoneyLarge)
                        .tracking(-0.4)
                        .monospacedDigit()
                        .foregroundStyle(Color.textPrimary)
                        .contentTransition(.numericText())
                    Text("hoje")
                        .font(.mmBody)
                        .foregroundStyle(Color.textSecondary)
                }
            }

            Chart(balanceEvolution, id: \.month) { entry in
                AreaMark(x: .value("Mês", entry.month, unit: .month),
                         y: .value("Saldo", entry.balance))
                    .foregroundStyle(LinearGradient(
                        colors: [Color.accent.opacity(0.28), Color.accent.opacity(0.02)],
                        startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Mês", entry.month, unit: .month),
                         y: .value("Saldo", entry.balance))
                    .foregroundStyle(Color.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
                PointMark(x: .value("Mês", entry.month, unit: .month),
                          y: .value("Saldo", entry.balance))
                    .foregroundStyle(Color.accent)
                    .symbolSize(28)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                        .font(.system(size: 11))
                        .foregroundStyle(Color.textTertiary)
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine().foregroundStyle(Color.textPrimary.opacity(0.05))
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text(amount.brlCompact)
                                .font(.system(size: 11))
                                .foregroundStyle(Color.textTertiary)
                        }
                    }
                }
            }
            .frame(height: 200)

            DisclosureGroup(isExpanded: $showingValues) {
                VStack(spacing: 0) {
                    ForEach(balanceEvolution, id: \.month) { entry in
                        HStack {
                            Text(entry.month.monthLongYearCapitalized)
                                .font(.mmBody)
                                .foregroundStyle(Color.textSecondary)
                            Spacer()
                            Text(entry.balance.brl())
                                .font(.mmMoney)
                                .monospacedDigit()
                                .foregroundStyle(Color.textPrimary)
                        }
                        .frame(minHeight: 40)
                    }
                }
                .padding(.top, 8)
            } label: {
                Text("Ver valores")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.accent)
            }
            .tint(.accent)
        }
        .glassCard()
    }
}
