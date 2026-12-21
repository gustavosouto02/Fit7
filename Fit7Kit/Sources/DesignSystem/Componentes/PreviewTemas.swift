#if DEBUG
import SwiftUI

/// Mostra o conteúdo no tema escuro (o único do app), no tamanho normal e no maior que o app aceita.
/// Use em todo `#Preview` de componente e de tela.
public struct PreviewTemas<Conteudo: View>: View {
    private let conteudo: () -> Conteudo

    public init(@ViewBuilder conteudo: @escaping () -> Conteudo) {
        self.conteudo = conteudo
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                variante("Normal", tamanho: .large)
                variante("Texto no máximo do app (xxxLarge)", tamanho: .fit7Maximo)
            }
        }
        .background(Color.black)
    }

    private func variante(_ titulo: String, tamanho: DynamicTypeSize) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s3) {
            Text(titulo)
                .font(Font.fit7.caption2)
                .foregroundStyle(Color.fit7.textSecondary)
            conteudo()
        }
        .padding(Spacing.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.fit7.bgBase)
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, tamanho)
    }
}
#endif
