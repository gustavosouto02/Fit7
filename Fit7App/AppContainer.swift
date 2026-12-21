import Core
import Data
import Domain
import FeatureDiario
import FeatureSemana
import OSLog
import SwiftData

/// Raiz de composição: o único lugar que conhece Data e Infrastructure.
@MainActor
final class AppContainer {
    private let registros: any RegistroRepository
    private let metas: any MetasRepository
    let alimentos: TacoAlimentoRepository

    init() {
        alimentos = TacoAlimentoRepository()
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

    func semanaViewModel() -> SemanaViewModel {
        SemanaViewModel(obterResumo: ObterResumoSemana(registros: registros, metas: metas))
    }
}
