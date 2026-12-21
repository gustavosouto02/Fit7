import Foundation

/// Itens do diário. Implementado no `Data` (SwiftData).
public protocol RegistroRepository: Sendable {
    /// Itens com `inicio <= data < fim`.
    func itens(de inicio: Date, ate fim: Date) async throws -> [ItemRegistrado]
    func salvar(_ itens: [ItemRegistrado]) async throws
    func remover(id: ItemRegistrado.ID) async throws
}

/// Metas do usuário. Sem metas salvas, devolve o padrão.
public protocol MetasRepository: Sendable {
    func metas() async throws -> Metas
    func salvar(_ metas: Metas) async throws
}

/// Base de alimentos (TACO). Implementado no `Data`.
public protocol AlimentoRepository: Sendable {
    /// Busca sem diferenciar acentos nem maiúsculas.
    func buscar(_ termo: String, limite: Int) async throws -> [Alimento]
    func alimento(id: Alimento.ID) async throws -> Alimento?
}

/// Produtos industrializados (Open Food Facts). Precisa de rede; sem conexão, lança erro.
public protocol ProdutoRepository: Sendable {
    func buscar(_ termo: String, limite: Int) async throws -> [Alimento]
    /// `nil` quando o código não existe na base.
    func produto(codigoDeBarras: String) async throws -> Alimento?
}

/// Gasto calórico do aparelho. Implementado no `Data` sobre o HealthKit da `Infrastructure`.
public protocol GastoEnergeticoProvider: Sendable {
    /// Basal e ativo de cada dia no intervalo, em kcal.
    func gasto(de inicio: Date, ate fim: Date) async throws -> [GastoDiario]
}

public struct GastoDiario: Sendable, Equatable {
    public let data: Date
    public let basal: Double
    public let ativo: Double

    public init(data: Date, basal: Double, ativo: Double) {
        self.data = data
        self.basal = basal
        self.ativo = ativo
    }
}

/// "Agora" injetável, para testes. Casos de uso nunca chamam `Date()`.
public protocol Relogio: Sendable {
    var agora: Date { get }
}

public struct RelogioDoSistema: Relogio {
    public init() {}
    public var agora: Date { Date() }
}

public struct RelogioFixo: Relogio {
    public let agora: Date
    public init(_ agora: Date) { self.agora = agora }
}
