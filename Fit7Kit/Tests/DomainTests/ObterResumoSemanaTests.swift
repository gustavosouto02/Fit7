@testable import Domain
import Foundation
import Testing

/// Repositório falso só para estes testes.
private actor Registros: RegistroRepository, MetasRepository {
    var guardados: [ItemRegistrado]
    init(_ itens: [ItemRegistrado]) { guardados = itens }

    func itens(de inicio: Date, ate fim: Date) async throws -> [ItemRegistrado] {
        guardados.filter { $0.data >= inicio && $0.data < fim }
    }

    func salvar(_ itens: [ItemRegistrado]) async throws { guardados += itens }
    func remover(id: ItemRegistrado.ID) async throws { guardados.removeAll { $0.id == id } }
    func metas() async throws -> Metas { Metas(metaDiaria: 1850, inicioSemana: 2) }
    func salvar(_: Metas) async throws {}
}

private struct GastoFixo: GastoEnergeticoProvider {
    let gastos: [GastoDiario]
    func gasto(de inicio: Date, ate fim: Date) async throws -> [GastoDiario] {
        gastos.filter { $0.data >= inicio && $0.data < fim }
    }
}

@Suite("Obter resumo da semana")
struct ObterResumoSemanaTests {
    /// Segunda 14/12/2026 ao meio-dia mais `dias`.
    func data(_ dias: Int, hora: Int = 12) -> Date {
        let calendario = Calendar.current
        let segunda = calendario.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: hora))!
        return calendario.date(byAdding: .day, value: dias, to: segunda)!
    }

    func item(_ dias: Int, kcal: Double) -> ItemRegistrado {
        ItemRegistrado(
            data: data(dias),
            refeicao: .almoco,
            nome: "Prato",
            alimentoID: nil,
            gramas: 100,
            nutrientes: Nutrientes(kcal: kcal, proteina: 0, carboidrato: 0, gordura: 0)
        )
    }

    @Test func exemploCanonicoAPartirDosItens() async throws {
        // Dois itens na terça somam 2.090.
        let registros = Registros([
            item(0, kcal: 1780), item(1, kcal: 1500), item(1, kcal: 590), item(2, kcal: 1640), item(3, kcal: 1120),
            item(-1, kcal: 9999), // domingo da semana anterior: fica de fora
        ])
        let gasto = GastoFixo(gastos: [
            GastoDiario(data: data(0), basal: 1780, ativo: 780),
            GastoDiario(data: data(1), basal: 1780, ativo: 640),
            GastoDiario(data: data(2), basal: 1780, ativo: 910),
            GastoDiario(data: data(3, hora: 8), basal: 1038, ativo: 420),
        ])
        let obter = ObterResumoSemana(registros: registros, metas: registros, gasto: gasto, relogio: RelogioFixo(data(3, hora: 18)))

        let resumo = try await obter()

        #expect(resumo.metaDeHoje == 1860)
        #expect(resumo.saldoRestante == 6320)
        #expect(resumo.restamHoje == 740)
        #expect(resumo.deficitReal == 2498)
    }

    @Test func diaSemRegistroENeutro() async throws {
        // Segunda esquecida (só o Watch registrou gasto), terça 1850; hoje = quarta.
        let registros = Registros([item(1, kcal: 1850)])
        let gasto = GastoFixo(gastos: [GastoDiario(data: data(0), basal: 1780, ativo: 500)])
        let obter = ObterResumoSemana(registros: registros, metas: registros, gasto: gasto, relogio: RelogioFixo(data(2)))

        let resumo = try await obter()

        #expect(resumo.diasSemRegistro == 1)
        #expect(resumo.mediaAtual == 1850)
        #expect(resumo.metaDeHoje == 1850)
        #expect(resumo.saldoRestante == 12_950 - 1850 - 1850)
        #expect(resumo.deficitReal == -1850) // o gasto da segunda não entra sem o consumo dela
    }
}
