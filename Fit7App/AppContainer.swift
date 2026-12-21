import Data
import Domain
import FeatureSemana

/// Raiz de composição: o único lugar que conhece Data e Infrastructure.
@MainActor
final class AppContainer {
    private let registro: any RegistroRepository

    init() {
        registro = RegistroRepositoryEmMemoria()
    }

    func semanaViewModel() -> SemanaViewModel {
        SemanaViewModel(obterResumo: ObterResumoSemana(repositorio: registro))
    }
}
