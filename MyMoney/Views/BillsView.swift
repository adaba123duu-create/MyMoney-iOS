import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct BillsView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Query(sort: \Bill.dueDate) private var all: [Bill]
    @State private var showingNew = false
    @State private var pendingDelete: Bill?

    private var mine: [Bill] { all.filter { $0.ownerEmail == auth.ownerEmail } }
    private var pending: [Bill] {
        mine.filter { !$0.isPaid }.sorted { $0.nextDueDate < $1.nextDueDate }
    }
    private var paid: [Bill] {
        mine.filter { $0.isPaid }.sorted { $0.nextDueDate < $1.nextDueDate }
    }
    private var pendingTotal: Double { pending.reduce(0) { $0 + $1.amount } }

    var body: some View {
        Group {
            if mine.isEmpty {
                EmptyState(icon: "bell.badge",
                           title: "Nenhum lembrete ainda",
                           message: "Adicione contas a pagar e receba um lembrete no dia do vencimento, às 9h.")
            } else {
                List {
                    if !pending.isEmpty {
                        Section {
                            summaryCard.premiumRow()
                        }
                        Section {
                            ForEach(pending) { bill in
                                billCard(bill)
                                    .premiumRow()
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            pendingDelete = bill
                                        } label: {
                                            Label("Excluir", systemImage: "trash")
                                        }
                                    }
                            }
                        } header: {
                            ListSectionHeader(title: "A pagar")
                        }
                    }
                    if !paid.isEmpty {
                        Section {
                            ForEach(paid) { bill in
                                billCard(bill)
                                    .premiumRow()
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            pendingDelete = bill
                                        } label: {
                                            Label("Excluir", systemImage: "trash")
                                        }
                                    }
                            }
                        } header: {
                            ListSectionHeader(title: "Concluídos")
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.hidden)
                .tabBarClearance()
            }
        }
        .navigationTitle("Lembretes")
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
                .accessibilityLabel("Novo lembrete")
            }
        }
        .sheet(isPresented: $showingNew) { BillEditorView() }
        .confirmationDialog("Excluir lembrete?",
                            isPresented: Binding(get: { pendingDelete != nil },
                                                 set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Excluir", role: .destructive) {
                if let pendingDelete {
                    NotificationService.cancelBillReminder(pendingDelete)
                    context.delete(pendingDelete)
                }
                try? context.save()
                pendingDelete = nil
            }
            Button("Cancelar", role: .cancel) { pendingDelete = nil }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            MicroLabel(text: "Total a pagar")
            Text(pendingTotal.brl())
                .font(.mmBalance)
                .tracking(-0.8)
                .monospacedDigit()
                .foregroundStyle(Color.textPrimary)
                .contentTransition(.numericText())
            Text("\(pending.count) \(pending.count == 1 ? "conta pendente" : "contas pendentes")")
                .font(.mmCaption)
                .foregroundStyle(Color.textSecondary)
        }
        .glassCard()
        .fadeIn()
    }

    private func billCard(_ bill: Bill) -> some View {
        let overdue = !bill.isPaid && bill.nextDueDate.startOfDay < Date().startOfDay
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: bill.isPaid ? "checkmark.circle.fill" : "bell.badge.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(bill.isPaid ? Color.income : overdue ? Color.expense : Color.warning)
                    .frame(width: 44, height: 44)
                    .background(Color.surfaceRaised,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(bill.title)
                        .font(.mmBodyMedium)
                        .foregroundStyle(bill.isPaid ? Color.textSecondary : Color.textPrimary)
                        .strikethrough(bill.isPaid, color: Color.textTertiary)
                        .lineLimit(1)
                    Text(bill.isMonthly
                         ? "Mensal · próximo: \(bill.nextDueDate.ddMMyyyy)"
                         : bill.nextDueDate.ddMMyyyy)
                        .font(.mmCaption)
                        .foregroundStyle(overdue ? Color.expense : Color.textSecondary)
                }
                Spacer(minLength: 12)
                if bill.hasAmount {
                    Text(bill.amount.brl())
                        .font(.mmMoney)
                        .monospacedDigit()
                        .foregroundStyle(bill.isPaid ? Color.textSecondary : Color.textPrimary)
                }
            }

            HStack(spacing: 8) {
                Button {
                    complete(bill)
                } label: {
                    Text(bill.isPaid ? "Reabrir"
                         : bill.isMonthly ? "Marcar este mês como pago" : "Concluir")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(Color.surfaceRaised, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)

                if !bill.isPaid {
                    ShareLink(item: ReminderICS(bill: bill).fileURL) {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Calendário")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundStyle(Color.accent)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(Color.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                Button(role: .destructive) {
                    pendingDelete = bill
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
        }
        .glassCard(padding: 16)
    }

    /// Mensal: avança o mês (não conclui) e reagenda a notificação.
    /// Único: alterna concluído/reaberto.
    private func complete(_ bill: Bill) {
        Haptics.tap()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) {
            if bill.isMonthly {
                bill.paidCount += 1
                bill.isPaid = false
            } else {
                bill.isPaid.toggle()
            }
        }
        if bill.isPaid {
            NotificationService.cancelBillReminder(bill)
        } else {
            NotificationService.rescheduleBillReminder(bill)
        }
        try? context.save()
    }
}

