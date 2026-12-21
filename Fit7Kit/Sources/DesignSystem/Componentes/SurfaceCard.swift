import SwiftUI

/// Contêiner de todo bloco de informação. Sem sombra: separa pelo tom e pela borda fina.
public struct SurfaceCard<Acessorio: View, Conteudo: View>: View {
    public enum Variante: Sendable {
        /// Déficit, Macros, MealCard, grupos de Ajustes.
        case padrao
        /// Só o card Visão Semanal. Um por tela.
        case hero
        /// Conteúdo dentro de sheets.
        case elevado
    }

    private let titulo: String?
    private let variante: Variante
    private let acessorio: Acessorio
    private let conteudo: Conteudo

    public init(
        _ titulo: String? = nil,
        variante: Variante = .padrao,
        @ViewBuilder acessorio: () -> Acessorio,
        @ViewBuilder conteudo: () -> Conteudo
    ) {
        self.titulo = titulo
        self.variante = variante
        self.acessorio = acessorio()
        self.conteudo = conteudo()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s3) {
            if titulo != nil || Acessorio.self != EmptyView.self {
                HStack {
                    if let titulo {
                        Text(titulo)
                            .font(Font.fit7.subheadline.weight(.semibold))
                            .foregroundStyle(Color.fit7.textSecondary)
                    }
                    Spacer(minLength: Spacing.s2)
                    acessorio
                }
            }
            conteudo
        }
        .padding(variante == .hero ? Spacing.s5 : Spacing.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fundo, in: forma)
        .overlay(forma.strokeBorder(Color.fit7.borderHairline, lineWidth: Metrics.hairline))
    }

    private var forma: RoundedRectangle {
        RoundedRectangle(cornerRadius: variante == .hero ? Radius.xl : Radius.lg, style: .continuous)
    }

    private var fundo: Color {
        variante == .elevado ? Color.fit7.bgElevated : Color.fit7.bgSurface
    }
}

public extension SurfaceCard where Acessorio == EmptyView {
    init(_ titulo: String? = nil, variante: Variante = .padrao, @ViewBuilder conteudo: () -> Conteudo) {
        self.init(titulo, variante: variante, acessorio: { EmptyView() }, conteudo: conteudo)
    }
}

#if DEBUG
#Preview("SurfaceCard") {
    PreviewTemas {
        SurfaceCard("Visão semanal", variante: .hero) {
            StatusBadge("Dentro", tipo: .positivo)
        } conteudo: {
            KPIValue("1.837", unidade: "kcal/dia", rotulo: "Média diária", tamanho: .hero)
        }
        SurfaceCard("Déficit") {
            KPIValue("2.498", unidade: "kcal", tamanho: .large, cor: Color.fit7.positive)
        }
    }
}
#endif
