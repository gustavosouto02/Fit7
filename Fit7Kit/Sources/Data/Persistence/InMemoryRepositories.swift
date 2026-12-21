import Domain
import Foundation

/// Dublê em memória para testes e previews do app.
public actor InMemoryRegistroRepository: RegistroRepository, MetasRepository {
    private var guardados: [ItemRegistrado.ID: ItemRegistrado] = [:]
    private var metasAtuais: Metas

    public init(itens: [ItemRegistrado] = [], metas: Metas = Metas(metaDiaria: 1850)) {
        guardados = Dictionary(uniqueKeysWithValues: itens.map { ($0.id, $0) })
        metasAtuais = metas
    }

    public func itens(de inicio: Date, ate fim: Date) async throws -> [ItemRegistrado] {
        guardados.values.filter { $0.data >= inicio && $0.data < fim }.sorted { $0.data < $1.data }
    }

    public func salvar(_ itens: [ItemRegistrado]) async throws {
        for item in itens { guardados[item.id] = item }
    }

    public func remover(id: ItemRegistrado.ID) async throws {
        guardados[id] = nil
    }

    public func metas() async throws -> Metas { metasAtuais }

    public func salvar(_ metas: Metas) async throws { metasAtuais = metas }
}

/// Presets em memória, para previews e testes.
public actor InMemoryPresetRepository: PresetRepository {
    private var guardados: [Preset]

    public init(_ presets: [Preset] = []) {
        guardados = presets
    }

    public func todos() async throws -> [Preset] { guardados }

    public func salvar(_ preset: Preset) async throws {
        if let indice = guardados.firstIndex(where: { $0.id == preset.id }) {
            guardados[indice] = preset
        } else {
            guardados.append(preset)
        }
    }

    public func remover(id: Preset.ID) async throws {
        guardados.removeAll { $0.id == id }
    }
}

/// Avaliações em memória, para previews e quando o SwiftData não abre.
public actor InMemoryAvaliacaoRepository: AvaliacaoRepository {
    private var guardadas: [Date: Avaliacao] = [:]

    public init(_ avaliacoes: [Avaliacao] = []) {
        guardadas = Dictionary(avaliacoes.map { ($0.data, $0) }, uniquingKeysWith: { _, nova in nova })
    }

    public func todas() async throws -> [Avaliacao] { guardadas.values.sorted { $0.data < $1.data } }

    public func salvar(_ avaliacoes: [Avaliacao]) async throws {
        for avaliacao in avaliacoes { guardadas[avaliacao.data] = avaliacao }
    }
}
