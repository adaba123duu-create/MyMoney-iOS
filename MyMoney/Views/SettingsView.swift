import SwiftUI
import SwiftData

struct SettingsView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Query private var categories: [FinCategory]
    @Query private var transactions: [Transaction]
    @Query private var budgets: [Budget]
    @State private var showingNewCategory = false
    @State private var pendingDeleteCategory: FinCategory?

    // Editar perfil
    @State private var profileName = ""
    @State private var themeRaw = "dark"
    @State private var profileMessage: String?
    // Trocar senha
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var passwordMessage: String?
    @State private var passwordIsError = false
    // Excluir conta
    @State private var deleteConfirmation = ""
    @State private var confirmingDeleteAccount = false
    @State private var deleteMessage: String?

    private var mine: [FinCategory] {
        categories.filter { $0.ownerEmail == auth.ownerEmail }.sorted { $0.name < $1.name }
    }

    var body: some View {
        List {
            Section {
                profileCard.premiumRow()
            }
            Section {
                accountCard.premiumRow()
            } header: {
                ListSectionHeader(title: "Sua conta")
            }
            Section {
                hideValuesRow.premiumRow()
            } header: {
                ListSectionHeader(title: "Preferências")
            }
            Section {
                categoryGroup(mine.filter { $0.isExpense })
            } header: {
                ListSectionHeader(title: "Categorias de despesa")
            }
            Section {
                categoryGroup(mine.filter { !$0.isExpense })
            } header: {
                ListSectionHeader(title: "Categorias de receita")
            }
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Excluir uma categoria mantém as movimentações e remove o orçamento dela.")
                        .font(.mmCaption)
                        .foregroundStyle(Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button { showingNewCategory = true } label: {
                        MenuRow(icon: "plus", color: .income,
                                title: "Nova categoria",
                                subtitle: "Ícone e cor personalizados",
                                showsChevron: false)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.surface)
                .premiumRow()
            }
            Section {
                changePasswordCard.premiumRow()
            } header: {
                ListSectionHeader(title: "Trocar senha")
            }
            Section {
                Button(role: .destructive) {
                    Haptics.tap()
                    auth.logout()
                } label: {
                    HStack(spacing: 12) {
                        IconBadge(icon: "rectangle.portrait.and.arrow.right",
                                  color: .expense, size: 40)
                        Text("Sair da conta")
                            .font(.mmBodyMedium)
                            .foregroundStyle(Color.expense)
                        Spacer()
                    }
                    .frame(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)
                .background(Color.surface)
                .premiumRow()
            }
            Section {
                deleteAccountCard.premiumRow()
            } header: {
                ListSectionHeader(title: "Excluir conta e dados")
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .tabBarClearance()
        .navigationTitle("Ajustes")
        .toolbarBackground(.hidden, for: .navigationBar)
        .sheet(isPresented: $showingNewCategory) { CategoryEditorView() }
        .onAppear {
            profileName = auth.currentUser?.name ?? ""
            themeRaw = auth.currentUser?.themeRaw ?? "dark"
        }
        .confirmationDialog("Excluir categoria?",
                            isPresented: Binding(get: { pendingDeleteCategory != nil },
                                                 set: { if !$0 { pendingDeleteCategory = nil } }),
                            titleVisibility: .visible) {
            Button("Excluir", role: .destructive) {
                if let pendingDeleteCategory { deleteCategory(pendingDeleteCategory) }
                pendingDeleteCategory = nil
            }
            Button("Cancelar", role: .cancel) { pendingDeleteCategory = nil }
        } message: {
            Text("Excluir uma categoria mantém as movimentações e remove o orçamento dela.")
        }
        .confirmationDialog("Excluir conta e dados definitivamente?",
                            isPresented: $confirmingDeleteAccount,
                            titleVisibility: .visible) {
            Button("Excluir definitivamente", role: .destructive) {
                auth.deleteAccount(context: context)
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Não pode ser desfeito.")
        }
    }

    private var profileCard: some View {
        HStack(spacing: 16) {
            AvatarView(name: auth.currentUser?.name ?? "MyMoney", size: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(auth.currentUser?.name ?? "")
                    .font(.mmHeadline)
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text(auth.currentUser?.email ?? "")
                    .font(.mmBody)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
                MicroLabel(text: "Conta local · dados neste aparelho")
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .glassCard()
        .fadeIn()
    }

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            LabeledField(label: "Nome") {
                TextField("Seu nome", text: $profileName)
                    .textContentType(.name)
                    .autocorrectionDisabled()
                    .glassField()
                    .onChange(of: profileName) { _, newValue in
                        if newValue.count > 80 { profileName = String(newValue.prefix(80)) }
                    }
            }
            VStack(alignment: .leading, spacing: 8) {
                MicroLabel(text: "Aparência")
                PremiumSegmented(options: [("auto", "Automática"), ("light", "Clara"), ("dark", "Escura")],
                                 selection: $themeRaw)
            }
            if let profileMessage {
                Text(profileMessage)
                    .font(.mmBody)
                    .foregroundStyle(Color.income)
            }
            Button {
                Haptics.success()
                auth.updateProfile(name: profileName, themeRaw: themeRaw, context: context)
                profileName = auth.currentUser?.name ?? profileName
                profileMessage = "Preferências salvas."
            } label: {
                Text("Salvar")
            }
            .buttonStyle(GradientButtonStyle())
        }
        .glassCard()
    }

    private var hideValuesRow: some View {
        Group {
            if let user = auth.currentUser {
                HStack(spacing: 12) {
                    IconBadge(icon: "eye.slash.fill", color: .accent, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ocultar valores")
                            .font(.mmBodyMedium)
                            .foregroundStyle(Color.textPrimary)
                        Text("Esconde saldos e valores nas telas")
                            .font(.mmCaption)
                            .foregroundStyle(Color.textSecondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { user.hideValues },
                        set: { user.hideValues = $0; try? context.save() }
                    ))
                    .labelsHidden()
                    .tint(.income)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 64)
                .background(Color.surface)
            }
        }
    }

    private var changePasswordCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            LabeledField(label: "Senha atual") {
                SecureField("Senha atual", text: $currentPassword)
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .glassField()
            }
            LabeledField(label: "Nova senha") {
                SecureField("Nova senha", text: $newPassword)
                    .textContentType(.newPassword)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .glassField()
            }
            if let passwordMessage {
                Text(passwordMessage)
                    .font(.mmBody)
                    .foregroundStyle(passwordIsError ? Color.expense : Color.income)
            }
            Button {
                do {
                    try auth.changePassword(current: currentPassword, new: newPassword, context: context)
                    currentPassword = ""
                    newPassword = ""
                    passwordIsError = false
                    passwordMessage = "Senha alterada."
                    Haptics.success()
                } catch {
                    passwordIsError = true
                    passwordMessage = error.localizedDescription
                }
            } label: {
                Text("Alterar")
            }
            .buttonStyle(GradientButtonStyle())
        }
        .glassCard()
    }

    private var deleteAccountCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Não pode ser desfeito. Digite EXCLUIR para confirmar.")
                .font(.mmBody)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField("EXCLUIR", text: $deleteConfirmation)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .glassField()
            if let deleteMessage {
                Text(deleteMessage)
                    .font(.mmBody)
                    .foregroundStyle(Color.expense)
            }
            Button(role: .destructive) {
                if deleteConfirmation == "EXCLUIR" {
                    deleteMessage = nil
                    confirmingDeleteAccount = true
                } else {
                    deleteMessage = "Digite EXCLUIR para confirmar."
                }
            } label: {
                Text("Excluir definitivamente")
            }
            .buttonStyle(GlassButtonStyle())
            .foregroundStyle(Color.expense)
        }
        .glassCard()
    }

    private func categoryGroup(_ list: [FinCategory]) -> some DynamicViewContent {
        ForEach(Array(list.enumerated()), id: \.element.id) { index, category in
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    IconBadge(icon: category.icon,
                              color: Color(hex: category.colorHex), size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(category.name)
                            .font(.mmBodyMedium)
                            .foregroundStyle(Color.textPrimary)
                        Text(category.isExpense ? "despesa" : "receita")
                            .font(.mmCaption)
                            .foregroundStyle(Color.textSecondary)
                    }
                    Spacer()
                    Button(role: .destructive) {
                        pendingDeleteCategory = category
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.textTertiary)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Excluir categoria \(category.name)")
                }
                .frame(minHeight: 56)
                if index < list.count - 1 { InsetDivider() }
            }
            .padding(.horizontal, 16)
            .background(Color.surface)
            .premiumRow()
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    pendingDeleteCategory = category
                } label: {
                    Label("Excluir", systemImage: "trash")
                }
            }
        }
    }

    /// Mantém as movimentações (viram "Sem categoria") e remove o orçamento.
    private func deleteCategory(_ category: FinCategory) {
        for tx in transactions
        where tx.ownerEmail == auth.ownerEmail && tx.categoryName == category.name {
            tx.categoryName = ""
        }
        for budget in budgets
        where budget.ownerEmail == auth.ownerEmail && budget.categoryName == category.name {
            context.delete(budget)
        }
        context.delete(category)
        try? context.save()
    }
}

