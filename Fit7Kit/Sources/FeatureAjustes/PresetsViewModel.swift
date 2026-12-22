import Core
import Domain
import Foundation
import Observation
import OSLog

@MainActor
@Observable
public final class PresetsViewModel {
    public private(set) var presets: [Preset] = []
    public private(set) var carregou = false

    private let gerenciar: GerenciarPresets
    private let obterMedidas: ObterMedidas?

    public init(gerenciar: GerenciarPresets, obterMedidas: ObterMedidas? = nil) {
        self.gerenciar = gerenciar
        self.obterMedidas = obterMedidas
    }

    /// Medidas de um item do preset: a do plano da nutri primeiro, depois as do IBGE.
    func opcoes(para item: ItemDoPreset) async -> OpcoesDeQuantidade {
        let atual = item.quantidade ?? .gramas(item.gramas)
        let extras = ([item.medidaDoPlano, item.quantidade?.medida] as [Medida?]).compactMap(\.self)
        return await obterMedidas?(alimentoID: item.alimentoID, extras: extras, atual: atual)
            ?? OpcoesDeQuantidade(medidas: extras, inicial: atual)
    }

    func lembrar(_ quantidade: Quantidade, de item: ItemDoPreset) async {
        await obterMedidas?.lembrar(quantidade, de: item.alimentoID)
    }

    public func aoAparecer() async {
        do {
            presets = try await gerenciar.todos()
        } catch {
            Log.logger("presets").error("Falha ao listar presets: \(error.localizedDescription, privacy: .public)")
        }
        carregou = true
    }

    public func salvou(_ preset: Preset) async {
        do {
            try await gerenciar.salvar(preset)
        } catch {
            Log.logger("presets").error("Falha ao salvar preset: \(error.localizedDescription, privacy: .public)")
        }
        await aoAparecer()
    }

    public func apagou(_ id: Preset.ID) async {
        do {
            try await gerenciar.apagar(id)
        } catch {
            Log.logger("presets").error("Falha ao apagar preset: \(error.localizedDescription, privacy: .public)")
        }
        await aoAparecer()
    }

    public static func kcal(_ preset: Preset) -> String {
        "\(Formatadores.kcal(preset.total.kcal)) kcal"
    }

    public static func macros(_ nutrientes: Nutrientes) -> String {
        [
            "P \(Formatadores.gramas(nutrientes.proteina)) g",
            "C \(Formatadores.gramas(nutrientes.carboidrato)) g",
            "G \(Formatadores.gramas(nutrientes.gordura)) g",
        ].joined(separator: " · ")
    }
}
