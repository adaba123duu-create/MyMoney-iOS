import SwiftUI
import SwiftData

struct AuthView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @State private var isRegistering = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var errorMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field { case name, email, password }

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    logoHeader.fadeIn()

                    VStack(spacing: 24) {
                        PremiumSegmented(options: [(false, "Entrar"), (true, "Criar conta")],
                                         selection: $isRegistering)
                        fields

                        if let errorMessage {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Color.expense)
                                Text(errorMessage)
                                    .font(.mmBody)
                                    .foregroundStyle(Color.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(16)
                            .background(Color.expense.opacity(0.10),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.expense.opacity(0.30), lineWidth: 1))
                            .transition(.opacity)
                        }

                        Button {
                            Haptics.tap()
                            submit()
                        } label: {
                            Text(isRegistering ? "Criar minha conta" : "Entrar")
                        }
                        .buttonStyle(GradientButtonStyle())
                    }
                    .fadeIn(delay: 0.08)

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.textTertiary)
                            .padding(.top, 1)
                        Text("Seus dados ficam salvos neste aparelho, separados por conta, e continuam aqui quando você fechar e abrir o app.")
                            .font(.mmCaption)
                            .foregroundStyle(Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .fadeIn(delay: 0.16)
                }
                .padding(.horizontal, 20)
                .padding(.top, 64)
                .padding(.bottom, 32)
                .animation(.spring(response: 0.45, dampingFraction: 0.9), value: errorMessage)
                .animation(.spring(response: 0.45, dampingFraction: 0.9), value: isRegistering)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    /// Logo tipográfica: marca pequena + nome grande, sem ornamento.
    private var logoHeader: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "wallet.bifold.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(LinearGradient.brand,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.16), lineWidth: 1))
            VStack(alignment: .leading, spacing: 6) {
                Text("MyMoney")
                    .font(.mmLargeTitle)
                    .tracking(-0.6)
                    .foregroundStyle(Color.textPrimary)
                Text("Controle financeiro inteligente")
                    .font(.mmBody)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    private var fields: some View {
        VStack(spacing: 20) {
            if isRegistering {
                LabeledField(label: "Nome") {
                    TextField("Seu nome", text: $name)
                        .textContentType(.name)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .name)
                        .glassField(focused: focusedField == .name)
                        .onChange(of: name) { _, newValue in
                            if newValue.count > 80 { name = String(newValue.prefix(80)) }
                        }
                }
                .transition(.opacity)
            }
            LabeledField(label: "E-mail") {
                TextField("voce@email.com", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .email)
                    .glassField(focused: focusedField == .email)
            }
            LabeledField(label: "Senha") {
                HStack(spacing: 12) {
                    Group {
                        if showPassword {
                            TextField("Sua senha", text: $password)
                        } else {
                            SecureField("Sua senha", text: $password)
                        }
                    }
                    .textContentType(isRegistering ? .newPassword : .password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .password)

                    Button {
                        showPassword.toggle()
                    } label: {
                        Image(systemName: showPassword ? "eye.slash" : "eye")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.textTertiary)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showPassword ? "Ocultar senha" : "Mostrar senha")
                }
                .glassField(focused: focusedField == .password)
                if isRegistering {
                    Text("De 8 a 72 caracteres.")
                        .font(.mmCaption)
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
    }

    private func submit() {
        errorMessage = nil
        do {
            if isRegistering {
                try auth.register(name: name, email: email, password: password, context: context)
            } else {
                try auth.login(email: email, password: password, context: context)
            }
            Haptics.success()
        } catch {
            withAnimation { errorMessage = error.localizedDescription }
        }
    }
}
