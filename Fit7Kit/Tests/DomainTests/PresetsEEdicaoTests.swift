@testable import Domain
import Foundation
import Testing

private actor Registros: RegistroRepository {
    var guardados: [ItemRegistrado] = []

    func itens(de inicio: Date, ate fim: Date) async throws -> [ItemRegistrado] {
        guardados.filter { $0.data >= inicio && $0.data < fim }
    }

    func salvar(_ itens: [ItemRegistrado]) async throws { guardados += itens }
    func remover(id: ItemRegistrado.ID) async throws { guardados.removeAll { $0.id == id } }
}

@Suite("Presets e edição do diário")
struct PresetsEEdicaoTests {
    let calendario = Calendar.current

    func data(dia: Int, hora: Int) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: 12, day: dia, hour: hora))!
    }

    /// Almoço do plano da nutri (canvas): arroz 95 g, feijão 75 g, frango à milanesa 170 g.
    let almocoNutri = Preset(nome: "Almoço Nutri", refeicaoPadrao: .almoco, itens: [
        ItemDoPreset(
            nome: "Arroz branco cozido",
            alimentoID: "taco:3",
            gramas: 95,
            porCemGramas: .init(kcal: 128, proteina: 2.5, carboidrato: 28.1, gordura: 0.2)
        ),
        ItemDoPreset(
            nome: "Feijão preto cozido",
            alimentoID: "taco:567",
            gramas: 75,
            porCemGramas: .init(kcal: 77, proteina: 4.5, carboidrato: 14, gordura: 0.5)
        ),
        ItemDoPreset(
            nome: "Frango à milanesa",
            alimentoID: nil,
            gramas: 170,
            porCemGramas: .init(kcal: 240, proteina: 21, carboidrato: 9, gordura: 13)
        ),
    ])

    @Test func presetVaiParaASuaRefeicaoNoDiaEscolhidoMesmoRegistradoDepois() async throws {
        let registros = Registros()
        // Registrando o almoço de ontem às 21h de hoje.
        let registrar = RegistrarPreset(registros: registros, relogio: RelogioFixo(data(dia: 18, hora: 21)))

        let itens = try await registrar(almocoNutri, dia: data(dia: 17, hora: 0))

        #expect(itens.count == 3)
        #expect(itens.allSatisfy { $0.refeicao == .almoco && calendario.isDate($0.data, inSameDayAs: data(dia: 17, hora: 0)) })
        #expect(itens.reduce(0) { $0 + $1.nutrientes.kcal }.rounded() == 587) // 121,6 + 57,75 + 408
    }

    @Test func repetirCopiaSoAquelaRefeicaoComIdsNovos() async throws {
        let registros = Registros()
        let ontem = data(dia: 17, hora: 12)
        let almoco = ItemRegistrado(
            data: ontem,
            refeicao: .almoco,
            nome: "Arroz",
            alimentoID: "taco:3",
            gramas: 95,
            nutrientes: .init(kcal: 122, proteina: 2, carboidrato: 27, gordura: 0)
        )
        let jantar = ItemRegistrado(
            data: ontem,
            refeicao: .jantar,
            nome: "Sopa",
            alimentoID: nil,
            gramas: 300,
            nutrientes: .init(kcal: 210, proteina: 9, carboidrato: 30, gordura: 6)
        )
        try await registros.salvar([almoco, jantar])
        let editar = EditarDiario(registros: registros, relogio: RelogioFixo(data(dia: 18, hora: 12)))

        let copias = try await editar.repetir(.almoco, de: ontem, em: data(dia: 18, hora: 0))
        let desfeitos = try await editar.apagar(copias)

        #expect(copias.map(\.nome) == ["Arroz"])
        #expect(copias.first?.id != almoco.id)
        #expect(desfeitos == copias)
        #expect(await registros.guardados.count == 2) // desfazer volta ao estado anterior
    }
}
