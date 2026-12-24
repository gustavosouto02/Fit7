import SwiftUI

/// Linha de alimento: nome → pílula de gramas → kcal (só o número; "kcal" fica no cabeçalho da refeição).
/// Swipe (Duplicar/Apagar) é da lista que usa a linha.
public struct FoodRow: View {
    private let nome: String
    private let detalhe: String?
    private let gramas: String
    private let kcal: String
    private let estimado: Bool
    private let aoTocarGramas: (() -> Void)?
    private let aoTocar: (() -> Void)?

    public init(
        _ nome: String,
        gramas: String,
        kcal: String,
        detalhe: String? = nil,
        estimado: Bool = false,
        aoTocarGramas: (() -> Void)? = nil,
        aoTocar: (() -> Void)? = nil
    ) {
        self.nome = nome
        self.detalhe = detalhe
        self.gramas = gramas
        self.kcal = kcal
        self.estimado = estimado
        self.aoTocarGramas = aoTocarGramas
        self.aoTocar = aoTocar
    }

    public var body: some View {
        HStack(spacing: Spacing.s3) {
            VStack(alignment: .leading, spacing: Spacing.s1) {
                Text(nome)
                    .font(Font.fit7.callout)
                    .foregroundStyle(Color.fit7.textPrimary)
                    .lineLimit(2)
                if let detalhe {
                    Text(detalhe)
                        .font(Font.fit7.caption)
                        .foregroundStyle(Color.fit7.textSecondary)
                        .lineLimit(1)
                }
                if estimado {
                    StatusBadge("Estimado · trocar", icone: "sparkles", tipo: .atencao)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .onTapGesture { aoTocar?() }
            .allowsHitTesting(aoTocar != nil)

            // Sem ação própria, a cápsula é só texto e o toque vai para quem envolve a linha
            // (no Diário, a linha inteira abre a edição).
            if let aoTocarGramas {
                Button(action: aoTocarGramas) { capsulaDeGramas }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(gramas), alterar quantidade")
            } else {
                capsulaDeGramas
            }

            Text(kcal)
                .font(Font.fit7.subheadline)
                .monospacedDigit()
                .foregroundStyle(Color.fit7.textSecondary)
                .frame(minWidth: 64, alignment: .trailing)
                .accessibilityLabel("\(kcal) quilocalorias")
        }
        .frame(minHeight: 52)
    }

    private var capsulaDeGramas: some View {
        Text(gramas)
            .font(Font.fit7.kpiSmall)
            .monospacedDigit()
            .foregroundStyle(Color.fit7.textPrimary)
            .padding(.horizontal, Spacing.s2)
            .frame(height: 28)
            .background(Color.fit7.bgFill, in: .capsule)
            .frame(minHeight: Metrics.touchMin)
    }
}

#if DEBUG
#Preview("FoodRow") {
    PreviewTemas {
        FoodRow("Frango, peito, sem pele, grelhado", gramas: "100 g", kcal: "159")
        FoodRow("Arroz, tipo 1, cozido", gramas: "90 g", kcal: "115", detalhe: "2 × Colher de arroz cheia")
        FoodRow("Asinha de frango frita", gramas: "70 g", kcal: "204", estimado: true)
    }
}
#endif
