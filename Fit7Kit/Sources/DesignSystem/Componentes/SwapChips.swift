import SwiftUI

/// Trocas que a nutricionista liberou para um item do plano. Até 3 chips e um "+N".
public struct SwapChips: View {
    public struct Troca: Hashable, Sendable {
        public let nome: String
        /// Gramas como a nutri escreveu ("240 g"). Nunca recalculadas.
        public let gramas: String

        public init(nome: String, gramas: String) {
            self.nome = nome
            self.gramas = gramas
        }
    }

    private let trocas: [Troca]
    private let aoTocar: (() -> Void)?

    public init(_ trocas: [Troca], aoTocar: (() -> Void)? = nil) {
        self.trocas = trocas
        self.aoTocar = aoTocar
    }

    public var body: some View {
        HStack(spacing: Spacing.s2) {
            Label("Trocas", systemImage: "arrow.left.arrow.right")
                .labelStyle(.iconOnly)
                .foregroundStyle(Color.fit7.textSecondary)
                .accessibilityLabel("Trocas")
            ForEach(trocas.prefix(3), id: \.self) { troca in
                chip("\(troca.nome) \(troca.gramas)")
            }
            if trocas.count > 3 {
                chip("+\(trocas.count - 3)")
            }
        }
        .font(Font.fit7.caption)
        .contentShape(.rect)
        .onTapGesture { aoTocar?() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(aoTocar == nil ? [] : .isButton)
    }

    private func chip(_ texto: String) -> some View {
        Text(texto)
            .lineLimit(1)
            .foregroundStyle(Color.fit7.textPrimary)
            .padding(.horizontal, Spacing.s2)
            .frame(height: 28)
            .background(Color.fit7.bgFill, in: .capsule)
            .frame(minHeight: Metrics.touchMin)
    }
}

#if DEBUG
#Preview("SwapChips") {
    PreviewTemas {
        SwapChips([
            .init(nome: "Purê de abóbora", gramas: "240 g"),
            .init(nome: "Mandioca", gramas: "100 g"),
            .init(nome: "Batata", gramas: "150 g"),
            .init(nome: "Inhame", gramas: "120 g"),
        ])
    }
}
#endif
