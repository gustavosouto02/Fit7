import SwiftUI

/// Faixa com os 7 dias da semana no topo do Diário. A seleção é uma cápsula invertida que desliza.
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
    @Namespace private var selecao

    public init(_ dias: [Dia], selecionado: Binding<Date>) {
        self.dias = dias
        _selecionado = selecionado
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(dias) { dia in
                celula(dia)
            }
        }
        .sensoryFeedback(.selection, trigger: selecionado)
    }

    private func celula(_ dia: Dia) -> some View {
        let ativo = dia.data == selecionado
        return Button {
            withAnimation(.snappy(duration: 0.25)) { selecionado = dia.data }
        } label: {
            VStack(spacing: Spacing.s1) {
                Text(dia.abreviacao)
                    .font(Font.fit7.caption)
                    .foregroundStyle(ativo ? Color.fit7.textOnInverse : Color.fit7.textSecondary)
                Text(dia.numero)
                    .font(Font.fit7.headline)
                    .fontDesign(.rounded)
                    .monospacedDigit()
                    .foregroundStyle(corDoNumero(dia, ativo: ativo))
                Circle()
                    .fill(dia.status.corDoPonto ?? .clear)
                    .frame(width: 6, height: 6)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .background {
                if ativo {
                    Capsule()
                        .fill(Color.fit7.inverseBg)
                        .matchedGeometryEffect(id: "dia", in: selecao)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(minWidth: Metrics.touchMin)
        .accessibilityLabel(dia.descricao)
        .accessibilityAddTraits(ativo ? .isSelected : [])
    }

    private func corDoNumero(_ dia: Dia, ativo: Bool) -> Color {
        if ativo { return Color.fit7.textOnInverse }
        return dia.status == .futuro ? Color.fit7.textTertiary : Color.fit7.textPrimary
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
