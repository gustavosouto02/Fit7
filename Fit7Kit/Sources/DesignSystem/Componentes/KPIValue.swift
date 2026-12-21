import SwiftUI

/// Número protagonista com unidade e rótulo. Recebe o número já formatado (pt-BR, − tipográfico).
public struct KPIValue: View {
    public enum Tamanho: Sendable {
        /// Só a média semanal no card Hero.
        case hero
        /// Déficit e saldo.
        case large
        /// Subtotais.
        case medium
        /// Linhas.
        case small
    }

    private let valor: String
    private let unidade: String?
    private let rotulo: String?
    private let tamanho: Tamanho
    private let cor: Color
    @ScaledMetric(relativeTo: .largeTitle) private var tamanhoHero = Font.fit7.kpiHeroTamanho

    public init(
        _ valor: String,
        unidade: String? = nil,
        rotulo: String? = nil,
        tamanho: Tamanho = .large,
        cor: Color = Color.fit7.textPrimary
    ) {
        self.valor = valor
        self.unidade = unidade
        self.rotulo = rotulo
        self.tamanho = tamanho
        self.cor = cor
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let rotulo {
                Text(rotulo)
                    .font(Font.fit7.footnote)
                    .foregroundStyle(Color.fit7.textSecondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: Spacing.s1) {
                Text(valor)
                    .font(fonte)
                    .monospacedDigit()
                    .foregroundStyle(cor)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unidade {
                    Text(unidade)
                        .font(fonteDaUnidade)
                        .foregroundStyle(Color.fit7.textSecondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var fonte: Font {
        switch tamanho {
        case .hero: .system(size: tamanhoHero, weight: .bold, design: .rounded)
        case .large: Font.fit7.kpiLarge
        case .medium: Font.fit7.kpiMedium
        case .small: Font.fit7.kpiSmall
        }
    }

    /// A unidade tem cerca de metade do tamanho do número.
    private var fonteDaUnidade: Font {
        switch tamanho {
        case .hero, .large: Font.fit7.subheadline.weight(.medium)
        case .medium: Font.fit7.footnote.weight(.medium)
        case .small: Font.fit7.caption
        }
    }
}

#if DEBUG
#Preview("KPIValue") {
    PreviewTemas {
        KPIValue("1.837", unidade: "kcal/dia", rotulo: "Média diária", tamanho: .hero)
        KPIValue("\u{2212}4.912", unidade: "kcal", rotulo: "Saldo", tamanho: .large, cor: Color.fit7.negative)
        KPIValue("1.623", unidade: "kcal", tamanho: .medium)
        KPIValue("142", unidade: "g", tamanho: .small)
    }
}
#endif
