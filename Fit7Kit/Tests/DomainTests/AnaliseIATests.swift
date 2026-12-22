@testable import Domain
import Foundation
import Testing

/// IA de mentira: devolve as sugestões fixas.
private struct AnalisadorFixo: AnalisadorDeRefeicao {
    let sugestoes: [ItemSugerido]
    func analisar(texto _: String) async throws -> [ItemSugerido] { sugestoes }
    func analisar(foto _: Data, contexto _: String?) async throws -> [ItemSugerido] { sugestoes }
}

/// TACO de mentira: casa pelo nome exato.
private struct CasadorFixo: CasadorDeAlimentos {
    let alimentos: [String: Alimento]
    func melhorCorrespondencia(_ nome: String) async throws -> Alimento? { alimentos[nome] }
}

private actor Registros: RegistroRepository {
    var guardados: [ItemRegistrado] = []
    func itens(de _: Date, ate _: Date) async throws -> [ItemRegistrado] { guardados }
    func salvar(_ itens: [ItemRegistrado]) async throws { guardados += itens }
    func remover(id _: ItemRegistrado.ID) async throws {}
}

private func alimento(_ id: String, _ nome: String, _ kcal: Double, p: Double = 0, c: Double = 0, g: Double = 0) -> Alimento {
    Alimento(id: id, fonte: .taco, nome: nome, detalhe: "", porCemGramas: Nutrientes(kcal: kcal, proteina: p, carboidrato: c, gordura: g))
}

@Suite("Análise por IA")
struct AnaliseIATests {
    /// Revisão do canvas: "95g arroz branco, 75g feijão preto, 170g frango à milanesa" → 122 + 58 + 408 = 588 kcal.
    /// Kcal vêm da TACO; confiança baixa vira estimado; sem correspondência não é gravado.
    @Test func revisaoUsaATacoEMarcaEstimados() async throws {
        let analisar = AnalisarRefeicao(
            analisador: AnalisadorFixo(sugestoes: [
                ItemSugerido(nome: "Arroz branco cozido", preparo: nil, gramas: 95, confianca: 0.92),
                ItemSugerido(nome: "Feijão preto cozido", preparo: nil, gramas: 75, confianca: 0.88),
                ItemSugerido(nome: "Frango à milanesa", preparo: "milanesa", gramas: 170, confianca: 0.41),
                ItemSugerido(nome: "Molho da casa", preparo: nil, gramas: 30, confianca: 0.7),
            ]),
            casador: CasadorFixo(alimentos: [
                "Arroz branco cozido": alimento("taco:3", "Arroz, tipo 1, cozido", 128),
                "Feijão preto cozido": alimento("taco:567", "Feijão, preto, cozido", 77),
                "Frango à milanesa": alimento("taco:999", "Frango, empanado", 240),
            ])
        )

        let itens = try await analisar(texto: "95g arroz branco, 75g feijão preto, 170g frango à milanesa")

        #expect(itens.map { Int($0.nutrientes.kcal.rounded()) } == [122, 58, 408, 0])
        #expect(itens.map(\.estimado) == [false, false, true, true])
        #expect(itens[3].alimento == nil)

        let registros = Registros()
        try await RegistrarRevisao(registros: registros)(itens, refeicao: .almoco, dia: Date())
        let gravados = await registros.guardados
        #expect(gravados.map(\.alimentoID) == ["taco:3", "taco:567", "taco:999"])
        #expect(gravados.map(\.estimado) == [false, false, true])
        #expect(gravados.map { Int($0.nutrientes.kcal.rounded()) } == [122, 58, 408])
    }

    /// Exemplo real da skill: almoço registrado ≈ 540 kcal · P 56 · C 35 · G 18 contra o plano de 541 · P 72 · C 51 · G 8.
    @Test func mesmasKcalDoPlanoComMenosProteina() {
        let registro = [
            ItemEmRevisao(
                nomeSugerido: "Frango grelhado",
                alimento: alimento("taco:410", "Frango grelhado", 300, p: 30, c: 20, g: 10),
                gramas: 100,
                estimado: false
            ),
            ItemEmRevisao(
                nomeSugerido: "Asa frita",
                alimento: alimento("taco:420", "Asa frita", 240, p: 26, c: 15, g: 8),
                gramas: 100,
                estimado: false
            ),
        ]
        let plano = Preset(nome: "Almoço", itens: [
            ItemDoPreset(
                nome: "Frango grelhado",
                alimentoID: "taco:410",
                gramas: 100,
                porCemGramas: Nutrientes(kcal: 541, proteina: 72, carboidrato: 51, gordura: 8)
            ),
            ItemDoPreset(nome: "Abobrinha", alimentoID: "taco:150", gramas: 0, porCemGramas: .zero),
        ], origem: .planoNutri)

        let comparacao = CompararComPlano()(registro, com: plano)

        #expect(comparacao.mensagem == "Mesmas kcal do plano · \u{2212}16 g de proteína")
        #expect(comparacao.extras == ["Asa frita"])
        #expect(comparacao.faltantes == ["Abobrinha"])
    }

    @Test func acimaDoPlanoSemMacroRelevante() {
        #expect(
            CompararComPlano.mensagem(Nutrientes(kcal: 128, proteina: 4, carboidrato: -6, gordura: 9), kcalDoPlano: 512)
                == "128 kcal acima do plano"
        )
    }
}
