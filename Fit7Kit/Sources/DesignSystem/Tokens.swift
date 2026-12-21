import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Cores do Fit7 (dark-first). Fonte: tokens.json do design system.
public enum Fit7Cor {
    public static let fundo = Color(claro: 0xF2F2F7, escuro: 0x000000)
    public static let superficie = Color(claro: 0xFFFFFF, escuro: 0x161618)
    public static let elevado = Color(claro: 0xFFFFFF, escuro: 0x1C1C1E)
    public static let preenchimento = Color(claro: 0xE5E5EA, escuro: 0x2C2C2E)

    public static let textoPrimario = Color(claro: 0x000000, escuro: 0xFFFFFF)
    public static let textoSecundario = Color(claro: 0x6C6C70, escuro: 0x8E8E93)

    public static let positivo = Color(claro: 0x1F7A35, escuro: 0x30D158)
    public static let atencao = Color(claro: 0xA85400, escuro: 0xFF9F0A)
    public static let negativo = Color(claro: 0xB8001C, escuro: 0xFF453A)

    public static let proteina = Color(claro: 0x0A84C4, escuro: 0x64D2FF)
    public static let carboidrato = Color(claro: 0x9A7B00, escuro: 0xFFD426)
    public static let gordura = Color(claro: 0x8E44B5, escuro: 0xDA8FFF)
}

/// Grade de 8 pt.
public enum Fit7Espaco {
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 16
    public static let l: CGFloat = 24
    public static let xl: CGFloat = 32
}

public enum Fit7Raio {
    public static let controle: CGFloat = 16
    public static let card: CGFloat = 20
}

extension Color {
    init(claro: UInt32, escuro: UInt32) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: escuro) : UIColor(hex: claro)
        })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { aparencia in
            aparencia.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(hex: escuro) : NSColor(hex: claro)
        })
        #endif
    }
}

private func componentes(_ hex: UInt32) -> (CGFloat, CGFloat, CGFloat) {
    (CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255)
}

#if canImport(UIKit)
private extension UIColor {
    convenience init(hex: UInt32) {
        let (r, g, b) = componentes(hex)
        self.init(red: r, green: g, blue: b, alpha: 1)
    }
}
#elseif canImport(AppKit)
private extension NSColor {
    convenience init(hex: UInt32) {
        let (r, g, b) = componentes(hex)
        self.init(srgbRed: r, green: g, blue: b, alpha: 1)
    }
}
#endif
