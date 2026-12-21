@testable import Data
import Domain
import Foundation
import Infrastructure
import Testing

/// Respostas reais do Open Food Facts (capturadas em 21/12/2026), para pegar mudança de formato da API.
@Suite("Open Food Facts")
struct OpenFoodFactsMapperTests {
    func fixture(_ nome: String) throws -> Foundation.Data {
        let url = try #require(Bundle.module.url(forResource: nome, withExtension: "json", subdirectory: "Fixtures"))
        return try Foundation.Data(contentsOf: url)
    }

    @Test func produtoPorCodigoDeBarras() throws {
        let decodificado = try OpenFoodFactsClient.decodificarProduto(fixture("off-produto-leite-condensado"))
        let dto = try #require(decodificado)
        let alimento = try #require(OpenFoodFactsMapper.toDomain(dto))

        #expect(alimento.id == "off:7891000100103")
        #expect(alimento.fonte == .produto)
        #expect(alimento.nome == "Leite Condensado Integral moça lata")
        #expect(alimento.detalhe == "Nestlé, Moça")
        #expect(alimento.porCemGramas == Nutrientes(kcal: 325, proteina: 7, carboidrato: 55, gordura: 8))
    }

    @Test func buscaUsaONomeGeralQuandoNaoHaNomeEmPortugues() throws {
        let alimentos = try OpenFoodFactsClient.decodificarBusca(fixture("off-busca-granola")).compactMap(OpenFoodFactsMapper.toDomain)

        #expect(alimentos.count == 3)
        #expect(alimentos[2].nome == "Granola")
        #expect(alimentos[2].porCemGramas.gordura == 7.5)
    }

    @Test func codigoInexistenteNaoViraProduto() throws {
        let resposta = Foundation.Data(#"{"code":"0000000000000","status":0,"status_verbose":"product not found"}"#.utf8)
        #expect(try OpenFoodFactsClient.decodificarProduto(resposta) == nil)
    }

    @Test func nutrienteComoTextoESemKcal() throws {
        // O OFF às vezes manda números como texto; e produto sem kcal não pode entrar (kcal nunca é inventada).
        let comTexto = Foundation
            .Data(
                #"{"status":1,"product":{"code":"1","product_name":"Biscoito","nutriments":{"energy-kcal_100g":"480","fat_100g":"21,5"}}}"#
                    .utf8
            )
        let semKcal = Foundation.Data(#"{"status":1,"product":{"code":"2","product_name":"Água","nutriments":{}}}"#.utf8)

        let decodificado = try OpenFoodFactsClient.decodificarProduto(comTexto)
        let biscoito = try #require(decodificado.flatMap(OpenFoodFactsMapper.toDomain))
        #expect(biscoito.porCemGramas.kcal == 480)
        #expect(biscoito.porCemGramas.gordura == 21.5)
        #expect(try OpenFoodFactsClient.decodificarProduto(semKcal).flatMap(OpenFoodFactsMapper.toDomain) == nil)
    }
}
