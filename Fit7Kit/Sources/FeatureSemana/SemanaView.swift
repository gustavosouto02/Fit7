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
/// Semana do exemplo canônico (seg a qua fechados, hoje = quinta), só para previews.
private struct RegistroDeExemplo: RegistroRepository, MetasRepository {
    func metas() async throws -> Metas { Metas(metaDiaria: 1850) }
    func salvar(_: Metas) async throws {}
    func salvar(_: [ItemRegistrado]) async throws {}
    func remover(id _: ItemRegistrado.ID) async throws {}

    func itens(de inicio: Date, ate _: Date) async throws -> [ItemRegistrado] {
        let consumos: [Double] = [1780, 2090, 1640, 1120]
        return consumos.enumerated().compactMap { indice, kcal in
            Calendar.current.date(byAdding: .day, value: indice, to: inicio).map {
                ItemRegistrado(
                    data: $0,
                    refeicao: .almoco,
                    nome: "Dia \(indice + 1)",
                    alimentoID: nil,
                    gramas: 0,
                    nutrientes: Nutrientes(kcal: kcal, proteina: 0, carboidrato: 0, gordura: 0)
                )
            }
        }
    }
}

private struct QuintaFeira: Relogio {
    var agora: Date {
        let semana = Semana.intervalo(contendo: Date(), inicioSemana: 2)
        return Calendar.current.date(byAdding: .hour, value: 3 * 24 + 13, to: semana.start) ?? Date()
    }
}

#Preview {
    let exemplo = RegistroDeExemplo()
    SemanaView(viewModel: SemanaViewModel(obterResumo: ObterResumoSemana(
        registros: exemplo,
        metas: exemplo,
        relogio: QuintaFeira()
    )))
    .preferredColorScheme(.dark)
}
#endif
