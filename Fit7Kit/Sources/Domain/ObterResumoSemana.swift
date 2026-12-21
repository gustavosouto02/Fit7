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
        try await painel().resumo
    }

    /// Tudo o que a tela Semana mostra: resumo, os 7 dias para o gráfico e a média de macros.
    public func painel() async throws -> PainelDaSemana {
        let agora = relogio.agora
        let calendario = Calendar.current
        let metasAtuais = try await metas.metas()
        let semana = Semana.intervalo(contendo: agora, inicioSemana: metasAtuais.inicioSemana, calendario: calendario)

        let itens = try await registros.itens(de: semana.start, ate: semana.end)
        // Sem permissão ou sem Apple Saúde, o gasto vem todo da TMB.
        let doSaude = await (try? gasto?.gasto(de: semana.start, ate: agora)) ?? []
        let gastos = Semana.comTMB(doSaude, semana: semana, agora: agora, tmb: metasAtuais.tmb, calendario: calendario)
        let dias = Semana.dias(itens: itens, gastos: gastos, calendario: calendario)

        let hoje = calendario.startOfDay(for: agora)
        let fechados = Semana.fechados(dias: dias, semana: semana, hoje: hoje, calendario: calendario)
        let diaDeHoje = dias[hoje] ?? Dia(data: hoje, consumo: 0)
        let resumo = calcular(metas: metasAtuais, diasFechados: fechados, hoje: diaDeHoje)

        let status = CalcularStatusDia()
        let faixa = Semana.datas(semana, calendario: calendario).map { data in
            let dia = dias[data]
            let situacao: SituacaoDoDia = if data > hoje {
                .futuro
            } else if data == hoje {
                .hoje
            } else if let dia, dia.registrado {
                .registrado(status(consumo: dia.consumo, meta: metasAtuais.metaDiaria))
            } else {
                .semRegistro
            }
            return DiaNoPainel(data: data, consumo: dia?.consumo ?? 0, gasto: dia?.gasto, situacao: situacao)
        }

        return PainelDaSemana(
            resumo: resumo,
            semana: semana,
            metas: metasAtuais,
            dias: faixa,
            macrosMedios: Self.macrosMedios(itens: itens, fechados: fechados, hoje: hoje, calendario: calendario)
        )
    }

    /// Média diária de P/C/G dos dias fechados com registro; sem nenhum, os de hoje.
    private static func macrosMedios(itens: [ItemRegistrado], fechados: [Dia], hoje: Date, calendario: Calendar) -> Nutrientes? {
        let diasValidos = Set(fechados.filter(\.registrado).map(\.data))
        let consideraHoje = diasValidos.isEmpty
        let considerados = itens.filter { item in
            let dia = calendario.startOfDay(for: item.data)
            return diasValidos.contains(dia) || (consideraHoje && dia == hoje)
        }
        guard !considerados.isEmpty else { return nil }
        let total = considerados.reduce(Nutrientes.zero) { $0 + $1.nutrientes }
        let divisor = Double(max(diasValidos.count, 1))
        return Nutrientes(
            kcal: total.kcal / divisor,
            proteina: total.proteina / divisor,
            carboidrato: total.carboidrato / divisor,
            gordura: total.gordura / divisor
        )
    }
}

public struct DiaNoPainel: Sendable, Equatable, Identifiable {
    public var id: Date { data }
    public let data: Date
    public let consumo: Double
    /// `nil` em dia futuro.
    public let gasto: Double?
    public let situacao: SituacaoDoDia
}

public struct PainelDaSemana: Sendable, Equatable {
    public let resumo: ResumoSemana
    public let semana: DateInterval
    public let metas: Metas
    public let dias: [DiaNoPainel]
    /// `nil` quando a semana ainda não tem nada registrado.
    public let macrosMedios: Nutrientes?

    /// Semana sem nenhum dia fechado com registro: a tela mostra o orçamento, não a média.
    public var semanaNova: Bool { resumo.mediaAtual == nil }
}
