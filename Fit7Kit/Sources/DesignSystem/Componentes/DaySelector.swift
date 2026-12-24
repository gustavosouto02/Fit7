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
    private let deslocamento: CGFloat

    /// - Parameter deslocamento: quanto a cápsula sai do dia escolhido, em dias (−1…1), enquanto o conteúdo é arrastado.
    public init(_ dias: [Dia], selecionado: Binding<Date>, deslocamento: CGFloat = 0) {
        self.dias = dias
        _selecionado = selecionado
        self.deslocamento = deslocamento
    }

    private var indice: Int? { dias.firstIndex { $0.data == selecionado } }

    public var body: some View {
        // Lidos aqui, e não dentro do GeometryReader: o conteúdo dele é avaliado depois, no layout, e a
        // troca de dia chegava alguns quadros atrasada em relação ao deslocamento. No fim do deslize,
        // o deslocamento zerava antes do dia novo chegar e a cápsula voltava ao dia antigo por um instante.
        // Lidos juntos, dia escolhido + deslocamento valem o mesmo antes e depois da troca.
        let indiceAtual = indice
        let emDias = CGFloat(indiceAtual ?? 0) + deslocamento
        GeometryReader { geometria in
            let largura = geometria.size.width / CGFloat(max(dias.count, 1))
            let posicao = emDias * largura
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.fit7.inverseBg)
                    .frame(width: largura)
                    .offset(x: posicao)
                    .opacity(indiceAtual == nil ? 0 : 1)
                linhaDeDias(invertida: false)
                // Mesma linha com as cores sobre a cápsula, recortada por ela: o texto troca de cor
                // exatamente onde a cápsula passa, em qualquer ponto do arrasto.
                linhaDeDias(invertida: true)
                    .mask(alignment: .leading) {
                        Capsule().frame(width: largura).offset(x: posicao)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        // Toque num dia: desliza até ele. No fim do deslize o índice muda mas a posição não, então nada se move.
        .animation(.snappy(duration: 0.3), value: indiceAtual)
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
