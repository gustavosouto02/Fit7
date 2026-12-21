@testable import Data
import Domain
import Foundation
import Testing

@Suite("SwiftData")
struct SwiftDataRepositoryTests {
    func item(_ nome: String, em data: Date, kcal: Double = 100) -> ItemRegistrado {
        ItemRegistrado(
            data: data,
            refeicao: .almoco,
            nome: nome,
            alimentoID: "taco:3",
            gramas: 80,
            nutrientes: Nutrientes(kcal: kcal, proteina: 2, carboidrato: 22.5, gordura: 0.2)
        )
    }

    @Test func salvaBuscaPorIntervaloERemove() async throws {
        let repositorio = try SwiftDataRegistroRepository.criar(container: Fit7Persistencia.container(emMemoria: true))
        let ontem = Date(timeIntervalSince1970: 1_766_000_000)
        let hoje = ontem.addingTimeInterval(86_400)
        let arroz = item("Arroz", em: hoje)

        try await repositorio.salvar([item("Feijão", em: ontem), arroz])

        let deHoje = try await repositorio.itens(de: hoje, ate: hoje.addingTimeInterval(86_400))
        #expect(deHoje == [arroz])

        try await repositorio.remover(id: arroz.id)
        #expect(try await repositorio.itens(de: hoje, ate: hoje.addingTimeInterval(86_400)).isEmpty)
    }

    @Test func salvarDeNovoAtualizaSemDuplicar() async throws {
        let repositorio = try SwiftDataRegistroRepository.criar(container: Fit7Persistencia.container(emMemoria: true))
        let data = Date(timeIntervalSince1970: 1_766_000_000)
        var arroz = item("Arroz", em: data)
        try await repositorio.salvar([arroz])

        arroz.gramas = 120
        try await repositorio.salvar([arroz])

        let itens = try await repositorio.itens(de: data, ate: data.addingTimeInterval(1))
        #expect(itens.count == 1)
        #expect(itens.first?.gramas == 120)
    }

    @Test func metasPadraoAteSalvar() async throws {
        let repositorio = try SwiftDataMetasRepository.criar(container: Fit7Persistencia.container(emMemoria: true))
        #expect(try await repositorio.metas() == Metas(metaDiaria: 1850, inicioSemana: 2))

        try await repositorio.salvar(Metas(metaDiaria: 1701, inicioSemana: 1))
        #expect(try await repositorio.metas() == Metas(metaDiaria: 1701, inicioSemana: 1))
    }

    @Test func mapeadorIdaEVolta() {
        let original = item("Frango", em: Date(timeIntervalSince1970: 1_766_000_000), kcal: 159)
        #expect(ItemRegistradoMapper.toDomain(ItemRegistradoMapper.toRecord(original)) == original)
    }
}
