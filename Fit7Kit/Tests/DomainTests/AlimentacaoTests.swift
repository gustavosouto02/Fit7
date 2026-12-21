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
}
