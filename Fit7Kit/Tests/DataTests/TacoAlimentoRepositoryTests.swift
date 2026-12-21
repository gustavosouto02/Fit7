@testable import Data
import Domain
import Foundation
import Testing

@Suite("TACO")
struct TacoAlimentoRepositoryTests {
    let taco = TacoAlimentoRepository()

    @Test func buscaSemAcentoEMaiusculas() async throws {
        let resultado = try await taco.buscar("FEIJAO carioca cozido", limite: 5)
        #expect(resultado.first?.nome == "Feijão, carioca, cozido")
        #expect(resultado.first?.porCemGramas.kcal == 76)
    }

    @Test func buscaPorPartesDoNome() async throws {
        let resultado = try await taco.buscar("frango peito grel", limite: 5)
        #expect(resultado.map(\.id).contains("taco:410"))
    }

    @Test func frangoVemPrimeiroQuandoComecaPelaPalavra() async throws {
        let resultado = try await taco.buscar("frango", limite: 30)
        #expect(!resultado.isEmpty)
        #expect(resultado.first?.nome.hasPrefix("Frango") == true)
        #expect(resultado.allSatisfy { TextoDeBusca.normalizar($0.nome).contains("frango") })
    }

    /// Critério da Fase 1: buscar "frango" em menos de 50 ms (depois do primeiro carregamento).
    @Test func buscaFrangoEmMenosDe50ms() async throws {
        try await taco.preparar()
        let relogio = ContinuousClock()
        let tempo = try await relogio.measure {
            _ = try await taco.buscar("frango", limite: 30)
        }
        #expect(tempo < .milliseconds(50))
    }
}
