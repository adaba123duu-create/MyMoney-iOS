import SwiftUI
import UIKit

// MARK: - Sistema visual MyMoney
//
// Grade de espaçamento: múltiplos de 4/8pt. Margem lateral: 20pt.
// Respiro entre seções: 24–32pt. Cantos: card 20, botão 16, campo 14.
// Tipografia: largeTitle 34 bold · title 22 bold · headline 17 semibold ·
// body 15 · caption 12 · micro-label 11 uppercase tracking +0.08em.
// Cor: UM gradiente de marca (card de saldo + CTA primário). Verde/vermelho
// apenas semânticos. Zero emoji — somente SF Symbols semibold.

// MARK: Formatação

extension Double {
    func brl(hidden: Bool = false) -> String {
        hidden ? "R$ ••••"
            : formatted(.currency(code: "BRL").locale(Locale(identifier: "pt_BR")))
    }
    var brlCompact: String {
        if abs(self) >= 1000 {
            return "R$ " + (self / 1000).formatted(.number.precision(.fractionLength(1))) + " mil"
        }
        return formatted(.currency(code: "BRL").precision(.fractionLength(0)).locale(Locale(identifier: "pt_BR")))
    }
}

// MARK: Paleta

extension Color {
    init(hex: String) {
        let value = UInt64(hex, radix: 16) ?? 0x8E8E93
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }

    /// Cor que responde ao tema (Automática/Clara/Escura dos Ajustes).
    init(lightHex: String, darkHex: String) {
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? darkHex : lightHex))
        })
    }
    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    static let bg = Color(lightHex: "F2F4F8", darkHex: "0A0E17")          // fundo
    static let surface = Color(lightHex: "FFFFFF", darkHex: "121826")     // superfícies / cards
    static let surfaceRaised = Color(lightHex: "E8ECF3", darkHex: "182036")

    /// Semânticas refinadas — receita e despesa, nada além disso.
    static let income = Color(lightHex: "0B8A5F", darkHex: "2EE6A8")
    static let expense = Color(lightHex: "D92D20", darkHex: "FF6B6B")
    static let warning = Color(lightHex: "B54708", darkHex: "FFB454")

    /// Acento único para estados ativos/links (azul contido, sem neon).
    static let accent = Color(lightHex: "2E5BCC", darkHex: "5B8CFF")

    // Compatibilidade com nomes usados nas telas
    static let brand = Color.income
    static let brandBlue = Color.accent
    static let brandPurple = Color(lightHex: "5B4BD6", darkHex: "8B7CFF")
    static let danger = Color.expense

    static let textPrimary = Color(light: .black, dark: .white)
    static let textSecondary = Color(light: UIColor.black.withAlphaComponent(0.60),
                                     dark: UIColor.white.withAlphaComponent(0.60))
    static let textTertiary = Color(light: UIColor.black.withAlphaComponent(0.42),
                                    dark: UIColor.white.withAlphaComponent(0.42))
    static let hairline = Color(light: UIColor.black.withAlphaComponent(0.08),
                                dark: UIColor.white.withAlphaComponent(0.06))
    static let glassStroke = Color.hairline
    static let glassFill = Color.surface

    static let chartPalette: [Color] = [
        Color(hex: "2EE6A8"), Color(hex: "5B8CFF"), Color(hex: "8B7CFF"),
        Color(hex: "FF8FA3"), Color(hex: "FFB454"), Color(hex: "FFD60A"),
        Color(hex: "64D2FF"), Color(hex: "BF5AF2"), Color(hex: "30D5C8"),
        Color(hex: "98989F")
    ]
}

