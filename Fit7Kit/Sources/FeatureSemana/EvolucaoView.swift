import Core
import DesignSystem
import Domain
import SwiftUI

/// Avaliações da nutricionista prontas para o card da Semana e a tela Evolução.
public struct EvolucaoTela: Sendable {
    public enum Metrica: String, Sendable, CaseIterable, Hashable {
        case peso, gordura, cintura

        var titulo: String {
            switch self {
            case .peso: "Peso"
            case .gordura: "Gordura"
            case .cintura: "Cintura"
            }
        }
    }

    public struct Serie: Sendable {
        public let pontos: [EvolutionChart.Ponto]
        /// Da primeira à última avaliação ("−3,4 kg"); `nil` com uma avaliação só.
        public let delta: String?
        public let tendencia: EvolutionChart.Tendencia
    }

    public struct Medida: Sendable, Identifiable {
        public var id: String { nome }
        public let nome: String
        public let valor: String
    }

    /// Variação do peso para o card ("−3,4 kg"), ou o peso atual com uma avaliação só.
    public let resumo: String
    public let rotuloDoResumo: String
    public let ultimaAvaliacao: String
    public let series: [Metrica: Serie]
    public let medidas: [Medida]

    /// `nil` sem avaliações: o card some.
    static func montar(_ avaliacoes: [Avaliacao]) -> EvolucaoTela? {
        let ordenadas = avaliacoes.sorted { $0.data < $1.data }
        guard let ultima = ordenadas.last else { return nil }
        let peso = serie(ordenadas, \.pesoKg, unidade: " kg")
        let series: [Metrica: Serie?] = [
            .peso: peso,
            .gordura: serie(ordenadas, \.gorduraPercentual, unidade: "%"),
            .cintura: serie(ordenadas, \.cinturaCm, unidade: " cm"),
        ]
        let medidas: [(nome: String, valor: Double?, unidade: String)] = [
            ("Peso", ultima.pesoKg, " kg"),
            ("Gordura", ultima.gorduraPercentual, "%"),
            ("Massa de gordura", ultima.massaGordaKg, " kg"),
            ("Massa livre de gordura", ultima.massaMagraKg, " kg"),
            ("Cintura", ultima.cinturaCm, " cm"),
        ]
        let dataCurta = ultima.data.formatted(.dateTime.day().month(.twoDigits).locale(Formatadores.locale))
        return EvolucaoTela(
            resumo: peso?.delta ?? ultima.pesoKg.map { "\(decimal($0)) kg" } ?? "—",
            rotuloDoResumo: peso?.delta == nil ? "Peso" : "Peso desde a 1ª avaliação",
            ultimaAvaliacao: "Última avaliação \(dataCurta) · WebDiet",
            series: series.compactMapValues { $0 },
            medidas: medidas.compactMap { medida in
                medida.valor.map { Medida(nome: medida.nome, valor: "\(decimal($0))\(medida.unidade)") }
            }
        )
    }

    private static func serie(_ avaliacoes: [Avaliacao], _ campo: KeyPath<Avaliacao, Double?>, unidade: String) -> Serie? {
        let pontos = avaliacoes.compactMap { avaliacao in
            avaliacao[keyPath: campo].map { EvolutionChart.Ponto(data: avaliacao.data, valor: $0, rotulo: decimal($0)) }
        }
        guard let primeiro = pontos.first, let ultimo = pontos.last else { return nil }
        let variacao = ultimo.valor - primeiro.valor
        let delta = pontos.count > 1 ? "\(variacao < 0 ? "\u{2212}" : "+")\(decimal(abs(variacao)))\(unidade)" : nil
        // Peso, gordura e cintura caindo vão na direção do déficit; subir ou ficar igual é neutro, nunca vermelho.
        return Serie(pontos: pontos, delta: delta, tendencia: variacao < 0 ? .boa : .neutra)
    }

    /// `75` → "75,0".
    private static func decimal(_ valor: Double) -> String {
        valor.formatted(.number.precision(.fractionLength(1)).locale(Formatadores.locale))
    }
}

/// Um toque adiante do card Evolução: uma métrica por vez e as medidas da última avaliação.
struct EvolucaoView: View {
    let tela: EvolucaoTela
    @State private var metrica: EvolucaoTela.Metrica = .peso

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: Spacing.s4) {
                    SegmentedPills(metricas.map { (valor: $0, titulo: $0.titulo) }, selecao: $metrica)
                    if let serie = tela.series[metrica] {
                        EvolutionChart(serie.pontos, delta: serie.delta, tendencia: serie.tendencia)
                    }
                }
                .padding(.vertical, Spacing.s2)
            } footer: {
                Text(tela.ultimaAvaliacao)
            }
            .listRowBackground(Color.fit7.bgSurface)

            Section {
                ForEach(tela.medidas) { medida in
                    LabeledContent(medida.nome) {
                        Text(medida.valor).monospacedDigit()
                    }
                }
            }
            .listRowBackground(Color.fit7.bgSurface)
        }
        .scrollContentBackground(.hidden)
        .background(Color.fit7.bgBase)
        .navigationTitle("Evolução")
    }

    private var metricas: [EvolucaoTela.Metrica] {
        EvolucaoTela.Metrica.allCases.filter { tela.series[$0] != nil }
    }
}

#if DEBUG
#Preview("Evolução") {
    let dia: Double = 86_400
    let inicio = Date(timeIntervalSince1970: 1_773_100_000)
    let avaliacoes = [
        Avaliacao(data: inicio, pesoKg: 78.4, gorduraPercentual: 24.5, massaGordaKg: 19.2, massaMagraKg: 59.2, cinturaCm: 88),
        Avaliacao(
            data: inicio.addingTimeInterval(63 * dia),
            pesoKg: 77.1,
            gorduraPercentual: 23,
            massaGordaKg: 17.7,
            massaMagraKg: 59.4,
            cinturaCm: 86.5
        ),
        Avaliacao(
            data: inicio.addingTimeInterval(127 * dia),
            pesoKg: 75,
            gorduraPercentual: 21.2,
            massaGordaKg: 15.9,
            massaMagraKg: 59.1,
            cinturaCm: 84
        ),
    ]
    if let tela = EvolucaoTela.montar(avaliacoes) {
        PreviewTemas {
            NavigationStack { EvolucaoView(tela: tela) }
                .frame(height: 800)
        }
    }
}
#endif
