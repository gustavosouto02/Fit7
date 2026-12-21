// GERADO por scripts/gerar_tokens.py a partir de design/tokens.json. Não edite à mão.

import CoreGraphics
import SwiftUI

/// Cores do Fit7 (o app é sempre escuro). Acesse por `Color.fit7.<token>`.
public struct Fit7Cores: Sendable {
    public init() {}

    /// Fundo de toda tela.
    public let bgBase = Color(RGBA(0x000000))
    /// Cards da Home e do Diário (Hero semanal, Déficit, Macros, MealCard).
    public let bgSurface = Color(RGBA(0x161618))
    /// Bottom sheets (Registro rápido, Revisão IA), menus e o card ativo.
    public let bgElevated = Color(RGBA(0x1C1C1E))
    /// Controles e preenchimentos: trilho do segmented, chips de preset, campo de busca, trilho das MacroBars, stepper.
    public let bgFill = Color(RGBA(0x2C2C2E))
    /// Estado pressionado de chips, linhas e botões secundários; barras de dias futuros (sem consumo) no WeekChart.
    public let bgFillPressed = Color(RGBA(0x3A3A3C))
    /// Borda de 1px dos cards e separadores de lista.
    public let borderHairline = Color(RGBA(0xFFFFFF, alpha: 0.06))
    /// Borda de campos em foco leve, grabber do sheet, linha de meta do gráfico quando sobre bg-fill.
    public let borderStrong = Color(RGBA(0xFFFFFF, alpha: 0.14))
    /// Véu atrás de sheets no detent.
    public let scrim = Color(RGBA(0x000000, alpha: 0.55))
    /// Números-protagonistas, títulos, nomes de alimentos.
    public let textPrimary = Color(RGBA(0xFFFFFF))
    /// Rótulos, unidades (kcal, g), metadados, eixo do gráfico.
    public let textSecondary = Color(RGBA(0x8E8E93))
    /// SÓ para elementos não-textuais ou desabilitados: ícone inativo, dia futuro no DaySelector, placeholder de campo vazio.
    public let textTertiary = Color(RGBA(0x636366))
    /// Texto do PrimaryButton e de qualquer superfície inverse-bg.
    public let textOnInverse = Color(RGBA(0x000000))
    /// Fundo do PrimaryButton (CTA único por tela) e do segmento selecionado.
    public let inverseBg = Color(RGBA(0xFFFFFF))
    /// Dentro da meta, déficit positivo, sincronização ativa, toggle ligado.
    public let positive = Color(RGBA(0x30D158))
    /// Atenção: dia entre 100% e 115% da meta, média restante apertada (< 90% da meta diária), fallback de TMB ativo.
    public let warning = Color(RGBA(0xFF9F0A))
    /// Acima do orçamento semanal, superávit calórico, ação destrutiva (swipe-to-delete).
    public let negative = Color(RGBA(0xFF453A))
    /// Fundo do SyncBadge e do pill de projeção de gordura.
    public let positiveTint = Color(RGBA(0x30D158, alpha: 0.14))
    /// Fundo do badge de fallback (TMB) e de avisos inline.
    public let warningTint = Color(RGBA(0xFF9F0A, alpha: 0.14))
    /// Fundo de avisos de orçamento estourado e do botão remover item na Revisão IA.
    public let negativeTint = Color(RGBA(0xFF453A, alpha: 0.14))
    /// Proteína: barras, pontos e rótulo P.
    public let macroProtein = Color(RGBA(0x64D2FF))
    /// Carboidrato: barras, pontos e rótulo C.
    public let macroCarb = Color(RGBA(0xFFD426))
    /// Gordura: barras, pontos e rótulo G.
    public let macroFat = Color(RGBA(0xDA8FFF))
    /// Barra de dia passado dentro da meta no WeekChart (neutra: o número é que conta).
    public let chartBar = Color(RGBA(0x48484A))
    /// Barra do dia de hoje: a única barra em contraste máximo, para o olho achar 'agora' sem legenda.
    public let chartBarToday = Color(RGBA(0xFFFFFF))
    /// Linha tracejada da meta diária (dash 4/4, 1pt).
    public let chartGoal = Color(RGBA(0xEBEBF5, alpha: 0.45))
    /// Linha contínua da média atual da semana + etiqueta 'Média'.
    public let chartAverage = Color(RGBA(0x30D158))
}

/// Tipografia do Fit7. Acesse por `Font.fit7.<token>`; todas escalam com Dynamic Type,
/// exceto `kpiHero`, que o `KPIValue` escala com `@ScaledMetric`.
public struct Fit7Fontes: Sendable {
    public init() {}

    public let kpiHero: Font = .system(size: 56, weight: .bold, design: .rounded)
    public let kpiLarge: Font = .system(.largeTitle, design: .rounded, weight: .bold)
    public let kpiMedium: Font = .system(.title2, design: .rounded, weight: .semibold)
    public let kpiSmall: Font = .system(.subheadline, design: .rounded, weight: .semibold)
    public let largeTitle: Font = .system(.largeTitle, design: .default, weight: .bold)
    public let title2: Font = .system(.title2, design: .default, weight: .bold)
    public let title3: Font = .system(.title3, design: .default, weight: .semibold)
    public let headline: Font = .system(.headline, design: .default, weight: .semibold)
    public let body: Font = .system(.body, design: .default, weight: .regular)
    public let callout: Font = .system(.callout, design: .default, weight: .regular)
    public let subheadline: Font = .system(.subheadline, design: .default, weight: .regular)
    public let footnote: Font = .system(.footnote, design: .default, weight: .regular)
    public let caption: Font = .system(.caption, design: .default, weight: .medium)
    public let caption2: Font = .system(.caption2, design: .default, weight: .semibold)

    /// Tamanho base do `kpiHero`, para escalar com `@ScaledMetric`.
    public let kpiHeroTamanho: CGFloat = 56
}

/// Espaçamentos da grade de 4/8 pt.
public enum Spacing {
    public static let s1: CGFloat = 4
    public static let s2: CGFloat = 8
    public static let s3: CGFloat = 12
    public static let s4: CGFloat = 16
    public static let s5: CGFloat = 20
    public static let s6: CGFloat = 24
    public static let s8: CGFloat = 32
    public static let s12: CGFloat = 48
}

/// Raios de canto (use com `style: .continuous`).
public enum Radius {
    public static let sm: CGFloat = 8
    public static let md: CGFloat = 12
    public static let lg: CGFloat = 16
    public static let xl: CGFloat = 20
    public static let sheet: CGFloat = 28
    public static let pill: CGFloat = 999
}

/// Medidas fixas: alvos de toque, alturas de controles.
public enum Metrics {
    public static let touchMin: CGFloat = 44
    public static let buttonHeight: CGFloat = 52
    public static let chipHeight: CGFloat = 36
    public static let fabSize: CGFloat = 56
    public static let hairline: CGFloat = 1
}

public extension Color {
    static let fit7 = Fit7Cores()
}

public extension Font {
    static let fit7 = Fit7Fontes()
}