extension LinearGradient {
    /// Gradiente de marca profundo e elegante — reservado ao card de
    /// saldo e ao CTA primário. Verde escuro → azul → roxo, sem neon.
    static let brand = LinearGradient(
        colors: [Color(hex: "0E5C46"), Color(hex: "14467C"), Color(hex: "3D2A7A")],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let brandHorizontal = LinearGradient(
        colors: [Color(hex: "0E5C46"), Color(hex: "14467C"), Color(hex: "3D2A7A")],
        startPoint: .leading, endPoint: .trailing)
    static let income = LinearGradient(
        colors: [Color(hex: "2EE6A8"), Color(hex: "1FBF92")],
        startPoint: .leading, endPoint: .trailing)
    static let expense = LinearGradient(
        colors: [Color(hex: "FF6B6B"), Color(hex: "E5534B")],
        startPoint: .leading, endPoint: .trailing)
}

// MARK: Tipografia

extension Font {
    static let mmLargeTitle = Font.system(size: 34, weight: .bold)
    static let mmTitle = Font.system(size: 22, weight: .bold)
    static let mmHeadline = Font.system(size: 17, weight: .semibold)
    static let mmBody = Font.system(size: 15)
    static let mmBodyMedium = Font.system(size: 15, weight: .medium)
    static let mmCaption = Font.system(size: 12)
    static let mmBalance = Font.system(size: 36, weight: .bold, design: .rounded)
    static let mmMoney = Font.system(size: 15, weight: .semibold, design: .rounded)
    static let mmMoneyLarge = Font.system(size: 20, weight: .bold, design: .rounded)
}

// MARK: Haptics

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

extension View {
    func hapticOnTap() -> some View {
        simultaneousGesture(TapGesture().onEnded { Haptics.tap() })
    }
}

// MARK: Fundo

/// Fundo #0A0E17 com um único brilho ambiente muito sutil no topo.
struct AppBackground: View {
    var orbs: Bool = true
    var body: some View {
        ZStack {
            Color.bg
            if orbs {
                RadialGradient(colors: [Color(lightHex: "DCE6FF", darkHex: "16233F").opacity(0.9), .clear],
                               center: .top, startRadius: 0, endRadius: 520)
            }
        }
        .ignoresSafeArea()
    }
}

extension View {
    func premiumBackground(orbs: Bool = true) -> some View {
        background(AppBackground(orbs: orbs))
    }
    func tabBarClearance() -> some View {
        contentMargins(.bottom, 104, for: .scrollContent)
    }
}

// MARK: Card de superfície

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 20
    var padding: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surface,
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.hairline, lineWidth: 1))
            .shadow(color: .black.opacity(0.28), radius: 12, x: 0, y: 6)
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 20, padding: CGFloat = 20) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { content.glassCard() }
}

/// Divisor hairline com inset alinhado ao conteúdo (ícone 40 + respiro 12).
struct InsetDivider: View {
    var leadingInset: CGFloat = 52
    var body: some View {
        Rectangle()
            .fill(Color.hairline)
            .frame(height: 1)
            .padding(.leading, leadingInset)
    }
}

// MARK: Botões

/// CTA primário: altura 56, cantos 16, gradiente de marca, press 0.98.
struct GradientButtonStyle: ButtonStyle {
    var enabled: Bool = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.mmHeadline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(LinearGradient.brandHorizontal,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 1))
            .shadow(color: .black.opacity(enabled ? 0.35 : 0), radius: 12, x: 0, y: 6)
            .opacity(enabled ? (configuration.isPressed ? 0.88 : 1) : 0.35)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

/// Botão secundário de superfície.
struct GlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.mmHeadline)
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Color.surfaceRaised,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.hairline, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

// MARK: Campos

struct GlassFieldModifier: ViewModifier {
    var focused: Bool = false
    func body(content: Content) -> some View {
        content
            .font(.mmBody)
            .foregroundStyle(Color.textPrimary)
            .tint(.accent)
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(Color.surface,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(focused ? AnyShapeStyle(LinearGradient.brandHorizontal)
                                          : AnyShapeStyle(Color.hairline),
                                  lineWidth: focused ? 1.5 : 1))
            .animation(.easeInOut(duration: 0.2), value: focused)
    }
}

extension View {
    func glassField(focused: Bool = false) -> some View {
        modifier(GlassFieldModifier(focused: focused))
    }
}

/// Campo com label acima (padrão login premium).
struct LabeledField<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            MicroLabel(text: label)
            content
        }
    }
}

struct IconField<Content: View>: View {
    let icon: String
    var focused: Bool = false
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.textTertiary)
                .frame(width: 20)
            content
        }
        .glassField(focused: focused)
    }
}

// MARK: Rótulos e cabeçalhos

/// Micro-label: 11pt, caixa alta, tracking +0.08em, cor secundária.
struct MicroLabel: View {
    let text: String
    var color: Color = .textSecondary
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(0.88)
            .foregroundStyle(color)
    }
}

struct SectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.mmTitle)
                .tracking(-0.3)
                .foregroundStyle(Color.textPrimary)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.accent)
                    .frame(minHeight: 44)
            }
        }
    }
}

/// Ícone SF Symbol semibold em quadrado arredondado 40pt,
/// fundo translúcido da cor da categoria.
struct IconBadge: View {
    let icon: String
    var color: Color = .accent
    var size: CGFloat = 40
    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.14),
                        in: RoundedRectangle(cornerRadius: size * 0.30, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .strokeBorder(color.opacity(0.16), lineWidth: 1))
    }
}

/// Avatar com iniciais — superfície elevada, sem gradiente chamativo.
struct AvatarView: View {
    let name: String
    var size: CGFloat = 48
    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "M" : letters.uppercased()
    }
    var body: some View {
        Text(initials)
            .font(.system(size: size * 0.36, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(LinearGradient.brand, in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1))
    }
}

// MARK: Chips e seleção

struct FilterChip: View {
    let title: String
    var icon: String? = nil
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(title).font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(selected ? Color.textPrimary : Color.textSecondary)
            .padding(.horizontal, 16)
            .frame(minHeight: 40)
            .background(selected ? Color.surfaceRaised : Color.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? Color.textPrimary.opacity(0.22) : Color.hairline,
                                            lineWidth: 1))
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: selected)
    }
}

