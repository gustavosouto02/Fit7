import Foundation
import Testing
@testable import Domain

/// Exemplo canônico da skill `fit7-domain-rules`:
/// meta 1.850, semana de seg 15 a dom 21, hoje = quinta 18.
@Suite("Resumo da semana")
struct CalcularResumoSemanaTests {
    let metas = Metas(metaDiaria: 1_850)
    let calcular = CalcularResumoSemana()

    func dia(_ diaDoMes: Int, consumo: Double, basal: Double, ativo: Double) -> Dia {
        let data = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 12, day: diaDoMes).date!
        return Dia(data: data, consumo: consumo, basal: basal, ativo: ativo)
    }

    var fechados: [Dia] {
        [
            dia(15, consumo: 1_780, basal: 1_780, ativo: 780),
            dia(16, consumo: 2_090, basal: 1_780, ativo: 640),
            dia(17, consumo: 1_640, basal: 1_780, ativo: 910),
        ]
    }

    var hoje: Dia { dia(18, consumo: 1_120, basal: 1_038, ativo: 420) }

    @Test func exemploCanonico() throws {
        let resumo = calcular(metas: metas, diasFechados: fechados, hoje: hoje)
        let mediaAtual = try #require(resumo.mediaAtual)
        let projecao = try #require(resumo.projecaoSemanaKg)

        #expect(resumo.orcamento == 12_950)
        #expect(mediaAtual.rounded() == 1_837)
        #expect(resumo.saldoRestante == 6_320)
        #expect(resumo.metaDeHoje == 1_860)
        #expect(resumo.restamHoje == 740)
        #expect(resumo.gastoTotal == 9_128)
        #expect(resumo.deficitReal == 2_498)
        #expect((resumo.gorduraEstimadaKg * 100).rounded() / 100 == 0.32)
        #expect((projecao * 100).rounded() / 100 == 0.64)
        #expect(resumo.status == .dentro)
    }

    @Test func primeiroDiaSemDiasFechados() {
        let resumo = calcular(metas: metas, diasFechados: [], hoje: dia(15, consumo: 500, basal: 0, ativo: 0))

        #expect(resumo.mediaAtual == nil)
        #expect(resumo.projecaoSemanaKg == nil)
        #expect(resumo.metaDeHoje == 1_850)
    }

    @Test func treinoNaoAumentaAMeta() {
        var treinoPesado = hoje
        treinoPesado.ativo = 2_000

        let semTreino = calcular(metas: metas, diasFechados: fechados, hoje: hoje)
        let comTreino = calcular(metas: metas, diasFechados: fechados, hoje: treinoPesado)

        #expect(comTreino.metaDeHoje == semTreino.metaDeHoje)
        #expect(comTreino.deficitReal > semTreino.deficitReal)
    }

    @Test func semanaAcimaDoOrcamento() {
        let resumo = calcular(metas: metas, diasFechados: fechados, hoje: dia(18, consumo: 8_000, basal: 0, ativo: 0))
        #expect(resumo.status == .acima)
    }

    @Test(arguments: [
        (1_780.0, StatusDia.dentro),
        (2_090.0, StatusDia.atencao), // 113%
        (2_200.0, StatusDia.acima),   // 119%
    ])
    func statusDoDia(consumo: Double, esperado: StatusDia) {
        #expect(CalcularStatusDia()(consumo: consumo, meta: 1_850) == esperado)
    }
}
