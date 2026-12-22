import Domain
import Foundation
import Infrastructure

enum OpenFoodFactsMapper {
    /// Sem nome ou sem kcal por 100 g, o produto não entra: kcal nunca é inventada.
    static func toDomain(_ dto: OpenFoodFactsProdutoDTO) -> Alimento? {
        let nome = [dto.productNamePt, dto.productName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        guard let nome, let kcal = dto.nutriments?.energyKcal100g else { return nil }
        return Alimento(
            id: "off:\(dto.code)",
            fonte: .produto,
            nome: nome,
            detalhe: dto.brands?.trimmingCharacters(in: .whitespaces) ?? "Produto",
            porCemGramas: Nutrientes(
                kcal: kcal,
                proteina: dto.nutriments?.proteins100g ?? 0,
                carboidrato: dto.nutriments?.carbohydrates100g ?? 0,
                gordura: dto.nutriments?.fat100g ?? 0
            ),
            porcao: dto.servingQuantity.flatMap { $0 > 0 ? Medida(nome: "Porção do rótulo", gramas: $0, origem: .rotulo) : nil }
        )
    }
}

/// Produtos industrializados via Open Food Facts.
public struct OpenFoodFactsProdutoRepository: ProdutoRepository {
    private let cliente: OpenFoodFactsClient

    public init(cliente: OpenFoodFactsClient = OpenFoodFactsClient()) {
        self.cliente = cliente
    }

    public func buscar(_ termo: String, limite: Int) async throws -> [Alimento] {
        try await cliente.buscar(termo, limite: limite).compactMap(OpenFoodFactsMapper.toDomain)
    }

    public func produto(codigoDeBarras: String) async throws -> Alimento? {
        try await cliente.produto(codigo: codigoDeBarras).flatMap(OpenFoodFactsMapper.toDomain)
    }
}
