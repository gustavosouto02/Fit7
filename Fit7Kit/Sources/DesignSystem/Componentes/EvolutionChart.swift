import Charts
import SwiftUI

/// Linha das avaliações corporais, uma métrica por vez. Pontos só nas avaliações;
/// tracejado depois do último = projeção. Sem rótulos de classificação.
public struct EvolutionChart: View {
    public struct Ponto: Sendable, Identifiable {
        public var id: Date { data }
        public let data: Date
        public let valor: Double
        /// Valor já formatado ("85,0").
        public let rotulo: String

        public init(data: Date, valor: Double, rotulo: String) {
            self.data = data
            self.valor = valor
            self.rotulo = rotulo
        }
    }

    public enum Tendencia: Sendable {
        /// Indo na direção do objetivo.
        case boa
        /// Estável ou sem objetivo (ex.: massa livre de gordura). Nunca vermelho.
        case neutra
    }

    private let avaliacoes: [Ponto]
    private let projecao: Ponto?
    private let delta: String?
    private let tendencia: Tendencia

    public init(_ avaliacoes: [Ponto], projecao: Ponto? = nil, delta: String? = nil, tendencia: Tendencia = .neutra) {
        self.avaliacoes = avaliacoes.sorted { $0.data < $1.data }
        self.projecao = projecao
        self.delta = delta
        self.tendencia = tendencia
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s3) {
            if let delta {
                Text(delta)
                    .font(Font.fit7.kpiMedium)
                    .monospacedDigit()
                    .foregroundStyle(tendencia == .boa ? Color.fit7.positive : Color.fit7.textSecondary)
            }
            Chart {
                ForEach(avaliacoes) { ponto in
                    LineMark(x: .value("Data", ponto.data), y: .value("Valor", ponto.valor), series: .value("Série", "Avaliações"))
                        .foregroundStyle(Color.fit7.textPrimary)
                    PointMark(x: .value("Data", ponto.data), y: .value("Valor", ponto.valor))
                        .foregroundStyle(Color.fit7.textPrimary)
                        .annotation(position: .top) {
                            Text(ponto.rotulo)
                                .font(Font.fit7.caption2)
                                .monospacedDigit()
                                .foregroundStyle(Color.fit7.textSecondary)
                        }
                }
                if let ultimo = avaliacoes.last, let projecao {
                    ForEach([ultimo, projecao]) { ponto in
                        LineMark(x: .value("Data", ponto.data), y: .value("Valor", ponto.valor), series: .value("Série", "Projeção"))
                            .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 4]))
                            .foregroundStyle(Color.fit7.textTertiary)
                    }
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: avaliacoes.map(\.data)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                        .font(Font.fit7.caption)
                }
            }
            .frame(height: 180)
            .environment(\.locale, Locale(identifier: "pt_BR"))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Evolução")
            .accessibilityValue(avaliacoes.map(\.rotulo).joined(separator: ", "))
        }
    }
}

#if DEBUG
#Preview("EvolutionChart") {
    let dia: Double = 86_400
    let inicio = Date(timeIntervalSince1970: 1_760_000_000)
    PreviewTemas {
        EvolutionChart(
            [
                .init(data: inicio, valor: 89.2, rotulo: "89,2"),
                .init(data: inicio.addingTimeInterval(35 * dia), valor: 86.6, rotulo: "86,6"),
                .init(data: inicio.addingTimeInterval(70 * dia), valor: 85.0, rotulo: "85,0"),
            ],
            projecao: .init(data: inicio.addingTimeInterval(100 * dia), valor: 83.9, rotulo: "83,9"),
            delta: "\u{2212}4,2 kg",
            tendencia: .boa
        )
    }
}
#endif
