import Foundation
import SwiftData

enum TransactionType: String, Codable, CaseIterable {
    case income = "Receita"
    case expense = "Despesa"
}

enum GoalPriority: String, Codable, CaseIterable {
    case low = "Baixa"
    case medium = "Média"
    case high = "Alta"
}

@Model
final class UserAccount {
    @Attribute(.unique) var email: String
    var name: String
    var passwordHash: String
    var salt: String
    var createdAt: Date
    var currencyCode: String
    var hideValues: Bool
    /// Tentativas de login erradas seguidas (bloqueio após 5, por 15 min).
    var failedLogins: Int = 0
    var lockedUntil: Date? = nil
    /// Aparência: "auto", "light" ou "dark" (padrão escuro profissional).
    var themeRaw: String = "dark"

    init(name: String, email: String, passwordHash: String, salt: String) {
        self.name = name
        self.email = email.lowercased()
        self.passwordHash = passwordHash
        self.salt = salt
        self.createdAt = Date()
        self.currencyCode = "BRL"
        self.hideValues = false
        self.failedLogins = 0
        self.lockedUntil = nil
        self.themeRaw = "dark"
    }
}

@Model
final class Transaction {
    var id: UUID
    var ownerEmail: String
    var title: String
    var amount: Double
    var typeRaw: String
    var categoryName: String
    var date: Date
    var note: String

    var type: TransactionType { TransactionType(rawValue: typeRaw) ?? .expense }
    var signedAmount: Double { type == .income ? amount : -amount }
    /// Categoria excluída limpa `categoryName`; a movimentação é mantida.
    var displayCategoryName: String { categoryName.isEmpty ? "Sem categoria" : categoryName }

    init(ownerEmail: String, title: String, amount: Double, type: TransactionType,
         categoryName: String, date: Date = Date(), note: String = "") {
        self.id = UUID()
        self.ownerEmail = ownerEmail
        self.title = title
        self.amount = abs(amount)
        self.typeRaw = type.rawValue
        self.categoryName = categoryName
        self.date = date
        self.note = note
    }
}

@Model
final class FinCategory {
    var id: UUID
    var ownerEmail: String
    var name: String
    var icon: String
    var colorHex: String
    var isExpense: Bool

    init(ownerEmail: String, name: String, icon: String, colorHex: String, isExpense: Bool) {
        self.id = UUID()
        self.ownerEmail = ownerEmail
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.isExpense = isExpense
    }
}

@Model
final class Goal {
    var id: UUID
    var ownerEmail: String
    var title: String
    var targetAmount: Double
    var savedAmount: Double
    var deadline: Date
    var priorityRaw: String
    var icon: String

    var priority: GoalPriority { GoalPriority(rawValue: priorityRaw) ?? .medium }
    var progress: Double { targetAmount > 0 ? min(savedAmount / targetAmount, 1) : 0 }

    init(ownerEmail: String, title: String, targetAmount: Double, savedAmount: Double = 0,
         deadline: Date, priority: GoalPriority = .medium, icon: String = "target") {
        self.id = UUID()
        self.ownerEmail = ownerEmail
        self.title = title
        self.targetAmount = targetAmount
        self.savedAmount = savedAmount
        self.deadline = deadline
        self.priorityRaw = priority.rawValue
        self.icon = icon
    }
}

@Model
final class Budget {
    var id: UUID
    var ownerEmail: String
    var categoryName: String
    var monthlyLimit: Double

    init(ownerEmail: String, categoryName: String, monthlyLimit: Double) {
        self.id = UUID()
        self.ownerEmail = ownerEmail
        self.categoryName = categoryName
        self.monthlyLimit = monthlyLimit
    }
}

@Model
final class Bill {
    var id: UUID
    var ownerEmail: String
    var title: String
    var amount: Double
    var dueDate: Date
    var isPaid: Bool
    var categoryName: String
    var remind: Bool
    /// Repetir todo mês: concluir avança `paidCount`, nunca conclui de vez.
    var isMonthly: Bool = false
    var paidCount: Int = 0

    /// Próxima data: vencimento + meses já pagos.
    var nextDueDate: Date {
        Calendar.current.date(byAdding: .month, value: paidCount, to: dueDate) ?? dueDate
    }
    /// Valor é opcional no lembrete; 0 significa "sem valor".
    var hasAmount: Bool { amount > 0 }

    init(ownerEmail: String, title: String, amount: Double, dueDate: Date,
         categoryName: String = "Contas", remind: Bool = true, isMonthly: Bool = false) {
        self.id = UUID()
        self.ownerEmail = ownerEmail
        self.title = title
        self.amount = amount
        self.dueDate = dueDate
        self.isPaid = false
        self.categoryName = categoryName
        self.remind = remind
        self.isMonthly = isMonthly
        self.paidCount = 0
    }
}

enum DefaultCategories {
    static let expense: [(String, String, String)] = [
        ("Alimentação", "fork.knife", "F59E0B"),
        ("Mercado", "cart.fill", "12B981"),
        ("Transporte", "car.fill", "0EA5E9"),
        ("Moradia", "house.fill", "6C4DF6"),
        ("Saúde", "heart.fill", "F4516C"),
        ("Lazer", "gamecontroller.fill", "EC4899"),
        ("Educação", "book.fill", "14B8A6"),
        ("Contas", "bolt.fill", "EAB308"),
        ("Outros", "shippingbox.fill", "64748B")
    ]
    static let income: [(String, String, String)] = [
        ("Salário", "banknote.fill", "12B981"),
        ("Freelance", "briefcase.fill", "0EA5E9"),
        ("Investimentos", "chart.line.uptrend.xyaxis", "6C4DF6"),
        ("Outras receitas", "sparkles", "64748B")
    ]
}

// MARK: - Formatação e parsing (pt-BR, mesmas regras do web)

enum MoneyParser {
    /// "1.234,56", "1234,56", "1234.56", com ou sem "R$" -> número; nil se inválido.
    static func parse(_ text: String) -> Double? {
        var t = text.replacingOccurrences(of: "R$", with: "")
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: " ", with: "")
        if t.contains(",") {
            t = t.replacingOccurrences(of: ".", with: "")
                .replacingOccurrences(of: ",", with: ".")
        } else if t.range(of: #"^\d{1,3}(\.\d{3})+$"#, options: .regularExpression) != nil {
            t = t.replacingOccurrences(of: ".", with: "")
        }
        guard t.range(of: #"^\d{1,11}(\.\d{1,2})?$"#, options: .regularExpression) != nil
        else { return nil }
        return Double(t)
    }

    /// Valor para preencher campo: "1234,56".
    static func fieldText(_ value: Double) -> String {
        String(format: "%.2f", value).replacingOccurrences(of: ".", with: ",")
    }
}

extension Date {
    var startOfDay: Date { Calendar.current.startOfDay(for: self) }
    var endOfDay: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: startOfDay)?.addingTimeInterval(-1) ?? self
    }
    /// Até hoje (lançamentos futuros não entram nos totais do dashboard).
    var isUpToToday: Bool { startOfDay <= Date().startOfDay }

    /// dd/MM/aaaa
    var ddMMyyyy: String { Self.brFormatter.string(from: self) }
    /// "jan." (mês curto pt-BR)
    var monthShort: String {
        formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "pt_BR")))
    }
    /// "janeiro de 2026"
    var monthLongYear: String {
        formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "pt_BR")))
    }
    /// "Janeiro de 2026"
    var monthLongYearCapitalized: String {
        let text = monthLongYear
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    private static let brFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd/MM/yyyy"
        return f
    }()
}
