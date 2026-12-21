@testable import Domain
import Foundation
import Testing

/// Exemplo canônico da skill `fit7-domain-rules`:
/// meta 1.850, semana de seg 15 a dom 21, hoje = quinta 18.
@Suite("Resumo da semana")
struct CalcularResumoSemanaTests {
    let metas = Metas(metaDiaria: 1850)
    let calcular = CalcularResumoSemana()

    func dia(_ diaDoMes: Int, consumo: Double, basal: Double, ativo: Double) -> Dia {
        let data = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 12, day: diaDoMes).date!
        return Dia(data: data, consumo: consumo, basal: basal, ativo: ativo)
    }

    var fechados: [Dia] {
        [
            dia(15, consumo: 1780, basal: 1780, ativo: 780),
            dia(16, consumo: 2090, basal: 1780, ativo: 640),
            dia(17, consumo: 1640, basal: 1780, ativo: 910),
        ]
    }

    var hoje: Dia { dia(18, consumo: 1120, basal: 1038, ativo: 420) }

    @Test func exemploCanonico() throws {
        let resumo = calcular(metas: metas, diasFechados: fechados, hoje: hoje)
        let mediaAtual = try #require(resumo.mediaAtual)
        let projecao = try #require(resumo.projecaoSemanaKg)

        #expect(resumo.orcamento == 12_950)
        #expect(mediaAtual.rounded() == 1837)
        #expect(resumo.saldoRestante == 6320)
        #expect(resumo.metaDeHoje == 1860)
        #expect(resumo.restamHoje == 740)
        #expect(resumo.gastoTotal == 9128)
        #expect(resumo.deficitReal == 2498)
        #expect((resumo.gorduraEstimadaKg * 100).rounded() / 100 == 0.32)
        #expect((projecao * 100).rounded() / 100 == 0.64)
        #expect(resumo.status == .dentro)
    }

    @Test func primeiroDiaSemDiasFechados() {
        let resumo = calcular(metas: metas, diasFechados: [], hoje: dia(15, consumo: 500, basal: 0, ativo: 0))

        #expect(resumo.mediaAtual == nil)
        #expect(resumo.projecaoSemanaKg == nil)
        #expect(resumo.metaDeHoje == 1850)
    }

    @Test func treinoNaoAumentaAMeta() {
        var treinoPesado = hoje
        treinoPesado.ativo = 2000

        let semTreino = calcular(metas: metas, diasFechados: fechados, hoje: hoje)
        let comTreino = calcular(metas: metas, diasFechados: fechados, hoje: treinoPesado)

        #expect(comTreino.metaDeHoje == semTreino.metaDeHoje)
        #expect(comTreino.deficitReal > semTreino.deficitReal)
    }

    @Test func semanaAcimaDoOrcamento() {
        let resumo = calcular(metas: metas, diasFechados: fechados, hoje: dia(18, consumo: 8000, basal: 0, ativo: 0))
        #expect(resumo.status == .acima)
    }

    @Test(arguments: [
        (1780.0, StatusDia.dentro),
        (2090.0, StatusDia.atencao), // 113%
        (2200.0, StatusDia.acima), // 119%
    ])
    func statusDoDia(consumo: Double, esperado: StatusDia) {
        #expect(CalcularStatusDia()(consumo: consumo, meta: 1850) == esperado)
    }

    @Test func esquecerUmDiaNaoLiberaCalorias() {
        let segundaEsquecida = Dia.semRegistro(fechados[0].data)
        let resumo = calcular(metas: metas, diasFechados: [segundaEsquecida] + fechados.dropFirst(), hoje: hoje)

        // Segunda vale a meta (1850) no orçamento e fica fora da média.
        #expect(resumo.metaDeHoje == 1842.5) // (12.950 − 1.850 − 2.090 − 1.640) ÷ 4
        #expect(resumo.mediaAtual == 1865) // (2.090 + 1.640) ÷ 2
        #expect(resumo.diasSemRegistro == 1)
    }

    @Test func diaSemRegistroTemStatusProprio() {
        #expect(CalcularStatusDia()(Dia.semRegistro(Date()), meta: 1850) == .semRegistro)
        #expect(CalcularStatusDia()(Dia(data: Date(), consumo: 2090), meta: 1850) == .atencao)
    }
}
