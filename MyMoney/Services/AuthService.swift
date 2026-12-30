import Foundation
import SwiftData
import CryptoKit
import Combine
import SwiftUI

@MainActor
final class AuthService: ObservableObject {
    @Published var currentUser: UserAccount?
    private let sessionKey = "mymoney.sessionEmail"
    private let sessionDateKey = "mymoney.sessionDate"
    /// Sessão expira em 30 dias (mesma regra do web).
    private let sessionLifetime: TimeInterval = 30 * 24 * 3600

    var isLoggedIn: Bool { currentUser != nil }
    var ownerEmail: String { currentUser?.email ?? "" }

    /// Aparência do usuário aplicada no app inteiro; sem login, escuro.
    var preferredColorScheme: ColorScheme? {
        switch currentUser?.themeRaw {
        case "light": return .light
        case "auto": return nil
        default: return .dark
        }
    }

    func restoreSession(context: ModelContext) {
        guard let email = UserDefaults.standard.string(forKey: sessionKey) else { return }
        if let started = UserDefaults.standard.object(forKey: sessionDateKey) as? Date {
            guard Date().timeIntervalSince(started) < sessionLifetime else {
                logout()
                return
            }
        } else {
            // Sessão antiga, sem data gravada: passa a contar a partir de agora.
            UserDefaults.standard.set(Date(), forKey: sessionDateKey)
        }
        let descriptor = FetchDescriptor<UserAccount>(predicate: #Predicate { $0.email == email })
        currentUser = try? context.fetch(descriptor).first
        if currentUser == nil { logout() }
    }

    private func startSession(email: String) {
        UserDefaults.standard.set(email, forKey: sessionKey)
        UserDefaults.standard.set(Date(), forKey: sessionDateKey)
    }

    enum AuthError: LocalizedError {
        case emailInUse, invalidCredentials, weakPassword, weakNewPassword
        case invalidNameOrEmail, locked, wrongCurrentPassword
        var errorDescription: String? {
            switch self {
            case .emailInUse: return "Já existe uma conta com este e-mail."
            case .invalidCredentials: return "E-mail ou senha incorretos."
            case .weakPassword: return "A senha precisa ter de 8 a 72 caracteres."
            case .weakNewPassword: return "A nova senha precisa ter de 8 a 72 caracteres."
            case .invalidNameOrEmail: return "Preencha nome e um e-mail válido."
            case .locked: return "Muitas tentativas. Aguarde 15 minutos."
            case .wrongCurrentPassword: return "Senha atual incorreta."
            }
        }
    }

    func register(name: String, email: String, password: String, context: ModelContext) throws {
        let cleanName = String(name.trimmingCharacters(in: .whitespaces).prefix(80))
        let cleanEmail = String(email.trimmingCharacters(in: .whitespaces).lowercased().prefix(200))
        guard !cleanName.isEmpty,
              cleanEmail.range(of: #"^\S+@\S+\.\S+$"#, options: .regularExpression) != nil
        else { throw AuthError.invalidNameOrEmail }
        guard (8...72).contains(password.count) else { throw AuthError.weakPassword }
        let descriptor = FetchDescriptor<UserAccount>(predicate: #Predicate { $0.email == cleanEmail })
        if let existing = try? context.fetch(descriptor), !existing.isEmpty { throw AuthError.emailInUse }

        let salt = UUID().uuidString
        let user = UserAccount(name: cleanName, email: cleanEmail,
                               passwordHash: Self.hash(password: password, salt: salt), salt: salt)
        context.insert(user)
        for (n, icon, color) in DefaultCategories.expense {
            context.insert(FinCategory(ownerEmail: cleanEmail, name: n, icon: icon, colorHex: color, isExpense: true))
        }
        for (n, icon, color) in DefaultCategories.income {
            context.insert(FinCategory(ownerEmail: cleanEmail, name: n, icon: icon, colorHex: color, isExpense: false))
        }
        try context.save()
        currentUser = user
        startSession(email: cleanEmail)
    }

    func login(email: String, password: String, context: ModelContext) throws {
        let cleanEmail = email.trimmingCharacters(in: .whitespaces).lowercased()
        let descriptor = FetchDescriptor<UserAccount>(predicate: #Predicate { $0.email == cleanEmail })
        guard let user = try? context.fetch(descriptor).first else {
            throw AuthError.invalidCredentials
        }
        if let lockedUntil = user.lockedUntil, lockedUntil > Date() {
            throw AuthError.locked
        }
        guard user.passwordHash == Self.hash(password: password, salt: user.salt) else {
            // 5 senhas erradas seguidas bloqueiam por 15 minutos.
            user.failedLogins += 1
            if user.failedLogins >= 5 {
                user.failedLogins = 0
                user.lockedUntil = Date().addingTimeInterval(15 * 60)
            }
            try? context.save()
            throw AuthError.invalidCredentials
        }
        user.failedLogins = 0
        user.lockedUntil = nil
        try? context.save()
        currentUser = user
        startSession(email: cleanEmail)
    }

    func logout() {
        currentUser = nil
        UserDefaults.standard.removeObject(forKey: sessionKey)
        UserDefaults.standard.removeObject(forKey: sessionDateKey)
    }

    /// Editar nome e aparência (persistidos por usuário).
    func updateProfile(name: String, themeRaw: String, context: ModelContext) {
        guard let user = currentUser else { return }
        let cleanName = String(name.trimmingCharacters(in: .whitespaces).prefix(80))
        if !cleanName.isEmpty { user.name = cleanName }
        user.themeRaw = ["auto", "light", "dark"].contains(themeRaw) ? themeRaw : "dark"
        try? context.save()
        objectWillChange.send()
    }

    /// Trocar senha mantendo a sessão atual (renova o prazo de 30 dias).
    func changePassword(current: String, new: String, context: ModelContext) throws {
        guard let user = currentUser else { return }
        guard user.passwordHash == Self.hash(password: current, salt: user.salt) else {
            throw AuthError.wrongCurrentPassword
        }
        guard (8...72).contains(new.count) else { throw AuthError.weakNewPassword }
        let salt = UUID().uuidString
        user.salt = salt
        user.passwordHash = Self.hash(password: new, salt: salt)
        user.failedLogins = 0
        user.lockedUntil = nil
        try context.save()
        startSession(email: user.email)
    }

    /// Excluir conta e todos os dados do usuário. Irreversível.
    func deleteAccount(context: ModelContext) {
        guard let user = currentUser else { return }
        let email = user.email
        func deleteAll<T: PersistentModel>(_ type: T.Type, owner: KeyPath<T, String>) {
            let descriptor = FetchDescriptor<T>()
            if let items = try? context.fetch(descriptor) {
                for item in items where item[keyPath: owner] == email {
                    context.delete(item)
                }
            }
        }
        deleteAll(Transaction.self, owner: \.ownerEmail)
        deleteAll(FinCategory.self, owner: \.ownerEmail)
        deleteAll(Goal.self, owner: \.ownerEmail)
        deleteAll(Budget.self, owner: \.ownerEmail)
        if let bills = try? context.fetch(FetchDescriptor<Bill>()) {
            for bill in bills where bill.ownerEmail == email {
                NotificationService.cancelBillReminder(bill)
                context.delete(bill)
            }
        }
        context.delete(user)
        try? context.save()
        logout()
    }

    static func hash(password: String, salt: String) -> String {
        let data = Data((salt + ":" + password).utf8)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
