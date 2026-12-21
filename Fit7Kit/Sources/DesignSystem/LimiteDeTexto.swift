import SwiftUI

public extension DynamicTypeSize {
    /// Maior tamanho de texto que o Fit7 aceita. Acima disso (tamanhos de acessibilidade)
    /// os KPIs e as linhas quebram; o app para de crescer aqui.
    static let fit7Maximo: DynamicTypeSize = .xxxLarge
}

public extension View {
    /// Limita o Dynamic Type ao máximo do Fit7. Aplicado uma vez, na raiz do app.
    func limiteDeTextoFit7() -> some View {
        dynamicTypeSize(...DynamicTypeSize.fit7Maximo)
    }
}