/// Seletor segmentado sobre superfície, seleção em pílula elevada.
struct PremiumSegmented<T: Hashable>: View {
    let options: [(value: T, title: String)]
    @Binding var selection: T
    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                Button {
                    Haptics.tap()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(selection == option.value ? Color.textPrimary : Color.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background {
                            if selection == option.value {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.surfaceRaised)
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Color.textPrimary.opacity(0.10), lineWidth: 1))
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Color.hairline, lineWidth: 1))
    }
}

// MARK: Progresso

/// Barra fina com trilha de fundo, animada em spring.
struct GradientProgressBar: View {
    var progress: Double
    var gradient: LinearGradient = .income
    var height: CGFloat = 6
    @State private var animated: Double = 0
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.textPrimary.opacity(0.08))
                Capsule().fill(gradient)
                    .frame(width: max(geo.size.width * min(max(animated, 0), 1), height))
            }
        }
        .frame(height: height)
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.9).delay(0.1)) {
                animated = progress
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.spring(response: 0.7, dampingFraction: 0.9)) { animated = newValue }
        }
    }
}

/// Anel fino (lineWidth 8), gradiente de marca, ponta arredondada,
/// percentual central 17 bold.
struct ProgressRing: View {
    var progress: Double
    var size: CGFloat = 72
    var lineWidth: CGFloat = 8
    @State private var animated: Double = 0
    var body: some View {
        ZStack {
            Circle().stroke(Color.textPrimary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(animated, 0), 1))
                .stroke(LinearGradient.brand,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int((progress * 100).rounded()))%")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .tracking(-0.3)
                .foregroundStyle(Color.textPrimary)
                .contentTransition(.numericText())
        }
        .frame(width: size, height: size)
        .onAppear {
            withAnimation(.spring(response: 1.0, dampingFraction: 0.9).delay(0.1)) {
                animated = progress
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.spring(response: 0.8, dampingFraction: 0.9)) { animated = newValue }
        }
    }
}

// MARK: Animação de entrada

struct FadeInModifier: ViewModifier {
    var delay: Double = 0
    @State private var visible = false
    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 12)
            .onAppear {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.9).delay(delay)) {
                    visible = true
                }
            }
    }
}

extension View {
    func fadeIn(delay: Double = 0) -> some View { modifier(FadeInModifier(delay: delay)) }
}

// MARK: Linha de movimentação

/// Linha profissional: ícone 40pt, título 15 medium, subtítulo 12,
/// valor tabular à direita com centavos alinhados.
struct TransactionRow: View {
    let transaction: Transaction
    var hidden: Bool = false
    var category: FinCategory? = nil

    private var isIncome: Bool { transaction.type == .income }
    private var icon: String {
        category?.icon ?? (isIncome ? "arrow.down.left" : "arrow.up.right")
    }
    private var color: Color {
        if let category { return Color(hex: category.colorHex) }
        return isIncome ? .income : .expense
    }

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(icon: icon, color: color, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.title)
                    .font(.mmBodyMedium)
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text("\(transaction.displayCategoryName) · \(transaction.date.ddMMyyyy)")
                    .font(.mmCaption)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 12)
            Text((isIncome ? "+" : "−") + transaction.amount.brl(hidden: hidden))
                .font(.mmMoney)
                .monospacedDigit()
                .tracking(-0.2)
                .foregroundStyle(isIncome ? Color.income : Color.textPrimary)
                .contentTransition(.numericText())
        }
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

// MARK: Estado vazio

struct EmptyState: View {
    let icon: String
    let title: String
    let message: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Color.textSecondary)
                .frame(width: 72, height: 72)
                .background(Color.surface, in: Circle())
                .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1))
            Text(title)
                .font(.mmHeadline)
                .foregroundStyle(Color.textPrimary)
            Text(message)
                .font(.mmBody)
                .foregroundStyle(Color.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fadeIn()
    }
}

// MARK: Linhas de lista

extension View {
    func premiumRow() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
    }
}

struct ListSectionHeader: View {
    let title: String
    var body: some View {
        MicroLabel(text: title)
            .padding(.top, 16)
            .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 4, trailing: 20))
    }
}

/// Linha de menu/ajuste padrão: ícone 40, título 15 medium,
/// subtítulo 12 opcional, chevron discreto.
struct MenuRow: View {
    let icon: String
    var color: Color = .accent
    let title: String
    var subtitle: String? = nil
    var showsChevron: Bool = true
    var body: some View {
        HStack(spacing: 12) {
            IconBadge(icon: icon, color: color, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.mmBodyMedium)
                    .foregroundStyle(Color.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.mmCaption)
                        .foregroundStyle(Color.textSecondary)
                }
            }
            Spacer(minLength: 12)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.textTertiary)
            }
        }
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}
