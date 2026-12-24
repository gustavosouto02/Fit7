import SwiftUI

/// Curva das páginas do pager de dias.
extension DiarioView {
    /// Desacelera até parar, sem passar do ponto (pontos de controle com y ≤ 1).
    static func curvaDaPagina(duracao: Double) -> Animation {
        .timingCurve(0.2, 0.7, 0.3, 1, duration: duracao)
    }

    /// A curva começa 3,5× mais rápida que a média (0,7 ÷ 0,2): a duração faz esse começo bater com a
    /// velocidade do dedo. Deslize rápido termina rápido; soltar parado leva 0,35 s.
    static func duracao(restante: CGFloat, velocidade: CGFloat) -> Double {
        guard velocidade > 1 else { return 0.35 }
        return min(max(Double(3.5 * restante / velocidade), 0.18), 0.35)
    }
}
