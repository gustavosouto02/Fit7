import Foundation

/// Busca na TACO (sempre, offline) e em produtos (quando há rede).
public struct BuscarAlimentos: Sendable {
    private let base: any AlimentoRepository
    private let produtos: (any ProdutoRepository)?

    public init(base: any AlimentoRepository, produtos: (any ProdutoRepository)?) {
        self.base = base
        self.produtos = produtos
    }

    /// Resultados da TACO: instantâneos e sem rede.
    public func naBase(_ termo: String) async throws -> [Alimento] {
        try await base.buscar(termo, limite: 25)
    }

    /// Produtos industrializados. `nil` quando não deu para consultar (sem rede ou serviço fora).
    public func emProdutos(_ termo: String) async -> [Alimento]? {
        guard let produtos, termo.trimmingCharacters(in: .whitespaces).count >= 3 else { return [] }
        return try? await produtos.buscar(termo, limite: 15)
    }
}

/// Produto pelo código de barras lido na câmera.
public struct BuscarPorCodigoDeBarras: Sendable {
    public enum Resultado: Sendable, Equatable {
        case encontrado(Alimento)
        case naoEncontrado
        case semConexao
    }

    private let produtos: (any ProdutoRepository)?

    public init(produtos: (any ProdutoRepository)?) {
        self.produtos = produtos
    }

    public func callAsFunction(_ codigo: String) async -> Resultado {
        guard let produtos else { return .semConexao }
        do {
            return try await produtos.produto(codigoDeBarras: codigo).map(Resultado.encontrado) ?? .naoEncontrado
        } catch {
            return .semConexao
        }
    }
}

/// Grava itens no diário. Itens da IA só chegam aqui depois da revisão.
public struct RegistrarItens: Sendable {
    private let registros: any RegistroRepository
    private let relogio: any Relogio

    public init(registros: any RegistroRepository, relogio: any Relogio = RelogioDoSistema()) {
        self.registros = registros
        self.relogio = relogio
    }

    /// Registra um alimento da base no dia escolhido, no horário de agora.
    @discardableResult
    public func callAsFunction(_ alimento: Alimento, gramas: Double, refeicao: Refeicao, dia: Date) async throws -> ItemRegistrado {
        let item = ItemRegistrado(alimento: alimento, gramas: gramas, refeicao: refeicao, data: horario(em: dia))
        try await registros.salvar([item])
        return item
    }

    /// O dia escolhido com a hora de agora (registrar ontem à noite fica "ontem", não "hoje").
    private func horario(em dia: Date) -> Date {
        let calendario = Calendar.current
        let agora = relogio.agora
        let hora = calendario.dateComponents([.hour, .minute], from: agora)
        return calendario.date(
            bySettingHour: hora.hour ?? 12,
            minute: hora.minute ?? 0,
            second: 0,
            of: calendario.startOfDay(for: dia)
        ) ?? dia
    }
}
