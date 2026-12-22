import Foundation

/// Substituição que a nutricionista liberou para um item do plano ("Opções de substituição").
public struct Troca: Sendable, Equatable, Hashable {
    public let nome: String
    /// Medida caseira como a nutri escreveu ("2 Fatia(s)").
    public let medida: String
    /// Gramas da nutri; nunca recalculadas para bater kcal.
    public let gramas: Double?

    public init(nome: String, medida: String, gramas: Double?) {
        self.nome = nome
        self.medida = medida
        self.gramas = gramas
    }
}

/// Um item guardado num preset: nutrientes já calculados para as gramas, como no registro.
public struct ItemDoPreset: Sendable, Equatable, Identifiable {
    public let id: UUID
    public var nome: String
    public var alimentoID: String?
    public var gramas: Double
    /// Nutrientes por 100 g, para recalcular quando as gramas mudam.
    public var porCemGramas: Nutrientes
    /// Medida caseira do plano ("2 Colher(es) de arroz cheia(s)"); `nil` em preset manual.
    public var medida: String?
    public var trocas: [Troca]
    /// `true` quando o nome do plano não casou com nenhum alimento da TACO (kcal precisa de revisão).
    public var estimado: Bool
    /// Medida caseira escolhida no editor; `nil` = só gramas.
    public var quantidade: Quantidade?
    /// Gramas que a nutri escreveu junto da medida, para a medida do plano continuar certa
    /// depois que a pessoa troca o item para gramas.
    public var gramasDoPlano: Double?

    public init(
        id: UUID = UUID(),
        nome: String,
        alimentoID: String?,
        gramas: Double,
        porCemGramas: Nutrientes,
        medida: String? = nil,
        trocas: [Troca] = [],
        estimado: Bool = false,
        quantidade: Quantidade? = nil,
        gramasDoPlano: Double? = nil
    ) {
        self.id = id
        self.nome = nome
        self.alimentoID = alimentoID
        self.gramas = gramas
        self.porCemGramas = porCemGramas
        self.medida = medida
        self.trocas = trocas
        self.estimado = estimado
        self.quantidade = quantidade
        self.gramasDoPlano = gramasDoPlano
    }

    public init(alimento: Alimento, gramas: Double) {
        self.init(nome: alimento.nome, alimentoID: alimento.id, gramas: gramas, porCemGramas: alimento.porCemGramas)
    }

    public var nutrientes: Nutrientes { porCemGramas.paraGramas(gramas) }

    /// A medida que a nutri escreveu, como opção na tela de quantidade. Preset importado antes
    /// das medidas, sem `gramasDoPlano`, usa as gramas atuais.
    public var medidaDoPlano: Medida? {
        medida.map { Medida(nome: $0, gramas: gramasDoPlano ?? gramas, origem: .plano) }
    }
}

/// Refeição pronta que se registra com um toque.
public struct Preset: Sendable, Equatable, Identifiable {
    public enum Origem: String, Sendable {
        case manual, planoNutri
    }

    public let id: UUID
    public var nome: String
    /// `nil` = registra na refeição do horário.
    public var refeicaoPadrao: Refeicao?
    public var mostrarNoDiario: Bool
    public var itens: [ItemDoPreset]
    public var origem: Origem

    public init(
        id: UUID = UUID(),
        nome: String,
        refeicaoPadrao: Refeicao? = nil,
        mostrarNoDiario: Bool = true,
        itens: [ItemDoPreset] = [],
        origem: Origem = .manual
    ) {
        self.id = id
        self.nome = nome
        self.refeicaoPadrao = refeicaoPadrao
        self.mostrarNoDiario = mostrarNoDiario
        self.itens = itens
        self.origem = origem
    }

    public var total: Nutrientes { itens.reduce(.zero) { $0 + $1.nutrientes } }
}

public protocol PresetRepository: Sendable {
    func todos() async throws -> [Preset]
    func salvar(_ preset: Preset) async throws
    func remover(id: Preset.ID) async throws
}

/// Lista, salva e apaga presets (Ajustes › Presets e os chips do Diário).
public struct GerenciarPresets: Sendable {
    private let presets: any PresetRepository

    public init(presets: any PresetRepository) {
        self.presets = presets
    }

    public func todos() async throws -> [Preset] {
        try await presets.todos()
    }

    public func salvar(_ preset: Preset) async throws {
        try await presets.salvar(preset)
    }

    public func apagar(_ id: Preset.ID) async throws {
        try await presets.remover(id: id)
    }
}

/// Registra todos os itens de um preset de uma vez. Devolve os itens criados (para o "Desfazer").
public struct RegistrarPreset: Sendable {
    private let registros: any RegistroRepository
    private let relogio: any Relogio

    public init(registros: any RegistroRepository, relogio: any Relogio = RelogioDoSistema()) {
        self.registros = registros
        self.relogio = relogio
    }

    /// - Parameter refeicao: destino escolhido na tela; sem ele, a refeição do preset ou a do horário.
    @discardableResult
    public func callAsFunction(_ preset: Preset, dia: Date, refeicao: Refeicao? = nil) async throws -> [ItemRegistrado] {
        let destino = refeicao ?? preset.refeicaoPadrao ?? Refeicao.sugerida(para: relogio.agora)
        let data = Horario.combinar(dia: dia, horaDe: relogio.agora)
        let itens = preset.itens.map { item in
            ItemRegistrado(
                data: data,
                refeicao: destino,
                nome: item.nome,
                alimentoID: item.alimentoID,
                gramas: item.gramas,
                nutrientes: item.nutrientes,
                estimado: item.estimado,
                quantidade: item.quantidade
            )
        }
        try await registros.salvar(itens)
        return itens
    }
}

enum Horario {
    /// O dia escolhido com a hora de agora (registrar ontem à noite fica "ontem", não "hoje").
    static func combinar(dia: Date, horaDe agora: Date, calendario: Calendar = .current) -> Date {
        let hora = calendario.dateComponents([.hour, .minute], from: agora)
        return calendario.date(
            bySettingHour: hora.hour ?? 12,
            minute: hora.minute ?? 0,
            second: 0,
            of: calendario.startOfDay(for: dia)
        ) ?? dia
    }
}
