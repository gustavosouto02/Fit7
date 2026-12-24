import SwiftUI

/// Retângulos (coordenadas globais) onde um arrasto lateral é de outra coisa: swipe da linha ou rolagem dos chips.
@MainActor final class ZonasSemTrocaDeDia {
    private var retangulos: [String: CGRect] = [:]

    func guardar(_ retangulo: CGRect?, chave: String) {
        retangulos[chave] = retangulo
    }

    /// A linha ocupa a largura toda da célula, além do conteúdo: folga de 24 pt de cada lado.
    func contem(_ ponto: CGPoint) -> Bool {
        retangulos.values.contains { $0.insetBy(dx: -24, dy: 0).contains(ponto) }
    }
}

extension View {
    /// Arrastar começando nesta view não troca de dia.
    func zonaSemTrocaDeDia(_ chave: String, em zonas: ZonasSemTrocaDeDia) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { zonas.guardar($0, chave: chave) }
            .onDisappear { zonas.guardar(nil, chave: chave) }
    }
}