// MARK: - Nova categoria

struct CategoryEditorView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var isExpense = true
    @State private var icon = "tag.fill"
    @State private var colorHex = "6C4DF6"
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    private let icons = ["tag.fill", "cart.fill", "house.fill", "car.fill", "heart.fill",
                         "gamecontroller.fill", "book.fill", "bag.fill", "banknote.fill",
                         "gift.fill", "pawprint.fill", "airplane"]
    private let colors = ["6C4DF6", "12B981", "0EA5E9", "F4516C",
                          "EC4899", "14B8A6", "F59E0B", "64748B"]

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        HStack(spacing: 12) {
                            IconBadge(icon: icon, color: Color(hex: colorHex), size: 48)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name.isEmpty ? "Nova categoria" : name)
                                    .font(.mmHeadline)
                                    .foregroundStyle(Color.textPrimary)
                                Text(isExpense ? "Categoria de despesa" : "Categoria de receita")
                                    .font(.mmCaption)
                                    .foregroundStyle(Color.textSecondary)
                            }
                            Spacer()
                        }
                        .glassCard(padding: 16)

                        LabeledField(label: "Nome") {
                            TextField("Ex.: Pets, Assinaturas", text: $name)
                                .focused($focused)
                                .glassField(focused: focused)
                                .onChange(of: name) { _, newValue in
                                    if newValue.count > 40 { name = String(newValue.prefix(40)) }
                                }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            MicroLabel(text: "Tipo")
                            PremiumSegmented(options: [(true, "Despesa"), (false, "Receita")],
                                             selection: $isExpense)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            MicroLabel(text: "Ícone")
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 6),
                                      spacing: 12) {
                                ForEach(icons, id: \.self) { option in
                                    Button {
                                        Haptics.tap()
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                            icon = option
                                        }
                                    } label: {
                                        Image(systemName: option)
                                            .font(.system(size: 18, weight: .semibold))
                                            .foregroundStyle(icon == option ? Color.textPrimary : Color.textSecondary)
                                            .frame(width: 48, height: 48)
                                            .background(icon == option ? Color.surfaceRaised : Color.surface,
                                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .strokeBorder(icon == option
                                                              ? Color(hex: colorHex).opacity(0.6)
                                                              : Color.hairline, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(option)
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            MicroLabel(text: "Cor")
                            HStack(spacing: 14) {
                                ForEach(colors, id: \.self) { hex in
                                    Button {
                                        Haptics.tap()
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                            colorHex = hex
                                        }
                                    } label: {
                                        Circle()
                                            .fill(Color(hex: hex))
                                            .frame(width: 36, height: 36)
                                            .overlay(Circle().strokeBorder(Color.textPrimary,
                                                                           lineWidth: colorHex == hex ? 2.5 : 0))
                                            .padding(4)
                                            .overlay(Circle().strokeBorder(
                                                colorHex == hex ? Color(hex: hex).opacity(0.6) : .clear,
                                                lineWidth: 1.5))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Cor \(hex)")
                                }
                                Spacer()
                            }
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.mmBody)
                                .foregroundStyle(Color.expense)
                        }

                        Button {
                            let cleanName = name.trimmingCharacters(in: .whitespaces)
                            guard !cleanName.isEmpty else {
                                errorMessage = "Dê um nome à categoria."
                                return
                            }
                            Haptics.success()
                            context.insert(FinCategory(ownerEmail: auth.ownerEmail, name: cleanName,
                                                       icon: icon, colorHex: colorHex,
                                                       isExpense: isExpense))
                            try? context.save()
                            dismiss()
                        } label: {
                            Text("Criar categoria")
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
            .navigationTitle("Nova categoria")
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
}
