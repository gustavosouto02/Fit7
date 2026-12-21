import Core
import Data
import Domain
import FeatureDiario
import FeatureRegistro
import FeatureSemana
import Foundation
import OSLog
import SwiftData

/// Raiz de composição: o único lugar que conhece Data e Infrastructure.
@MainActor
final class AppContainer {
    private let registros: any RegistroRepository
    private let metas: any MetasRepository
    private let alimentos: TacoAlimentoRepository
    private let produtos: OpenFoodFactsProdutoRepository

    init() {
        alimentos = TacoAlimentoRepository()
        produtos = OpenFoodFactsProdutoRepository()
        do {
            let container = try Fit7Persistencia.container()
            registros = SwiftDataRegistroRepository.criar(container: container)
            metas = SwiftDataMetasRepository.criar(container: container)
        } catch {
            // Sem banco não há o que salvar: segue em memória e registra o erro.
            Log.logger("persistencia").error("Falha ao abrir o SwiftData: \(error.localizedDescription, privacy: .public)")
            let emMemoria = InMemoryRegistroRepository()
            registros = emMemoria
            metas = emMemoria
        }
    }

    func diarioViewModel() -> DiarioViewModel {
        DiarioViewModel(obterDiario: ObterDiario(registros: registros, metas: metas))
    }

    func registroViewModel(dia: Date, refeicao: Refeicao) -> RegistroViewModel {
        RegistroViewModel(
            dia: dia,
            refeicao: refeicao,
            buscarAlimentos: BuscarAlimentos(base: alimentos, produtos: produtos),
            porCodigoDeBarras: BuscarPorCodigoDeBarras(produtos: produtos),
            registrarItens: RegistrarItens(registros: registros)
        )
    }

    /// Carrega a TACO em segundo plano para a primeira busca já ser instantânea.
    func prepararBase() async {
        try? await alimentos.preparar()
    }

    func semanaViewModel() -> SemanaViewModel {
        SemanaViewModel(obterResumo: ObterResumoSemana(registros: registros, metas: metas))
    }
}
