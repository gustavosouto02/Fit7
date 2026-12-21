import SwiftUI

/// Cápsula de 24 pt com símbolo e texto curto. Nunca sem texto; no máximo um por cabeçalho de card.
public struct StatusBadge: View {
    public enum Tipo: Sendable {
        case positivo, atencao, negativo, neutro

        var cor: Color {
            switch self {
            case .positivo: Color.fit7.positive
            case .atencao: Color.fit7.warning
            case .negativo: Color.fit7.negative
            case .neutro: Color.fit7.textSecondary
            }
        }

        var fundo: Color {
            switch self {
            case .positivo: Color.fit7.positiveTint
            case .atencao: Color.fit7.warningTint
            case .negativo: Color.fit7.negativeTint
            case .neutro: Color.fit7.bgFill
            }
        }
    }

    private let texto: String
    private let icone: String?
    private let tipo: Tipo

    public init(_ texto: String, icone: String? = nil, tipo: Tipo) {
        self.texto = texto
        self.icone = icone
        self.tipo = tipo
    }

    public var body: some View {
        HStack(spacing: Spacing.s1) {
            if let icone {
                Image(systemName: icone)
                    .imageScale(.small)
            }
            Text(texto)
                .lineLimit(1)
        }
        .font(Font.fit7.caption.weight(.semibold))
        .foregroundStyle(tipo.cor)
        .padding(.horizontal, 10)
        .frame(minHeight: 24)
        .background(tipo.fundo, in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("StatusBadge") {
    PreviewTemas {
        StatusBadge("Apple Watch · há 4 min", icone: "applewatch", tipo: .positivo)
        StatusBadge("Estimado pela TMB", icone: "function", tipo: .atencao)
        StatusBadge("Acima do orçamento", tipo: .negativo)
        StatusBadge("Estimado por IA", icone: "sparkles", tipo: .neutro)
    }
}
#endif
