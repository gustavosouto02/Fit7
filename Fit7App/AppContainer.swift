import Core
import Data
import Domain
import FeatureAjustes
import FeatureDiario
import FeatureImportacao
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
    private let presets: any PresetRepository
    private let avaliacoes: any AvaliacaoRepository
    private let alimentos: TacoAlimentoRepository
    private let produtos: OpenFoodFactsProdutoRepository
    /// Apple Saúde; `nil` onde o HealthKit não existe.
    private let saude: (any GastoEnergeticoProvider & PermissaoDeSaude & EscritaDeSaude)?
    /// IA pelo `fit7-proxy`; `nil` enquanto `FIT7_PROXY_URL` não estiver preenchido.
    private let analisador: (any AnalisadorDeRefeicao)?
    /// Medidas caseiras (IBGE, plano, rótulo) e a última usada por alimento.
    private let obterMedidas = ObterMedidas(base: MedidasIBGERepository(), preferencia: PreferenciaDeMedidaNoUserDefaults())

    init() {
        alimentos = TacoAlimentoRepository()
        analisador = ProxyAnalisadorDeRefeicao.doAparelho(
            endereco: Bundle.main.object(forInfoDictionaryKey: "Fit7ProxyURL") as? String
        )
        produtos = OpenFoodFactsProdutoRepository()
        #if canImport(HealthKit)
        saude = HealthKitGastoProvider()
        #else
        saude = nil
        #endif
        do {
            let container = try Fit7Persistencia.container()
            registros = SwiftDataRegistroRepository.criar(container: container)
            metas = SwiftDataMetasRepository.criar(container: container)
            presets = SwiftDataPresetRepository.criar(container: container)
            avaliacoes = SwiftDataAvaliacaoRepository.criar(container: container)
        } catch {
            // Sem banco não há o que salvar: segue em memória e registra o erro.
            Log.logger("persistencia").error("Falha ao abrir o SwiftData: \(error.localizedDescription, privacy: .public)")
            let emMemoria = InMemoryRegistroRepository()
            registros = emMemoria
            metas = emMemoria
            presets = InMemoryPresetRepository()
            avaliacoes = InMemoryAvaliacaoRepository()
        }
    }

    func diarioViewModel() -> DiarioViewModel {
        DiarioViewModel(
            obterDiario: ObterDiario(registros: registros, metas: metas),
            presets: GerenciarPresets(presets: presets),
            registrarPreset: RegistrarPreset(registros: registros),
            editar: EditarDiario(registros: registros),
            obterMedidas: obterMedidas
        )
    }

    /// - Parameter aoEscolher: com ele, o sheet só escolhe um alimento (editor de preset) e não grava no diário.
    func registroViewModel(
        dia: Date,
        refeicao: Refeicao,
        aoEscolher: (@MainActor (Alimento, Quantidade) -> Void)? = nil
    ) -> RegistroViewModel {
        RegistroViewModel(
            dia: dia,
            refeicao: refeicao,
            buscarAlimentos: BuscarAlimentos(base: alimentos, produtos: produtos),
            porCodigoDeBarras: BuscarPorCodigoDeBarras(produtos: produtos),
            registrarItens: RegistrarItens(registros: registros),
            gerenciarPresets: GerenciarPresets(presets: presets),
            registrarPreset: RegistrarPreset(registros: registros),
            analise: analisador.map { analisador in
                AnaliseViewModel(
                    analisar: AnalisarRefeicao(analisador: analisador, casador: alimentos),
                    registrar: RegistrarRevisao(registros: registros),
                    presets: GerenciarPresets(presets: presets),
                    obterMedidas: obterMedidas
                )
            },
            obterMedidas: obterMedidas,
            alimentosRecentes: AlimentosRecentes(registros: registros),
            aoEscolher: aoEscolher
        )
    }

    var conectarSaude: ConectarSaude {
        ConectarSaude(permissao: saude)
    }

    func presetsViewModel() -> PresetsViewModel {
        PresetsViewModel(gerenciar: GerenciarPresets(presets: presets), obterMedidas: obterMedidas)
    }

    /// Carrega a TACO em segundo plano para a primeira busca já ser instantânea.
    func prepararBase() async {
        try? await alimentos.preparar()
    }

    func semanaViewModel() -> SemanaViewModel {
        SemanaViewModel(
            obterResumo: ObterResumoSemana(registros: registros, metas: metas, gasto: saude),
            conectarSaude: conectarSaude,
            obterEvolucao: ObterEvolucao(avaliacoes: avaliacoes)
        )
    }

    /// PDF ou foto da nutri: lido no aparelho pelo leitor do WebDiet, casado com a TACO.
    func importacaoViewModel(arquivo: URL) -> ImportacaoViewModel {
        ImportacaoViewModel(
            arquivo: arquivo,
            importar: ImportarDocumento(importador: WebDietImportador(taco: alimentos)),
            confirmar: ConfirmarImportacao(presets: presets, metas: metas, avaliacoes: avaliacoes, saude: saude)
        )
    }
}
