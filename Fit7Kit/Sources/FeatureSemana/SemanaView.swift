import Core
import DesignSystem
import Domain
import SwiftUI

public struct SemanaView: View {
    @State private var viewModel: SemanaViewModel

    public init(viewModel: SemanaViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                conteudo
                    .padding(Fit7Espaco.m)
            }
            .background(Fit7Cor.fundo)
            .navigationTitle("Semana")
        }
        .task { await viewModel.carregar() }
    }

    @ViewBuilder
    private var conteudo: some View {
        switch viewModel.estado {
        case .carregando:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 200)
        case .erro:
            ContentUnavailableView("Não deu para carregar a semana", systemImage: "exclamationmark.triangle")
        case let .pronto(resumo):
            VStack(spacing: Fit7Espaco.m) {
                SurfaceCard {
                    KPIValue("Média disponível hoje", valor: Formatadores.kcal(resumo.metaDeHoje), unidade: "kcal")
                }
                SurfaceCard {
                    KPIValue("Saldo da semana", valor: Formatadores.kcal(resumo.saldoRestante), unidade: "kcal", cor: cor(resumo.status))
                }
                SurfaceCard {
                    KPIValue("Gordura estimada", valor: Formatadores.kg(resumo.gorduraEstimadaKg), unidade: "kg", cor: Fit7Cor.positivo)
                }
            }
        }
    }

    private func cor(_ status: StatusSemana) -> Color {
        switch status {
        case .dentro: Fit7Cor.positivo
        case .atencao: Fit7Cor.atencao
        case .acima: Fit7Cor.negativo
        }
    }
}

#if DEBUG
/// Semana do exemplo canônico, só para previews.
struct RegistroDeExemplo: RegistroRepository {
    func metas() async throws -> Metas { Metas(metaDiaria: 1_850) }

    func dias(daSemanaQueContem data: Date, inicioSemana: Int) async throws -> [Dia] {
        let calendario = Calendar.current
        let consumos: [(Int, Double, Double)] = [(-3, 1_780, 780), (-2, 2_090, 640), (-1, 1_640, 910), (0, 1_120, 420)]
        return consumos.compactMap { deslocamento, consumo, ativo in
            calendario.date(byAdding: .day, value: deslocamento, to: data)
                .map { Dia(data: $0, consumo: consumo, basal: deslocamento == 0 ? 1_038 : 1_780, ativo: ativo) }
        }
    }
}

#Preview {
    SemanaView(viewModel: SemanaViewModel(obterResumo: ObterResumoSemana(repositorio: RegistroDeExemplo())))
        .preferredColorScheme(.dark)
}
#endif
