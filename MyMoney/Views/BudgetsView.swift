import SwiftUI
import SwiftData

struct BudgetsView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Query private var allBudgets: [Budget]
    @Query private var allTransactions: [Transaction]
    @Query private var categories: [FinCategory]
    @State private var showingNew = false
    @State private var pendingDelete: Budget?

    private var mine: [Budget] {
        allBudgets.filter { $0.ownerEmail == auth.ownerEmail }
            .sorted { $0.categoryName < $1.categoryName }
    }
    private func spentThisMonth(category: String) -> Double {
        allTransactions.filter {
            $0.ownerEmail == auth.ownerEmail && $0.type == .expense
            && $0.categoryName == category
            && Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month)
        }.reduce(0) { $0 + $1.amount }
    }
    private func category(named name: String) -> FinCategory? {
        categories.first { $0.ownerEmail == auth.ownerEmail && $0.name == name }
    }

    var body: some View {
        Group {
            if mine.isEmpty {
                EmptyState(icon: "gauge.with.dots.needle.50percent",
                           title: "Sem orçamentos",
                           message: "Defina um limite mensal por categoria e acompanhe quanto ainda pode gastar.")
            } else {
                List {
                    ForEach(mine) { budget in
                        budgetCard(budget)
                            .premiumRow()
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    pendingDelete = budget
                                } label: {
                                    Label("Excluir", systemImage: "trash")
                                }
                            }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.hidden)
                .tabBarClearance()
            }
        }
        .navigationTitle("Orçamentos do mês")
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingNew = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.textPrimary)
                        .frame(width: 44, height: 44)
                        .background(Color.surfaceRaised, in: Circle())
                        .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1))
                }
                .accessibilityLabel("Definir limite")
            }
        }
        .sheet(isPresented: $showingNew) { BudgetEditorView() }
        .confirmationDialog("Excluir orçamento?",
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

    private func budgetCard(_ budget: Budget) -> some View {
        let spent = spentThisMonth(category: budget.categoryName)
        let remaining = budget.monthlyLimit - spent
        let ratio = budget.monthlyLimit > 0 ? spent / budget.monthlyLimit : 0
        let cat = category(named: budget.categoryName)
        let color = cat.map { Color(hex: $0.colorHex) } ?? .accent
        // Verde < 80%, âmbar >= 80%, vermelho >= 100%.
        let barColor: Color = ratio >= 1 ? .expense : ratio >= 0.8 ? .warning : .income

        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                IconBadge(icon: cat?.icon ?? "tag.fill", color: color, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(budget.categoryName)
                        .font(.mmBodyMedium)
                        .foregroundStyle(Color.textPrimary)
                    Text("\(spent.brl()) de \(budget.monthlyLimit.brl())")
                        .font(.mmCaption)
                        .monospacedDigit()
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
                Button(role: .destructive) {
                    pendingDelete = budget
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.textTertiary)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Excluir orçamento de \(budget.categoryName)")
            }
            Text("\(abs(remaining).brl()) \(remaining < 0 ? "acima do limite" : "ainda pode gastar")")
                .font(.mmMoneyLarge)
                .tracking(-0.4)
                .monospacedDigit()
                .foregroundStyle(remaining < 0 ? Color.expense : Color.textPrimary)
            GradientProgressBar(
                progress: min(ratio, 1),
                gradient: LinearGradient(colors: [barColor, barColor.opacity(0.65)],
                                         startPoint: .leading, endPoint: .trailing),
                height: 6)
        }
        .glassCard()
    }
}

// MARK: - Definir limite (único por categoria: salvar de novo atualiza)

struct BudgetEditorView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var categories: [FinCategory]
    @Query private var budgets: [Budget]
    @State private var categoryName = ""
    @State private var limitText = ""
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    private var expenseCategories: [FinCategory] {
        categories.filter { $0.ownerEmail == auth.ownerEmail && $0.isExpense }
            .sorted { $0.name < $1.name }
    }
    private func existingBudget(for name: String) -> Budget? {
        budgets.first { $0.ownerEmail == auth.ownerEmail && $0.categoryName == name }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        VStack(alignment: .leading, spacing: 12) {
                            MicroLabel(text: "Categoria")
                            ScrollView(.horizontal) {
                                HStack(spacing: 8) {
                                    ForEach(expenseCategories) { category in
                                        categoryChip(category)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                            .scrollIndicators(.hidden)
                        }
                        LabeledField(label: "Limite por mês (R$)") {
                            HStack(spacing: 8) {
                                Text("R$")
                                    .font(.mmHeadline)
                                    .foregroundStyle(Color.textSecondary)
                                TextField("0,00", text: $limitText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .tracking(-0.5)
                                    .monospacedDigit()
                                    .focused($focused)
                            }
                            .glassField(focused: focused)
                        }
                        if let errorMessage {
                            Text(errorMessage)
                                .font(.mmBody)
                                .foregroundStyle(Color.expense)
                        }
                        Button {
                            save()
                        } label: {
                            Text("Salvar limite")
                        }
                        .buttonStyle(GradientButtonStyle())
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Definir limite")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func save() {
        guard !categoryName.isEmpty,
              expenseCategories.contains(where: { $0.name == categoryName }) else {
            errorMessage = "Escolha uma categoria."
            return
        }
        guard let limit = MoneyParser.parse(limitText), limit > 0 else {
            errorMessage = "Digite um valor válido."
            return
        }
        errorMessage = nil
        Haptics.success()
        if let existing = existingBudget(for: categoryName) {
            existing.monthlyLimit = limit
        } else {
            context.insert(Budget(ownerEmail: auth.ownerEmail,
                                  categoryName: categoryName,
                                  monthlyLimit: limit))
        }
        try? context.save()
        dismiss()
    }

    private func categoryChip(_ category: FinCategory) -> some View {
        let selected = categoryName == category.name
        let color = Color(hex: category.colorHex)
        return Button {
            Haptics.tap()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                categoryName = category.name
            }
            if let existing = existingBudget(for: category.name) {
                limitText = MoneyParser.fieldText(existing.monthlyLimit)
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
}
