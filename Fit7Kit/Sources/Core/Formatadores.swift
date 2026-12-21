import Foundation
import OSLog

/// Formatação de números no padrão pt-BR usada em todo o app.
public enum Formatadores {
    public static let locale = Locale(identifier: "pt_BR")

    /// `1837` → "1.837". Negativos usam o sinal de menos tipográfico (U+2212).
    public static func kcal(_ valor: Double) -> String {
        let arredondado = valor.rounded()
        let texto = abs(arredondado).formatted(.number.precision(.fractionLength(0)).locale(locale))
        return arredondado < 0 ? "\u{2212}\(texto)" : texto
    }

    /// `0.3244` → "0,32".
    public static func kg(_ valor: Double) -> String {
        let texto = abs(valor).formatted(.number.precision(.fractionLength(2)).locale(locale))
        return valor < 0 ? "\u{2212}\(texto)" : texto
    }

    /// `56.4` → "56".
    public static func gramas(_ valor: Double) -> String {
        valor.rounded().formatted(.number.precision(.fractionLength(0)).locale(locale))
    }
}

/// Logger único do app. Nada de `print`.
public enum Log {
    public static func logger(_ categoria: String) -> Logger {
        Logger(subsystem: "br.com.gustavosouto.Fit7", category: categoria)
    }
}
