import SwiftUI

/// Faixa com os 7 dias da semana no topo do Diário. A seleção é uma cápsula invertida que desliza
/// e acompanha o dedo quando o conteúdo do dia é arrastado para o lado (como no Calendário do iOS).
public struct DaySelector: View {
    public enum Status: Sendable {
        case dentro, atencao, acima, hoje, futuro, semRegistro

        var corDoPonto: Color? {
            switch self {
            case .dentro: Color.fit7.positive
            case .atencao: Color.fit7.warning
            case .acima: Color.fit7.negative
            case .hoje: Color.fit7.textPrimary
            case .futuro, .semRegistro: nil
            }
        }
    }

    public struct Dia: Sendable, Identifiable {
        public var id: Date { data }
        public let data: Date
        /// "SEG"
        public let abreviacao: String
        /// "18"
        public let numero: String
        public let status: Status
        /// Lido pelo VoiceOver: "Quinta, 18 de dezembro, 1.120 quilocalorias, hoje".
        public let descricao: String

        public init(data: Date, abreviacao: String, numero: String, status: Status, descricao: String) {
            self.data = data
            self.abreviacao = abreviacao
            self.numero = numero
            self.status = status
            self.descricao = descricao
        }
    }

    private let dias: [Dia]
    @Binding private var selecionado: Date
    private let posicao: CGFloat?

    /// - Parameters:
    ///   - selecionado: recebe o dia tocado.
    ///   - posicao: onde a cápsula está, em dias a partir do primeiro (2 = quarta; 2,4 = a caminho da quinta).
    ///     Quem tem um pager passa aqui a página mostrada mais o arrasto, calculados juntos: assim a cápsula
    ///     nunca vê um dia diferente da página. Sem ela, a cápsula fica no `selecionado` e desliza ao tocar.
    public init(_ dias: [Dia], selecionado: Binding<Date>, posicao: CGFloat? = nil) {
        self.dias = dias
        _selecionado = selecionado
        self.posicao = posicao
    }

    /// Índice de um dia na faixa (mesmo dia do calendário, qualquer hora).
    public static func indice(de dia: Date, em dias: [Dia]) -> Int? {
        dias.firstIndex { Calendar.current.isDate($0.data, inSameDayAs: dia) }
    }

    public var body: some View {
        let indiceSelecionado = Self.indice(de: selecionado, em: dias)
        let emDias = posicao ?? CGFloat(indiceSelecionado ?? 0)
        let visivel = posicao != nil || indiceSelecionado != nil
        GeometryReader { geometria in
            let largura = geometria.size.width / CGFloat(max(dias.count, 1))
            let deslocamento = emDias * largura
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.fit7.inverseBg)
                    .frame(width: largura)
                    .offset(x: deslocamento)
                    .opacity(visivel ? 1 : 0)
                linhaDeDias(invertida: false)
                // Mesma linha com as cores sobre a cápsula, recortada por ela: o texto troca de cor
                // exatamente onde a cápsula passa, em qualquer ponto do arrasto.
                linhaDeDias(invertida: true)
                    .mask(alignment: .leading) {
                        Capsule().frame(width: largura).offset(x: deslocamento)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        // Sem pager, o toque num dia desliza a cápsula. Com pager, quem anima é quem passa a posição.
        .animation(posicao == nil ? .snappy(duration: 0.3) : nil, value: indiceSelecionado)
        .frame(height: 60)
        .clipped()
        // Semana nova: a cápsula aparece direto no dia, sem atravessar a faixa.
        .id(dias.first?.data)
        .sensoryFeedback(.selection, trigger: selecionado)
    }

    private func linhaDeDias(invertida: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(dias) { dia in
                celula(dia, invertida: invertida)
            }
        }
    }

    private func celula(_ dia: Dia, invertida: Bool) -> some View {
        Button {
            selecionado = dia.data
        } label: {
            VStack(spacing: Spacing.s1) {
                Text(dia.abreviacao)
                    .font(Font.fit7.caption)
                    .foregroundStyle(invertida ? Color.fit7.textOnInverse : Color.fit7.textSecondary)
                Text(dia.numero)
                    .font(Font.fit7.headline)
                    .fontDesign(.rounded)
                    .monospacedDigit()
                    .foregroundStyle(corDoNumero(dia, invertida: invertida))
                Circle()
                    .fill(corDoPonto(dia, invertida: invertida))
                    .frame(width: 6, height: 6)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(minWidth: Metrics.touchMin)
        .accessibilityLabel(dia.descricao)
        .accessibilityAddTraits(dia.data == selecionado ? .isSelected : [])
    }

    private func corDoNumero(_ dia: Dia, invertida: Bool) -> Color {
        if invertida { return Color.fit7.textOnInverse }
        return dia.status == .futuro ? Color.fit7.textTertiary : Color.fit7.textPrimary
    }

    private func corDoPonto(_ dia: Dia, invertida: Bool) -> Color {
        guard let cor = dia.status.corDoPonto else { return .clear }
        // O ponto de "hoje" é branco; sobre a cápsula branca, fica escuro.
        return invertida && dia.status == .hoje ? Color.fit7.textOnInverse : cor
    }
}

#if DEBUG
private struct DaySelectorDemo: View {
    static let dias: [DaySelector.Dia] = {
        let segunda = Date(timeIntervalSince1970: 1_766_016_000)
        let rotulos = ["SEG", "TER", "QUA", "QUI", "SEX", "SÁB", "DOM"]
        let status: [DaySelector.Status] = [.dentro, .atencao, .semRegistro, .hoje, .futuro, .futuro, .futuro]
        return (0 ..< 7).map { indice in
            DaySelector.Dia(
                data: segunda.addingTimeInterval(Double(indice) * 86_400),
                abreviacao: rotulos[indice],
                numero: "\(15 + indice)",
                status: status[indice],
                descricao: rotulos[indice]
            )
        }
    }()

    @State private var dia = DaySelectorDemo.dias[3].data
    var body: some View { DaySelector(Self.dias, selecionado: $dia) }
}

#Preview("DaySelector") {
    PreviewTemas { DaySelectorDemo() }
}
#endif
