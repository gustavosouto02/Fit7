import SwiftUI

/// Três barras de 6 pt (P, C, G) com a média diária e um marcador na meta.
/// O trilho vale 135% da meta, para que passar dela apareça sem estourar a barra.
public struct MacroBar: View {
    public enum Macro: Sendable {
        case proteina, carboidrato, gordura

        var letra: String {
            switch self {
            case .proteina: "P"
            case .carboidrato: "C"
            case .gordura: "G"
            }
        }

        var nome: String {
            switch self {
            case .proteina: "Proteína"
            case .carboidrato: "Carboidrato"
            case .gordura: "Gordura"
            }
        }

        var cor: Color {
            switch self {
            case .proteina: Color.fit7.macroProtein
            case .carboidrato: Color.fit7.macroCarb
            case .gordura: Color.fit7.macroFat
            }
        }
    }

    public struct Item: Sendable, Identifiable {
        public var id: Macro { macro }
        public let macro: Macro
        public let gramas: Double
        public let meta: Double

        public init(_ macro: Macro, gramas: Double, meta: Double) {
            self.macro = macro
            self.gramas = gramas
            self.meta = meta
        }

        /// Proteína abaixo de 85% ou carboidrato/gordura acima de 115% da meta.
        var foraDaFaixa: Bool {
            guard meta > 0 else { return false }
            let proporcao = gramas / meta
            return macro == .proteina ? proporcao < 0.85 : proporcao > 1.15
        }
    }

    private static let escalaDoTrilho = 1.35
    private let itens: [Item]

    public init(_ itens: [Item]) {
        self.itens = itens
    }

    public var body: some View {
        VStack(spacing: Spacing.s3) {
            ForEach(itens) { item in
                linha(item)
            }
        }
    }

    private func linha(_ item: Item) -> some View {
        HStack(spacing: Spacing.s2) {
            Text(item.macro.letra)
                .font(Font.fit7.caption.weight(.bold))
                .foregroundStyle(item.macro.cor)
                .fixedSize()

            GeometryReader { geo in
                let largura = geo.size.width
                let total = max(item.meta * Self.escalaDoTrilho, 1)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.fit7.bgFill)
                    Capsule().fill(item.macro.cor)
                        .frame(width: largura * min(item.gramas / total, 1))
                    Rectangle().fill(Color.fit7.textPrimary)
                        .frame(width: 2, height: 12)
                        .offset(x: largura * (item.meta / total) - 1)
                }
                .frame(height: 6)
                .frame(maxHeight: .infinity)
            }
            .frame(height: 12)

            HStack(spacing: 2) {
                Text(gramas(item.gramas))
                    .foregroundStyle(Color.fit7.textPrimary)
                Text("/ \(gramas(item.meta))")
                    .foregroundStyle(Color.fit7.textSecondary)
                if item.foraDaFaixa {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(Color.fit7.warning)
                }
            }
            .font(Font.fit7.kpiSmall)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.macro.nome)
        .accessibilityValue("\(gramas(item.gramas)) de \(gramas(item.meta))")
    }

    private func gramas(_ valor: Double) -> String {
        "\(Int(valor.rounded())) g"
    }
}

#if DEBUG
#Preview("MacroBar") {
    PreviewTemas {
        MacroBar([
            .init(.proteina, gramas: 138, meta: 190),
            .init(.carboidrato, gramas: 160, meta: 177),
            .init(.gordura, gramas: 41, meta: 30),
        ])
    }
}
#endif