// MARK: - Evento .ics para o Calendário do iOS
//
// EventKit exigiria NSCalendarsUsageDescription no Info.plist (o projeto usa
// plist gerado e esta etapa não edita o pbxproj); sem a chave, pedir acesso
// derruba o app. O .ics compartilhado abre direto no Calendário, igual ao web:
// 9h, 30min, alarme na hora, recorrência mensal se mensal.

struct ReminderICS: Transferable {
    let title: String
    let monthly: Bool
    let nextDueDate: Date
    let uid: String

    init(bill: Bill) {
        title = bill.title
        monthly = bill.isMonthly
        nextDueDate = bill.nextDueDate
        uid = "mymoney-\(bill.id.uuidString)"
    }

    var contents: String {
        let escaped = title
            .components(separatedBy: .newlines).joined(separator: " ")
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "yyyyMMdd"
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.timeZone = TimeZone(secondsFromGMT: 0)
        stamp.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        var lines = [
            "BEGIN:VCALENDAR",
            "VERSION:2.0",
            "PRODID:-//MyMoney//PT",
            "BEGIN:VEVENT",
            "UID:\(uid)",
            "DTSTAMP:\(stamp.string(from: Date()))",
            "DTSTART:\(day.string(from: nextDueDate))T090000",
            "DURATION:PT30M"
        ]
        if monthly { lines.append("RRULE:FREQ=MONTHLY") }
        lines += [
            "SUMMARY:\(escaped)",
            "BEGIN:VALARM",
            "ACTION:DISPLAY",
            "DESCRIPTION:\(escaped)",
            "TRIGGER:PT0M",
            "END:VALARM",
            "END:VEVENT",
            "END:VCALENDAR"
        ]
        return lines.joined(separator: "\r\n")
    }

    var fileURL: URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("lembrete.ics")
        try? Data(contents.utf8).write(to: url, options: .atomic)
        return url
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: UTType(filenameExtension: "ics") ?? .data) { ics in
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("lembrete.ics")
            try Data(ics.contents.utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

// MARK: - Novo lembrete

struct BillEditorView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var amountText = ""
    @State private var dueDate = Date()
    @State private var isMonthly = false
    @State private var remind = true
    @State private var errorMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field { case title, amount }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        LabeledField(label: "Título") {
                            TextField("Pagar a conta de luz", text: $title)
                                .focused($focusedField, equals: .title)
                                .glassField(focused: focusedField == .title)
                                .onChange(of: title) { _, newValue in
                                    if newValue.count > 80 { title = String(newValue.prefix(80)) }
                                }
                        }
                        LabeledField(label: "Valor (opcional)") {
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
                        LabeledField(label: "Data") {
                            HStack {
                                Image(systemName: "calendar")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Color.textTertiary)
                                DatePicker("", selection: $dueDate, displayedComponents: .date)
                                    .labelsHidden()
                                    .tint(.accent)
                                Spacer()
                            }
                            .glassField()
                        }
                        HStack(spacing: 12) {
                            IconBadge(icon: "arrow.triangle.2.circlepath", color: .accent, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Repetir todo mês")
                                    .font(.mmBodyMedium)
                                    .foregroundStyle(Color.textPrimary)
                                Text("Marcar como pago avança para o mês seguinte")
                                    .font(.mmCaption)
                                    .foregroundStyle(Color.textSecondary)
                            }
                            Spacer()
                            Toggle("", isOn: $isMonthly)
                                .labelsHidden()
                                .tint(.income)
                        }
                        .glassCard(padding: 16)

                        HStack(spacing: 12) {
                            IconBadge(icon: "bell.badge.fill", color: .warning, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Lembrete")
                                    .font(.mmBodyMedium)
                                    .foregroundStyle(Color.textPrimary)
                                Text("Notificação no dia do vencimento, às 9h")
                                    .font(.mmCaption)
                                    .foregroundStyle(Color.textSecondary)
                            }
                            Spacer()
                            Toggle("", isOn: $remind)
                                .labelsHidden()
                                .tint(.income)
                        }
                        .glassCard(padding: 16)

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.mmBody)
                                .foregroundStyle(Color.expense)
                        }

                        Button {
                            save()
                        } label: {
                            Text("Criar lembrete")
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
            .navigationTitle("Novo lembrete")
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
        let cleanTitle = title.trimmingCharacters(in: .whitespaces)
        guard !cleanTitle.isEmpty else {
            errorMessage = "Dê um título ao lembrete."
            return
        }
        var amount = 0.0
        if !amountText.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let value = MoneyParser.parse(amountText), value > 0 else {
                errorMessage = "Digite um valor válido."
                return
            }
            amount = value
        }
        errorMessage = nil
        Haptics.success()
        let bill = Bill(ownerEmail: auth.ownerEmail, title: cleanTitle,
                        amount: amount, dueDate: dueDate,
                        remind: remind, isMonthly: isMonthly)
        context.insert(bill)
        try? context.save()
        NotificationService.scheduleBillReminder(bill)
        dismiss()
    }
}
