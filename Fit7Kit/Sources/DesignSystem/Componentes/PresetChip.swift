import SwiftUI

/// Cápsula de 36 pt (toque de 44 pt) que registra uma refeição inteira com um toque.
/// Depois do toque, mostra um check por 1,2 s; o toast "Desfazer" é da tela.
public struct PresetChip: View {
    private let nome: String
    private let icone: String?
    private let aoTocar: () -> Void
    @State private var confirmado = false

    public init(_ nome: String, icone: String? = "bolt.fill", aoTocar: @escaping () -> Void) {
        self.nome = nome
        self.icone = icone
        self.aoTocar = aoTocar
    }

    public var body: some View {
        Button {
            aoTocar()
            confirmado = true
        } label: {
            HStack(spacing: Spacing.s1) {
                if confirmado {
                    Image(systemName: "checkmark")
                } else if let icone {
                    Image(systemName: icone)
                }
                Text(nome).lineLimit(1)
            }
            .font(Font.fit7.subheadline.weight(.semibold))
            .foregroundStyle(confirmado ? Color.fit7.positive : Color.fit7.textPrimary)
            .padding(.horizontal, Spacing.s3)
            .frame(height: Metrics.chipHeight)
            .background(confirmado ? Color.fit7.positiveTint : Color.fit7.bgFill, in: .capsule)
            .frame(minHeight: Metrics.touchMin)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: confirmado) { _, novo in novo }
        .task(id: confirmado) {
            guard confirmado else { return }
            try? await Task.sleep(for: .seconds(1.2))
            withAnimation { confirmado = false }
        }
    }
}

#if DEBUG
#Preview("PresetChip") {
    PreviewTemas {
        HStack {
            PresetChip("Café da semana") {}
            PresetChip("Almoço A") {}
            PresetChip("Todos", icone: nil) {}
        }
    }
}
#endif
