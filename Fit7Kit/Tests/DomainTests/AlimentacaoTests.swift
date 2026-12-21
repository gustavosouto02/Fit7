@testable import Domain
import Foundation
import Testing

@Suite("Alimentação")
struct AlimentacaoTests {
    let frangoGrelhado = Alimento(
        id: 410,
        nome: "Frango, peito, sem pele, grelhado",
        categoria: "Carnes e derivados",
        porCemGramas: Nutrientes(kcal: 159, proteina: 32, carboidrato: 0, gordura: 2.5)
    )

    @Test func nutrientesVemDaBaseEProporcionaisAsGramas() {
        let item = ItemRegistrado(alimento: frangoGrelhado, gramas: 150, refeicao: .almoco, data: Date())

        #expect(item.nutrientes.kcal == 238.5)
        #expect(item.nutrientes.proteina == 48)
        #expect(item.alimentoID == 410)
        #expect(item.estimado == false)
    }

    @Test func somaDeNutrientes() {
        let soma = Nutrientes(kcal: 100, proteina: 1, carboidrato: 2, gordura: 3) + .zero
        #expect(soma == Nutrientes(kcal: 100, proteina: 1, carboidrato: 2, gordura: 3))
    }

    @Test(arguments: [
        (7, Refeicao.cafeDaManha),
        (12, Refeicao.almoco),
        (16, Refeicao.lanche),
        (20, Refeicao.jantar),
        (2, Refeicao.jantar),
    ])
    func refeicaoSugeridaPeloHorario(hora: Int, esperada: Refeicao) throws {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "America/Sao_Paulo") ?? .current
        let data = try #require(calendario.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: hora)))
        #expect(Refeicao.sugerida(para: data, calendario: calendario) == esperada)
    }
}
