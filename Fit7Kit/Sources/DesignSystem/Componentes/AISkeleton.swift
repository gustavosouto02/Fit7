import SwiftUI

/// Carregamento depois de enviar texto ou foto para a IA: N linhas-esqueleto com brilho.
/// O badge muda com o tempo: "Analisando…" → "Quase lá…" (4 s). Sem botões aqui: tentar de novo e
/// buscar manualmente só aparecem quando a análise falha de fato (estado de erro da tela).
public struct AISkeleton: View {
    private let linhas: Int
    private let enviado: String?
    private let inicio: Date

    public init(linhas: Int, enviado: String? = nil, inicio: Date) {
        self.linhas = max(linhas, 1)
        self.enviado = enviado
        self.inicio = inicio
    }

    public var body: some View {
        TimelineView(.periodic(from: inicio, by: 1)) { contexto in
            let decorrido = contexto.date.timeIntervalSince(inicio)
            VStack(alignment: .leading, spacing: Spacing.s3) {
                StatusBadge(textoDoBadge(decorrido), icone: "sparkles", tipo: .neutro)
                if let enviado {
                    Text(enviado)
                        .font(Font.fit7.callout)
                        .foregroundStyle(Color.fit7.textSecondary)
                }
                ForEach(0 ..< linhas, id: \.self) { _ in
                    FoodRow("Alimento de exemplo", gramas: "100 g", kcal: "000")
                        .redacted(reason: .placeholder)
                        .modifier(Brilho())
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func textoDoBadge(_ decorrido: TimeInterval) -> String {
        if decorrido >= 4 { return "Quase lá…" }
        return linhas == 1 ? "Analisando 1 item…" : "Analisando \(linhas) itens…"
    }
}

/// Brilho que passa de `bgFill` a `bgFillPressed` em 1,4 s. Parado com Reduzir Movimento.
private struct Brilho: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var aceso = false

    func body(content: Content) -> some View {
        content
            .opacity(reduzirMovimento ? 1 : (aceso ? 0.55 : 1))
            .onAppear {
                guard !reduzirMovimento else { return }
                withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: true)) { aceso = true }
            }
    }
}

#if DEBUG
#Preview("AISkeleton") {
    PreviewTemas {
        AISkeleton(
            linhas: 3,
            enviado: "80g arroz, 70g feijão, 100g frango grelhado",
            inicio: Date()
        )
    }
}
#endif
