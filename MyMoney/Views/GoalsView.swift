import SwiftUI
import SwiftData

struct GoalsView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Query(sort: \Goal.deadline) private var all: [Goal]
    @State private var showingNew = false
    @State private var depositGoal: Goal?
    @State private var pendingDelete: Goal?

    private var mine: [Goal] {
        all.filter { $0.ownerEmail == auth.ownerEmail }
            .sorted {
                if priorityRank($0.priority) != priorityRank($1.priority) {
                    return priorityRank($0.priority) < priorityRank($1.priority)
                }
                return $0.deadline < $1.deadline
            }
    }
    private func priorityRank(_ p: GoalPriority) -> Int {
        switch p { case .high: return 0; case .medium: return 1; case .low: return 2 }
    }
    private var totalSaved: Double { mine.reduce(0) { $0 + $1.savedAmount } }
    private var totalTarget: Double { mine.reduce(0) { $0 + $1.targetAmount } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    summaryCard
                        .premiumRow()
                }
                if mine.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            IconBadge(icon: "target", color: .brandPurple, size: 52)
                            Text("Nenhuma meta ainda")
                                .font(.mmHeadline)
                                .foregroundStyle(Color.textPrimary)
                            Text("Crie um objetivo de economia e acompanhe o progresso mês a mês.")
                                .font(.mmBody)
                                .foregroundStyle(Color.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .premiumRow()
                    }
                } else {
                    Section {
                        ForEach(mine) { goal in
                            goalCard(goal)
                                .premiumRow()
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        pendingDelete = goal
                                    } label: {
                                        Label("Excluir", systemImage: "trash")
                                    }
                                }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .navigationTitle("Metas")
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
                    .accessibilityLabel("Nova meta")
                }
            }
            .sheet(isPresented: $showingNew) { GoalEditorView() }
            .sheet(item: $depositGoal) { DepositView(goal: $0) }
            .confirmationDialog("Excluir meta?",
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

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            MicroLabel(text: "Guardado nas suas metas")
            Text(totalSaved.brl())
                .font(.mmBalance)
                .tracking(-0.8)
                .monospacedDigit()
                .foregroundStyle(Color.textPrimary)
                .contentTransition(.numericText())
            GradientProgressBar(progress: totalTarget > 0 ? totalSaved / totalTarget : 0,
                                gradient: .income, height: 6)
            Text("de \(totalTarget.brl()) em \(mine.count) \(mine.count == 1 ? "meta" : "metas")")
                .font(.mmCaption)
                .foregroundStyle(Color.textSecondary)
        }
        .glassCard()
        .fadeIn()
    }

    /// "50% · Até 31/12/2026: cerca de R$ X por mês" e variantes do web.
    private func statusText(_ goal: Goal) -> String {
        let percent = Int((goal.progress * 100).rounded(.down))
        let missing = max(goal.targetAmount - goal.savedAmount, 0)
        if missing <= 0 {
            return "\(percent)% · Meta alcançada!"
        }
        if goal.deadline.startOfDay < Date().startOfDay {
            return "\(percent)% · Prazo encerrado. Faltam \(missing.brl())."
        }
        let cal = Calendar.current
        let months = max(1, (cal.component(.year, from: goal.deadline) - cal.component(.year, from: Date())) * 12
            + cal.component(.month, from: goal.deadline) - cal.component(.month, from: Date()) + 1)
        return "\(percent)% · Até \(goal.deadline.ddMMyyyy): cerca de \((missing / Double(months)).brl()) por mês"
    }

    private func goalCard(_ goal: Goal) -> some View {
        HStack(spacing: 16) {
            ProgressRing(progress: goal.progress, size: 72, lineWidth: 8)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: goal.icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.brandPurple)
                    Text(goal.title)
                        .font(.mmHeadline)
                        .foregroundStyle(Color.textPrimary)
                        .lineLimit(1)
                    priorityChip(goal.priority)
                }
                Text("\(goal.savedAmount.brl()) de \(goal.targetAmount.brl())")
                    .font(.mmBody)
                    .monospacedDigit()
                    .foregroundStyle(Color.textSecondary)
                Text(statusText(goal))
                    .font(.mmCaption)
                    .foregroundStyle(Color.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button {
                        Haptics.tap()
                        depositGoal = goal
                    } label: {
                        Text("Atualizar valor")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.textPrimary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                            .background(Color.surfaceRaised, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button(role: .destructive) {
                        pendingDelete = goal
                    } label: {
                        Text("Excluir")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.expense)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                            .background(Color.surface, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .glassCard()
    }

    private func priorityChip(_ priority: GoalPriority) -> some View {
        let color: Color = switch priority {
        case .high: .expense
        case .medium: .warning
        case .low: .accent
        }
        return Text("Prioridade \(priority.rawValue.lowercased())")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
    }
}

// MARK: - Nova meta

struct GoalEditorView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var targetText = ""
    @State private var savedText = ""
    @State private var deadline = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
    @State private var priority: GoalPriority = .medium
    @State private var errorMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field { case title, target, saved }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        LabeledField(label: "Objetivo") {
                            TextField("Reserva de emergência", text: $title)
                                .focused($focusedField, equals: .title)
                                .glassField(focused: focusedField == .title)
                                .onChange(of: title) { _, newValue in
                                    if newValue.count > 80 { title = String(newValue.prefix(80)) }
                                }
                        }
                        LabeledField(label: "Valor desejado (R$)") {
                            HStack(spacing: 8) {
                                Text("R$")
                                    .font(.mmHeadline)
                                    .foregroundStyle(Color.textSecondary)
                                TextField("0,00", text: $targetText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .tracking(-0.5)
                                    .monospacedDigit()
                                    .focused($focusedField, equals: .target)
                            }
                            .glassField(focused: focusedField == .target)
                        }
                        LabeledField(label: "Já guardado (R$)") {
                            HStack(spacing: 8) {
                                Text("R$")
                                    .font(.mmHeadline)
                                    .foregroundStyle(Color.textSecondary)
                                TextField("0,00", text: $savedText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .tracking(-0.5)
                                    .monospacedDigit()
                                    .focused($focusedField, equals: .saved)
                            }
                            .glassField(focused: focusedField == .saved)
                        }
                        LabeledField(label: "Prazo") {
                            HStack {
                                Image(systemName: "calendar")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Color.textTertiary)
                                DatePicker("", selection: $deadline, displayedComponents: .date)
                                    .labelsHidden()
                                    .tint(.accent)
                                Spacer()
                            }
                            .glassField()
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            MicroLabel(text: "Prioridade")
                            PremiumSegmented(
                                options: [(GoalPriority.high, "Alta"), (.medium, "Média"), (.low, "Baixa")],
                                selection: $priority)
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.mmBody)
                                .foregroundStyle(Color.expense)
                        }

                        Button {
                            save()
                        } label: {
                            Text("Criar meta")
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
            .navigationTitle("Nova meta")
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
        let name = title.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            errorMessage = "Dê um nome à meta."
            return
        }
        guard let target = MoneyParser.parse(targetText), target > 0 else {
            errorMessage = "Digite um valor válido."
            return
        }
        var saved = 0.0
        if !savedText.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let value = MoneyParser.parse(savedText), value >= 0 else {
                errorMessage = "Digite um valor válido."
                return
            }
            saved = value
        }
        errorMessage = nil
        Haptics.success()
        let goal = Goal(ownerEmail: auth.ownerEmail, title: name,
                        targetAmount: target, savedAmount: saved,
                        deadline: deadline, priority: priority)
        context.insert(goal)
        try? context.save()
        NotificationService.scheduleGoalReminder(goal)
        dismiss()
    }
}

