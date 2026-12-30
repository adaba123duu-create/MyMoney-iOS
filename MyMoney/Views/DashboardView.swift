import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Query(sort: \Transaction.date, order: .reverse) private var allTransactions: [Transaction]
    @Query private var bills: [Bill]
    @Query private var categories: [FinCategory]
    @Query private var goals: [Goal]

    /// Navegação real para as outras abas (atalhos Metas/Extrato).
    var selectTab: ((AppTab) -> Void)? = nil

    @State private var showingNewTransaction = false
    @State private var displayedBalance: Double = 0

    private var mine: [Transaction] { allTransactions.filter { $0.ownerEmail == auth.ownerEmail } }
    /// Futuras não entram no saldo nem nos totais (date <= hoje).
    private var upToToday: [Transaction] { mine.filter { $0.date.isUpToToday } }
    private var balance: Double { upToToday.reduce(0) { $0 + $1.signedAmount } }
    private var totalIncome: Double {
        upToToday.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
    }
    private var totalExpense: Double {
        upToToday.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
    }
    private var monthTransactions: [Transaction] {
        upToToday.filter { Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) }
    }
    private var monthIncome: Double {
        monthTransactions.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
    }
    private var monthExpense: Double {
        monthTransactions.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
    }
    private var monthNet: Double { monthIncome - monthExpense }
    /// % do que ganhou já gasto no mês; nil sem receita no mês.
    private var monthUsedPercent: Int? {
        monthIncome > 0 ? Int((monthExpense / monthIncome * 100).rounded()) : nil
    }
    /// Lembretes não concluídos vencendo em até 7 dias (inclui atrasadas).
    private var upcomingBills: [Bill] {
        let limit = Calendar.current.date(byAdding: .day, value: 7, to: Date().startOfDay) ?? Date()
        return bills.filter {
            $0.ownerEmail == auth.ownerEmail && !$0.isPaid && $0.nextDueDate.startOfDay <= limit
        }
        .sorted { $0.nextDueDate < $1.nextDueDate }
    }
    private var topGoals: [Goal] {
        goals.filter { $0.ownerEmail == auth.ownerEmail }
            .sorted {
                if priorityRank($0.priority) != priorityRank($1.priority) {
                    return priorityRank($0.priority) < priorityRank($1.priority)
                }
                return $0.deadline < $1.deadline
            }
            .prefix(2)
            .map { $0 }
    }
    private func priorityRank(_ p: GoalPriority) -> Int {
        switch p { case .high: return 0; case .medium: return 1; case .low: return 2 }
    }
    private var hidden: Bool { auth.currentUser?.hideValues ?? false }
    private var firstName: String {
        auth.currentUser?.name.components(separatedBy: " ").first ?? ""
    }
    private func category(named name: String) -> FinCategory? {
        categories.first { $0.ownerEmail == auth.ownerEmail && $0.name == name }
    }
    /// Saldo acumulado ao fim de cada um dos últimos 6 meses (sparkline),
    /// limitado a hoje.
    private var sparkline: [(month: Date, balance: Double)] {
        let cal = Calendar.current
        let months: [Date] = (0..<6).reversed().compactMap {
            cal.date(byAdding: .month, value: -$0, to: Date())
        }
        return months.map { month in
            let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: month)) ?? month
            let end = cal.date(byAdding: .month, value: 1, to: monthStart) ?? month
            let total = mine.filter { $0.date < end && $0.date.isUpToToday }
                .reduce(0) { $0 + $1.signedAmount }
            return (month: month, balance: total)
        }
    }
    /// Top 4 categorias de despesa do mês.
    private var topCategories: [(name: String, total: Double, color: Color, icon: String)] {
        let grouped = Dictionary(grouping: monthTransactions.filter { $0.type == .expense },
                                 by: \.displayCategoryName)
        return grouped.map { name, txs in
            let cat = category(named: name)
            return (name: name,
                    total: txs.reduce(0) { $0 + $1.amount },
                    color: cat.map { Color(hex: $0.colorHex) } ?? Color(hex: "64748B"),
                    icon: cat?.icon ?? "tag.fill")
        }
        .sorted { $0.total > $1.total }
        .prefix(4)
        .map { $0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header.fadeIn()
                    balanceCard.fadeIn(delay: 0.06)
                    pills.fadeIn(delay: 0.10)
                    shortcuts.fadeIn(delay: 0.14)
                    monthCard.fadeIn(delay: 0.18)
                    if !upcomingBills.isEmpty {
                        billsCard.fadeIn(delay: 0.22)
                    }
                    if !topCategories.isEmpty {
                        categoryBreakdown.fadeIn(delay: 0.26)
                    }
                    if !topGoals.isEmpty {
                        goalsCard.fadeIn(delay: 0.30)
                    }
                    recentCard.fadeIn(delay: 0.34)
                    Spacer(minLength: 96)
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
            }
            .scrollIndicators(.hidden)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingNewTransaction) { TransactionEditorView() }
            .onAppear {
                withAnimation(.spring(response: 1.0, dampingFraction: 0.9).delay(0.2)) {
                    displayedBalance = balance
                }
            }
            .onChange(of: balance) { _, newValue in
                withAnimation(.spring(response: 0.8, dampingFraction: 0.9)) {
                    displayedBalance = newValue
                }
            }
        }
    }

    // MARK: Cabeçalho com saudação

    private var header: some View {
        HStack(spacing: 14) {
            AvatarView(name: auth.currentUser?.name ?? "MyMoney", size: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text("Olá, \(firstName.isEmpty ? "MyMoney" : firstName)")
                    .font(.mmTitle)
                    .tracking(-0.3)
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text("Saldo disponível")
                    .font(.mmBody)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer()
            Button {
                if let user = auth.currentUser {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        user.hideValues.toggle()
                    }
                    try? context.save()
                }
            } label: {
                Image(systemName: hidden ? "eye.slash.fill" : "eye.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Color.surface, in: Circle())
                    .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(hidden ? "Mostrar valores" : "Ocultar valores")
        }
    }

    // MARK: Card de saldo em gradiente

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                MicroLabel(text: "Saldo disponível", color: .white.opacity(0.75))
                Spacer()
                Text("MyMoney")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.88)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.14), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
            }
            Text(displayedBalance.brl(hidden: hidden))
                .font(.mmBalance)
                .tracking(-0.8)
                .monospacedDigit()
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            if sparkline.contains(where: { $0.balance != 0 }) {
                Chart(sparkline, id: \.month) { point in
                    AreaMark(x: .value("Mês", point.month, unit: .month),
                             y: .value("Saldo", point.balance))
                        .foregroundStyle(LinearGradient(
                            colors: [.white.opacity(0.16), .white.opacity(0.01)],
                            startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Mês", point.month, unit: .month),
                             y: .value("Saldo", point.balance))
                        .foregroundStyle(.white.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 44)
            }

            Text("Total: \(totalIncome.brl(hidden: hidden)) ganhos · \(totalExpense.brl(hidden: hidden)) gastos")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(.white.opacity(0.16), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(LinearGradient.brand)
                Circle()
                    .fill(.white.opacity(0.10))
                    .frame(width: 220, height: 220)
                    .blur(radius: 50)
                    .offset(x: 130, y: -110)
                Circle()
                    .fill(Color.white.opacity(0.05))
                    .frame(width: 180, height: 180)
                    .blur(radius: 45)
                    .offset(x: -140, y: 120)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
            .strokeBorder(.white.opacity(0.28), lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 20, x: 0, y: 12)
    }

    // MARK: Pills ganhos/gastos do mês

    private var pills: some View {
        HStack(spacing: 14) {
            pill(icon: "arrow.up", label: "Ganhos em \(Date().monthShort)",
                 value: monthIncome, color: .income)
            pill(icon: "arrow.down", label: "Gastos em \(Date().monthShort)",
                 value: monthExpense, color: .expense)
        }
    }

    private func pill(icon: String, label: String, value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(color)
                Text(label)
                    .font(.mmCaption)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            Text(value.brl(hidden: hidden))
                .font(.mmMoneyLarge)
                .tracking(-0.4)
                .monospacedDigit()
                .foregroundStyle(Color.textPrimary)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .glassCard(cornerRadius: 24, padding: 18)
    }

    // MARK: Atalhos

    private var shortcuts: some View {
        HStack(spacing: 8) {
            Button {
                Haptics.tap()
                showingNewTransaction = true
            } label: {
                shortcutLabel(icon: "plus", title: "Lançar", color: .income)
            }
            .buttonStyle(.plain)

            NavigationLink {
                ChartsView()
            } label: {
                shortcutLabel(icon: "chart.pie.fill", title: "Análises", color: .accent)
            }
            .buttonStyle(.plain)

            Button {
                Haptics.tap()
                selectTab?(.goals)
            } label: {
                shortcutLabel(icon: "target", title: "Metas", color: .brandPurple)
            }
            .buttonStyle(.plain)

            NavigationLink {
                SettingsView()
            } label: {
                shortcutLabel(icon: "gearshape.fill", title: "Ajustes", color: .warning)
            }
            .buttonStyle(.plain)
        }
    }

    private func shortcutLabel(icon: String, title: String, color: Color) -> some View {
        VStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 52, height: 52)
                .background(Color.surface,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.hairline, lineWidth: 1))
            Text(title)
                .font(.mmCaption)
                .foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Card do mês

    private var monthCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Date().monthLongYearCapitalized)
                .font(.mmTitle)
                .tracking(-0.3)
                .foregroundStyle(Color.textPrimary)
            if let percent = monthUsedPercent {
                Text("Você gastou \(percent)% do que ganhou.")
                    .font(.mmBody)
                    .foregroundStyle(Color.textSecondary)
            } else {
                Text("Registre uma receita para ver quanto do mês já foi.")
                    .font(.mmBody)
                    .foregroundStyle(Color.textSecondary)
            }
            GradientProgressBar(
                progress: min(Double(monthUsedPercent ?? 0) / 100, 1),
                gradient: (monthUsedPercent ?? 0) > 90
                    ? .expense
                    : LinearGradient.brandHorizontal,
                height: 7)
            HStack {
                Text("Resultado do mês")
                    .font(.mmBody)
                    .foregroundStyle(Color.textSecondary)
                Spacer()
                Text(monthNet.brl(hidden: hidden))
                    .font(.mmMoney)
                    .monospacedDigit()
                    .foregroundStyle(monthNet >= 0 ? Color.income : Color.expense)
            }
        }
        .glassCard()
    }

    // MARK: Contas chegando

    private var billsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHeader(title: "Contas chegando")
                Text("\(upcomingBills.count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(LinearGradient.expense, in: Capsule())
            }
            ForEach(Array(upcomingBills.enumerated()), id: \.element.id) { index, bill in
                if index > 0 {
                    InsetDivider()
                }
                let overdue = bill.nextDueDate.startOfDay < Date().startOfDay
                HStack(spacing: 12) {
                    IconBadge(icon: "bell.badge.fill",
                              color: overdue ? .danger : .warning, size: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(bill.title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.textPrimary)
                            .lineLimit(1)
                        Text(overdue
                             ? "Atrasada desde \(bill.nextDueDate.ddMMyyyy)"
                             : "Vence em \(bill.nextDueDate.ddMMyyyy)")
                            .font(.caption)
                            .foregroundStyle(overdue ? Color.danger : Color.textSecondary)
                    }
                    Spacer()
                    if bill.hasAmount {
                        Text(bill.amount.brl(hidden: hidden))
                            .font(.mmMoney)
                            .monospacedDigit()
                            .foregroundStyle(Color.textPrimary)
                    }
                }
            }
        }
        .glassCard()
    }

    // MARK: Para onde foi

    private var categoryBreakdown: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Para onde foi")
                    .font(.mmTitle)
                    .tracking(-0.3)
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                NavigationLink("Ver tudo") { ChartsView() }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.accent)
                    .frame(minHeight: 44)
            }
            ForEach(topCategories, id: \.name) { item in
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        IconBadge(icon: item.icon, color: item.color, size: 34)
                        Text(item.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.textPrimary)
                        Spacer()
                        Text(item.total.brl(hidden: hidden))
                            .font(.mmMoney)
                            .monospacedDigit()
                            .foregroundStyle(Color.textPrimary)
                    }
                    GradientProgressBar(
                        progress: (topCategories.first?.total ?? 0) > 0
                            ? item.total / (topCategories.first?.total ?? 1) : 0,
                        gradient: LinearGradient(colors: [item.color, item.color.opacity(0.55)],
                                                 startPoint: .leading, endPoint: .trailing),
                        height: 7)
                }
            }
        }
        .glassCard()
    }

    // MARK: Suas metas

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Suas metas")
                    .font(.mmTitle)
                    .tracking(-0.3)
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                Button("Ver todas") {
                    Haptics.tap()
                    selectTab?(.goals)
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.accent)
                .frame(minHeight: 44)
            }
            ForEach(topGoals) { goal in
                VStack(spacing: 8) {
                    HStack {
                        Text(goal.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Text("\(Int((goal.progress * 100).rounded(.down)))%")
                            .font(.mmMoney)
                            .monospacedDigit()
                            .foregroundStyle(Color.textPrimary)
                    }
                    GradientProgressBar(progress: goal.progress, gradient: .income, height: 7)
                }
            }
        }
        .glassCard()
    }

    // MARK: Últimas movimentações

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Últimas movimentações")
                    .font(.mmTitle)
                    .tracking(-0.3)
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                Button("Extrato") {
                    Haptics.tap()
                    selectTab?(.transactions)
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.accent)
                .frame(minHeight: 44)
            }
            if mine.isEmpty {
                VStack(spacing: 10) {
                    IconBadge(icon: "sparkles", color: .accent, size: 52)
                    Text("Nada por aqui ainda.")
                        .font(.mmBody)
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.center)
                    Button("Faça o primeiro lançamento.") {
                        showingNewTransaction = true
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.accent)
                    .frame(minHeight: 44)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                ForEach(Array(mine.prefix(5).enumerated()), id: \.element.id) { index, tx in
                    if index > 0 {
                        InsetDivider()
                    }
                    TransactionRow(transaction: tx, hidden: hidden,
                                   category: category(named: tx.categoryName))
                }
            }
        }
        .glassCard()
    }
}

extension TransactionType: Identifiable {
    public var id: String { rawValue }
}
