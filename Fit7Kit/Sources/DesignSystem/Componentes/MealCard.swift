import SwiftUI

/// Seção de refeição do Diário. Cabeçalho de 56 pt: nome + subtotal + chevron. Vazia: nome apagado e "—".
public struct MealCard<Linhas: View>: View {
    private let titulo: String
    /// Subtotal já formatado ("588 kcal"). `nil` = refeição vazia.
    private let subtotal: String?
    @Binding private var aberto: Bool
    private let linhas: Linhas

    public init(_ titulo: String, subtotal: String?, aberto: Binding<Bool>, @ViewBuilder linhas: () -> Linhas) {
        self.titulo = titulo
        self.subtotal = subtotal
        _aberto = aberto
        self.linhas = linhas()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { aberto.toggle() }
            } label: {
                HStack(spacing: Spacing.s2) {
                    Text(titulo)
                        .font(Font.fit7.headline)
                        .foregroundStyle(subtotal == nil ? Color.fit7.textSecondary : Color.fit7.textPrimary)
                    Spacer()
                    Text(subtotal ?? "—")
                        .font(Font.fit7.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.fit7.textSecondary)
                    if subtotal != nil {
                        Image(systemName: "chevron.right")
                            .font(Font.fit7.footnote.weight(.semibold))
                            .foregroundStyle(Color.fit7.textTertiary)
                            .rotationEffect(.degrees(aberto ? 90 : 0))
                    }
                }
                .frame(minHeight: 56)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(subtotal == nil)
            .accessibilityValue(aberto ? "aberta" : "fechada")

            if aberto, subtotal != nil {
                Divider().overlay(Color.fit7.borderHairline)
                linhas
            }
        }
        .padding(.horizontal, Spacing.s4)
        .background(Color.fit7.bgSurface, in: .rect(cornerRadius: Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(Color.fit7.borderHairline, lineWidth: Metrics.hairline)
        )
    }
}

#if DEBUG
private struct MealCardDemo: View {
    @State private var almoco = true
    @State private var jantar = false
    var body: some View {
        MealCard("Almoço", subtotal: "540 kcal", aberto: $almoco) {
            FoodRow("Arroz, tipo 1, cozido", gramas: "80 g", kcal: "102")
            FoodRow("Feijão, carioca, cozido", gramas: "70 g", kcal: "53")
        }
        MealCard("Jantar", subtotal: nil, aberto: $jantar) { EmptyView() }
    }
}

#Preview("MealCard") {
    PreviewTemas { MealCardDemo() }
}
#endif
