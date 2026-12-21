import SwiftUI

/// Botão em cápsula de 52 pt. Primário: um por tela, ancorado no rodapé com `safeAreaInset(edge: .bottom)`.
public struct PrimaryButtonStyle: ButtonStyle {
    public enum Variante: Sendable {
        case primario, secundario
    }

    private let variante: Variante
    @Environment(\.isEnabled) private var habilitado

    public init(_ variante: Variante = .primario) {
        self.variante = variante
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Font.fit7.headline)
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(corDoTexto)
            .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight)
            .background(fundo(pressionado: configuration.isPressed), in: .capsule)
            .opacity(configuration.isPressed && variante == .primario ? 0.85 : 1)
            .contentShape(.capsule)
    }

    private var corDoTexto: Color {
        guard habilitado else { return Color.fit7.textTertiary }
        return variante == .primario ? Color.fit7.textOnInverse : Color.fit7.textPrimary
    }

    private func fundo(pressionado: Bool) -> Color {
        guard habilitado, variante == .primario else {
            return pressionado ? Color.fit7.bgFillPressed : Color.fit7.bgFill
        }
        return Color.fit7.inverseBg
    }
}

public extension ButtonStyle where Self == PrimaryButtonStyle {
    static var fit7Primario: PrimaryButtonStyle { PrimaryButtonStyle(.primario) }
    static var fit7Secundario: PrimaryButtonStyle { PrimaryButtonStyle(.secundario) }
}

#if DEBUG
#Preview("PrimaryButton") {
    PreviewTemas {
        Button("Adicionar ao Almoço · 588 kcal") {}
            .buttonStyle(.fit7Primario)
        Button("Buscar manualmente") {}
            .buttonStyle(.fit7Secundario)
        Button("Adicionar ao Almoço · 0 kcal") {}
            .buttonStyle(.fit7Primario)
            .disabled(true)
    }
}
#endif
