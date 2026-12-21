import SwiftUI

/// Cor sRGB vinda do tokens.json.
public struct RGBA: Sendable, Equatable {
    let vermelho: Double
    let verde: Double
    let azul: Double
    let alpha: Double

    init(_ hex: UInt32, alpha: Double = 1) {
        vermelho = Double((hex >> 16) & 0xFF) / 255
        verde = Double((hex >> 8) & 0xFF) / 255
        azul = Double(hex & 0xFF) / 255
        self.alpha = alpha
    }
}

extension Color {
    init(_ cor: RGBA) {
        self.init(.sRGB, red: cor.vermelho, green: cor.verde, blue: cor.azul, opacity: cor.alpha)
    }
}
