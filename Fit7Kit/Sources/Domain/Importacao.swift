import Foundation

/// Uma avaliação corporal da nutricionista (uma coluna da tabela de evolução).
public struct Avaliacao: Sendable, Equatable, Identifiable {
    public var id: Date { data }
    public let data: Date
    public let pesoKg: Double?
    /// Percentual de gordura (23,3 = 23,3%).
    public let gorduraPercentual: Double?
    public let massaGordaKg: Double?
    public let massaMagraKg: Double?
    public let cinturaCm: Double?

    public init(
        data: Date,
        pesoKg: Double?,
        gorduraPercentual: Double?,
        massaGordaKg: Double?,
        massaMagraKg: Double?,
        cinturaCm: Double?
    ) {
        self.data = data
        self.pesoKg = pesoKg
        self.gorduraPercentual = gorduraPercentual
        self.massaGordaKg = massaGordaKg
        self.massaMagraKg = massaMagraKg
        self.cinturaCm = cinturaCm
    }
}

/// Plano alimentar lido do PDF, ainda não salvo: a tela de revisão mostra antes de criar os presets.
public struct PlanoImportado: Sendable, Equatable {
    public let presets: [Preset]
    /// Totais do dia segundo o PDF (kcal e P/C/G), para sugerir como meta.
    public let metaSugerida: Nutrientes?
    public let totalDeAlimentos: Int
    /// Alimentos do plano que casaram com a TACO.
    public let alimentosCasados: Int
    /// Diferença entre o total calculado pela TACO e o total do PDF, em proporção (0,03 = 3%).
    public let diferencaDoTotal: Double?

    public init(
        presets: [Preset],
        metaSugerida: Nutrientes?,
        totalDeAlimentos: Int,
        alimentosCasados: Int,
        diferencaDoTotal: Double?
    ) {
        self.presets = presets
        self.metaSugerida = metaSugerida
        self.totalDeAlimentos = totalDeAlimentos
        self.alimentosCasados = alimentosCasados
        self.diferencaDoTotal = diferencaDoTotal
    }
}

/// O que um documento da nutri virou depois de lido.
public enum DocumentoImportado: Sendable, Equatable {
    case plano(PlanoImportado, paginas: Int)
    case avaliacoes([Avaliacao], paginas: Int)
    /// PDF ou imagem que não é do WebDiet (ou ilegível).
    case desconhecido(paginas: Int)
}

/// Lê um PDF ou imagem da nutricionista. Implementado no `Data` (PDFKit, Vision e o leitor do WebDiet).
public protocol ImportadorDeDocumento: Sendable {
    func ler(_ arquivo: URL) async throws -> DocumentoImportado
}

public protocol AvaliacaoRepository: Sendable {
    func todas() async throws -> [Avaliacao]
    /// Avaliação com a mesma data substitui a anterior.
    func salvar(_ avaliacoes: [Avaliacao]) async throws
}

/// Grava as medidas das avaliações no Apple Saúde. Implementado no `Data` sobre o HealthKit.
public protocol EscritaDeSaude: Sendable {
    func gravar(_ avaliacoes: [Avaliacao]) async throws
}

/// Abre um documento da nutri (Compartilhar › Fit7 ou Ajustes › Nutricionista).
public struct ImportarDocumento: Sendable {
    private let importador: any ImportadorDeDocumento

    public init(importador: any ImportadorDeDocumento) {
        self.importador = importador
    }

    public func callAsFunction(_ arquivo: URL) async throws -> DocumentoImportado {
        try await importador.ler(arquivo)
    }
}

/// Salva o que a pessoa confirmou na revisão.
public struct ConfirmarImportacao: Sendable {
    private let presets: any PresetRepository
    private let metas: any MetasRepository
    private let repositorioDeAvaliacoes: any AvaliacaoRepository
    private let saude: (any EscritaDeSaude)?

    public init(
        presets: any PresetRepository,
        metas: any MetasRepository,
        avaliacoes: any AvaliacaoRepository,
        saude: (any EscritaDeSaude)?
    ) {
        self.presets = presets
        self.metas = metas
        repositorioDeAvaliacoes = avaliacoes
        self.saude = saude
    }

    /// Troca os presets do plano anterior pelos novos; com `usarMeta`, a meta diária e os macros viram os do plano.
    public func plano(_ plano: PlanoImportado, usarMeta: Bool) async throws {
        for antigo in try await presets.todos() where antigo.origem == .planoNutri {
            try await presets.remover(id: antigo.id)
        }
        for preset in plano.presets {
            try await presets.salvar(preset)
        }
        if usarMeta, let meta = plano.metaSugerida {
            var atuais = try await metas.metas()
            atuais.metaDiaria = meta.kcal.rounded()
            atuais.macros = Nutrientes(kcal: 0, proteina: meta.proteina, carboidrato: meta.carboidrato, gordura: meta.gordura)
            try await metas.salvar(atuais)
        }
    }

    /// Guarda as avaliações e, se der, grava no Apple Saúde (falha lá não desfaz o que foi salvo no app).
    @discardableResult
    public func avaliacoes(_ lista: [Avaliacao]) async throws -> Bool {
        try await repositorioDeAvaliacoes.salvar(lista)
        guard let saude else { return false }
        do {
            try await saude.gravar(lista)
            return true
        } catch {
            return false
        }
    }
}

/// As avaliações em ordem de data, para a tela Evolução e o card da Semana.
public struct ObterEvolucao: Sendable {
    private let avaliacoes: any AvaliacaoRepository

    public init(avaliacoes: any AvaliacaoRepository) {
        self.avaliacoes = avaliacoes
    }

    public func callAsFunction() async throws -> [Avaliacao] {
        try await avaliacoes.todas().sorted { $0.data < $1.data }
    }
}
