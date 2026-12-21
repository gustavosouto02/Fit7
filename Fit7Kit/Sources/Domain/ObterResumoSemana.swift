import Foundation

/// Busca a semana atual e calcula o resumo. É o que a tela Semana chama.
public struct ObterResumoSemana: Sendable {
    private let registros: any RegistroRepository
    private let metas: any MetasRepository
    private let gasto: (any GastoEnergeticoProvider)?
    private let relogio: any Relogio
    private let calcular = CalcularResumoSemana()

    public init(
        registros: any RegistroRepository,
        metas: any MetasRepository,
        gasto: (any GastoEnergeticoProvider)? = nil,
        relogio: any Relogio = RelogioDoSistema()
    ) {
        self.registros = registros
        self.metas = metas
        self.gasto = gasto
        self.relogio = relogio
    }

    public func callAsFunction() async throws -> ResumoSemana {
        let agora = relogio.agora
        let calendario = Calendar.current
        let metasAtuais = try await metas.metas()
        let semana = Semana.intervalo(contendo: agora, inicioSemana: metasAtuais.inicioSemana, calendario: calendario)

        let itens = try await registros.itens(de: semana.start, ate: semana.end)
        let gastos = try await gasto?.gasto(de: semana.start, ate: agora) ?? []
        let dias = Semana.dias(itens: itens, gastos: gastos, calendario: calendario)

        let hoje = calendario.startOfDay(for: agora)
        let fechados = Semana.fechados(dias: dias, semana: semana, hoje: hoje, calendario: calendario)
        let diaDeHoje = dias[hoje] ?? Dia(data: hoje, consumo: 0)

        return calcular(metas: metasAtuais, diasFechados: fechados, hoje: diaDeHoje)
    }
}
