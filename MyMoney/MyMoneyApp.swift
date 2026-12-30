import SwiftUI
import SwiftData

@main
struct MyMoneyApp: App {
    @StateObject private var auth = AuthService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(auth)
                .preferredColorScheme(auth.preferredColorScheme)
                .tint(.accent)
        }
        .modelContainer(for: [UserAccount.self, Transaction.self, FinCategory.self,
                              Goal.self, Budget.self, Bill.self])
    }
}

struct RootView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context

    var body: some View {
        Group {
            if auth.isLoggedIn {
                MainTabView()
                    .transition(.opacity)
            } else {
                AuthView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: auth.isLoggedIn)
        .onAppear {
            auth.restoreSession(context: context)
            NotificationService.requestPermission()
        }
    }
}

// MARK: - Navegação principal com tab bar flutuante de vidro

enum AppTab: Int, CaseIterable {
    case home, transactions, goals, more
}

struct MainTabView: View {
    @State private var tab: AppTab = .home
    @State private var showingNewTransaction = false

    var body: some View {
        ZStack(alignment: .bottom) {
            AppBackground()

            // Telas mantidas vivas para preservar pilha de navegação e rolagem
            Group {
                DashboardView(selectTab: { tab = $0 }).tabLayer(active: tab == .home)
                TransactionsView().tabLayer(active: tab == .transactions)
                GoalsView().tabLayer(active: tab == .goals)
                MoreView().tabLayer(active: tab == .more)
            }

            tabBar
                .padding(.horizontal, 18)
                .padding(.bottom, 10)
        }
        .sheet(isPresented: $showingNewTransaction) { TransactionEditorView() }
    }

    private var tabBar: some View {
        HStack(spacing: 2) {
            tabButton(.home, title: "Início", icon: "house", activeIcon: "house.fill")
            tabButton(.transactions, title: "Movim.", icon: "arrow.left.arrow.right", activeIcon: "arrow.left.arrow.right")

            // Botão central de adicionar em gradiente
            Button {
                Haptics.tap()
                showingNewTransaction = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(LinearGradient.brand, in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.28), lineWidth: 1))
                    .shadow(color: .black.opacity(0.4), radius: 12, x: 0, y: 6)
            }
            .buttonStyle(.plain)
            .offset(y: -16)
            .padding(.horizontal, 6)
            .accessibilityLabel("Nova movimentação")

            tabButton(.goals, title: "Metas", icon: "target", activeIcon: "target")
            tabButton(.more, title: "Mais", icon: "ellipsis.circle", activeIcon: "ellipsis.circle.fill")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .background(Color.bg.opacity(0.55), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous)
            .strokeBorder(LinearGradient(colors: [Color.textPrimary.opacity(0.18), Color.textPrimary.opacity(0.05)],
                                         startPoint: .top, endPoint: .bottom), lineWidth: 1))
        .shadow(color: .black.opacity(0.45), radius: 20, x: 0, y: 10)
    }

    private func tabButton(_ target: AppTab, title: String, icon: String, activeIcon: String) -> some View {
        let selected = tab == target
        return Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { tab = target }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: selected ? activeIcon : icon)
                    .font(.system(size: 20, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(selected ? Color.textPrimary : Color.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.textPrimary.opacity(0.08))
                }
            }
            .scaleEffect(selected ? 1.04 : 1)
        }
        .buttonStyle(.plain)
    }
}

private extension View {
    /// Mostra/esconde a camada da aba sem destruí-la.
    func tabLayer(active: Bool) -> some View {
        opacity(active ? 1 : 0)
            .allowsHitTesting(active)
            .accessibilityHidden(!active)
    }
}

// MARK: - Aba "Mais"

struct MoreView: View {
    @EnvironmentObject private var auth: AuthService

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    profileHeader
                        .fadeIn()
                    menuLink(icon: "chart.pie.fill", color: .accent,
                             title: "Relatórios e gráficos",
                             subtitle: "Para onde vai seu dinheiro") { ChartsView() }
                        .fadeIn(delay: 0.06)
                    menuLink(icon: "gauge.with.dots.needle.50percent", color: .brandPurple,
                             title: "Orçamentos",
                             subtitle: "Limites mensais por categoria") { BudgetsView() }
                        .fadeIn(delay: 0.12)
                    menuLink(icon: "bell.badge.fill", color: .warning,
                             title: "Lembretes e contas",
                             subtitle: "Contas a pagar e alertas") { BillsView() }
                        .fadeIn(delay: 0.18)
                    menuLink(icon: "gearshape.fill", color: .income,
                             title: "Ajustes e categorias",
                             subtitle: "Conta, preferências e categorias") { SettingsView() }
                        .fadeIn(delay: 0.24)
                    Spacer(minLength: 90)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("Mais")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }

    private var profileHeader: some View {
        HStack(spacing: 14) {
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
            }
            Spacer()
        }
        .glassCard(padding: 20)
    }

    private func menuLink<Destination: View>(icon: String, color: Color,
                                             title: String, subtitle: String,
                                             @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 14) {
                IconBadge(icon: icon, color: color, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.mmBodyMedium)
                        .foregroundStyle(Color.textPrimary)
                    Text(subtitle)
                        .font(.mmCaption)
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.textTertiary)
            }
            .glassCard(padding: 16)
        }
        .buttonStyle(.plain)
    }
}
