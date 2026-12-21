@testable import Data
import Domain
import Foundation
import Testing

/// Fixtures com o formato real do WebDiet (paciente.me), com nome e números trocados: o repositório é público.
@Suite("Leitor do WebDiet")
struct WebDietTests {
    func texto(_ nome: String) throws -> String {
        let url = try #require(Bundle.module.url(forResource: nome, withExtension: "txt", subdirectory: "Fixtures"))
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test func planoComRefeicoesItensTrocasETotais() throws {
        let plano = try #require(WebDietParser.plano(texto("webdiet-plano")))

        #expect(plano.refeicoes.map(\.nome) == ["Café da manhã", "Café da manhã (opção)", "Almoço", "Lanche/ceia", "Jantar"])
        #expect(plano.refeicoes.map(\.itens.count) == [4, 3, 4, 2, 2])
        #expect(plano.refeicoes[3].horario == "16:00")

        let cafe = plano.refeicoes[0].itens
        #expect(cafe[0] == .init(nome: "Café com leite", medida: "1 Xícara(s) chá", gramas: 180))
        #expect(cafe[1].trocas.map(\.nome) == [
            "Pão de forma tradicional - marca x",
            "Tapioca (Massa Pronta)",
            "Cuscuz de milho cozido com sal",
        ])
        #expect(cafe[1].trocas.map(\.gramas) == [50, 45, 110])
        #expect(plano.refeicoes[1].itens[1].nome == "Aveia em flocos finos") // ligaduras "ﬂ" e "ﬁ" desfeitas

        let arroz = plano.refeicoes[2].itens[0]
        #expect(arroz.trocas.map(\.gramas) == [110, 100, 160]) // trocas que quebram em várias linhas
        #expect(arroz.trocas[1].nome == "Mandioca (aipim, macaxeira, maniva) cozida")
        #expect(plano.refeicoes[4].itens[0] == .init(nome: "Carne moída refogada", medida: "130g", gramas: 130))

        #expect(plano.refeicoes.map(\.kcalDoRelatorio) == [402, 318, 512, 177, 311])
        #expect(plano.totais == .init(kcal: 1402, proteina: 143.5, carboidrato: 134.1, gordura: 34.8))
    }

    /// O PDFKit pode juntar nome e medida na mesma linha.
    @Test func nomeEMedidaNaMesmaLinha() throws {
        let texto = "Planejamento alimentar\nCafé da manhã\nCafé coado (suave)  1 Xícara(s) chá (200ml)\nPão francês 1 Unidade(s) (50g)\n"
        let plano = try #require(WebDietParser.plano(texto))

        #expect(plano.refeicoes.first?.itens.map(\.nome) == ["Café coado (suave)", "Pão francês"])
        #expect(plano.refeicoes.first?.itens.map(\.gramas) == [200, 50])
    }

    @Test func evolucaoComTresAvaliacoes() throws {
        let avaliacoes = try WebDietParser.avaliacoes(texto("webdiet-evolucao"))

        #expect(avaliacoes.count == 3)
        #expect(avaliacoes.map(\.pesoKg) == [78.4, 77.1, 75])
        #expect(avaliacoes.map(\.gorduraPercentual) == [24.5, 23, 21.2])
        #expect(avaliacoes.map(\.massaGordaKg) == [19.2, 17.7, 15.9])
        #expect(avaliacoes.map(\.massaMagraKg) == [59.2, 59.4, 59.1])
        #expect(avaliacoes.map(\.cinturaCm) == [88, 86.5, 84]) // depois da quebra de página
        let dia = try Calendar.current.dateComponents([.day, .month, .year], from: #require(avaliacoes.last).data)
        #expect((dia.day, dia.month, dia.year) == (15, 7, 2026))
    }

    /// Ponta a ponta sem PDF: texto → presets com kcal da TACO, nomes A/B e meta sugerida.
    @Test func planoViraPresetsComATaco() async throws {
        let importador = WebDietImportador(taco: TacoAlimentoRepository())
        guard case let .plano(plano, _) = try await importador.interpretar(texto("webdiet-plano"), paginas: 4) else {
            Issue.record("não reconheceu o plano")
            return
        }

        #expect(plano.presets.map(\.nome) == ["Café da manhã A", "Café da manhã B", "Almoço", "Lanche/ceia", "Jantar"])
        #expect(plano.presets.map(\.mostrarNoDiario) == [true, false, true, true, true])
        #expect(plano.presets.map(\.refeicaoPadrao) == [.cafeDaManha, .cafeDaManha, .almoco, .lanche, .jantar])
        #expect(plano.presets.allSatisfy { $0.origem == .planoNutri })
        #expect(plano.metaSugerida?.kcal == 1402)

        let almoco = plano.presets[2].itens
        #expect(almoco[0].alimentoID == "taco:3") // "Arroz branco cozido" = "Arroz, tipo 1, cozido"
        #expect(almoco[2].alimentoID == "taco:410")
        #expect(almoco[0].trocas.count == 3)

        // Regressão: o leite UHT não tem kcal na TACO e casava com "Leite, de vaca, desnatado, pó" (724 kcal em 200 ml).
        #expect(plano.presets[3].itens[0].alimentoID != "taco:456")

        // Whey não existe na TACO: fica estimado, com a kcal que sobra no total do lanche do PDF.
        let whey = try #require(plano.presets[3].itens.first { $0.nome.hasPrefix("Whey") })
        #expect(whey.estimado)
        #expect(whey.nutrientes.kcal > 0)
        #expect(plano.alimentosCasados < plano.totalDeAlimentos)
    }
}
