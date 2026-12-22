import Foundation

/// Ações de edição do Diário. Cada uma devolve o que precisa para o "Desfazer".
public struct EditarDiario: Sendable {
    private let registros: any RegistroRepository
    private let relogio: any Relogio

    public init(registros: any RegistroRepository, relogio: any Relogio = RelogioDoSistema()) {
        self.registros = registros
        self.relogio = relogio
    }

    /// Apaga e devolve os itens apagados.
    @discardableResult
    public func apagar(_ itens: [ItemRegistrado]) async throws -> [ItemRegistrado] {
        for item in itens {
            try await registros.remover(id: item.id)
        }
        return itens
    }

    /// Grava de volta itens apagados (mesmo id) ou novos.
    public func restaurar(_ itens: [ItemRegistrado]) async throws {
        try await registros.salvar(itens)
    }

    /// Nova quantidade (gramas ou medida caseira) para um item já registrado, mantendo o id.
    @discardableResult
    public func alterarQuantidade(_ item: ItemRegistrado, para quantidade: Quantidade) async throws -> ItemRegistrado {
        let alterado = item.comQuantidade(quantidade)
        try await registros.salvar([alterado])
        return alterado
    }

    /// Cópia do item no mesmo dia e refeição, com id novo.
    @discardableResult
    public func duplicar(_ item: ItemRegistrado) async throws -> ItemRegistrado {
        let copia = ItemRegistrado(
            data: item.data,
            refeicao: item.refeicao,
            nome: item.nome,
            alimentoID: item.alimentoID,
            gramas: item.gramas,
            nutrientes: item.nutrientes,
            estimado: item.estimado
        )
        try await registros.salvar([copia])
        return copia
    }

    /// Copia a mesma refeição de `origem` para `destino`. Devolve os itens criados (vazio se a origem não tem nada).
    @discardableResult
    public func repetir(_ refeicao: Refeicao, de origem: Date, em destino: Date) async throws -> [ItemRegistrado] {
        let calendario = Calendar.current
        let inicio = calendario.startOfDay(for: origem)
        guard let fim = calendario.date(byAdding: .day, value: 1, to: inicio) else { return [] }
        let data = Horario.combinar(dia: destino, horaDe: relogio.agora)
        let copias = try await registros.itens(de: inicio, ate: fim)
            .filter { $0.refeicao == refeicao }
            .map { item in
                ItemRegistrado(
                    data: data,
                    refeicao: refeicao,
                    nome: item.nome,
                    alimentoID: item.alimentoID,
                    gramas: item.gramas,
                    nutrientes: item.nutrientes,
                    estimado: item.estimado
                )
            }
        if !copias.isEmpty {
            try await registros.salvar(copias)
        }
        return copias
    }
}