// MARK: - Atualizar valor guardado (absoluto, aceita zero)

struct DepositView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let goal: Goal
    @State private var amountText = ""
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(goal.title)
                            .font(.mmTitle)
                            .tracking(-0.3)
                            .foregroundStyle(Color.textPrimary)
                        Text("\(goal.savedAmount.brl()) de \(goal.targetAmount.brl()) · \(Int((goal.progress * 100).rounded(.down)))% concluído")
                            .font(.mmBody)
                            .monospacedDigit()
                            .foregroundStyle(Color.textSecondary)
                    }
                    LabeledField(label: "Valor guardado") {
                        HStack(spacing: 8) {
                            Text("R$")
                                .font(.mmHeadline)
                                .foregroundStyle(Color.textSecondary)
                            TextField("0,00", text: $amountText)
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
                        guard let value = MoneyParser.parse(amountText), value >= 0 else {
                            errorMessage = "Digite um valor válido."
                            return
                        }
                        Haptics.success()
                        goal.savedAmount = value
                        try? context.save()
                        dismiss()
                    } label: {
                        Text("Salvar")
                    }
                    .buttonStyle(GradientButtonStyle())
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }
            .navigationTitle("Atualizar valor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                        .foregroundStyle(Color.textSecondary)
                }
            }
            .onAppear {
                amountText = MoneyParser.fieldText(goal.savedAmount)
                focused = true
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
