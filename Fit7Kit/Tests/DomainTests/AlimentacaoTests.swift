@testable import Domain
import Foundation
import Testing

@Suite("Alimentação")
struct AlimentacaoTests {
    let frangoGrelhado = Alimento(
        id: "taco:410",
        fonte: .taco,
        nome: "Frango, peito, sem pele, grelhado",
        detalhe: "Carnes e derivados",
        porCemGramas: Nutrientes(kcal: 159, proteina: 32, carboidrato: 0, gordura: 2.5)
    )

    @Test func nutrientesVemDaBaseEProporcionaisAsGramas() {
        let item = ItemRegistrado(alimento: frangoGrelhado, gramas: 150, refeicao: .almoco, data: Date())

        #expect(item.nutrientes.kcal == 238.5)
        #expect(item.nutrientes.proteina == 48)
        #expect(item.alimentoID == "taco:410")
        #expect(item.estimado == false)
    }
}
