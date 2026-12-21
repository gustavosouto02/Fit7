import Foundation

/// Situação de um dia na faixa de dias do Diário.
public enum SituacaoDoDia: Sendable, Equatable {
    case registrado(StatusDia)
    case semRegistro
    case hoje
    case futuro
}

public struct DiaNoDiario: Sendable, Equatable, Identifiable {
    public var id: Date { data }
    public let data: Date
    public let consumo: Double
    public let situacao: SituacaoDoDia
}

/// Tudo o que a tela Diário mostra para o dia escolhido.
public struct Diario: Sendable, Equatable {
    public let dia: Date
    public let semana: [DiaNoDiario]
    public let itens: [Refeicao: [ItemRegistrado]]
    public let total: Nutrientes
    /// Hoje e dias futuros: a meta adaptada (média disponível). Dias passados: a meta diária.
    public let meta: Double

    public var restam: Double { meta - total.kcal }
    public var ehHoje: Bool { semana.first { $0.data == dia }?.situacao == .hoje }
}

/// Monta o Diário de um dia: itens por refeição, total, meta do dia e a situação dos 7 dias da semana.
public struct ObterDiario: Sendable {
    private let registros: any RegistroRepository
    private let metas: any MetasRepository
    private let relogio: any Relogio
    private let calcular = CalcularResumoSemana()
    private let status = CalcularStatusDia()

    public init(registros: any RegistroRepository, metas: any MetasRepository, relogio: any Relogio = RelogioDoSistema()) {
        self.registros = registros
        self.metas = metas
        self.relogio = relogio
    }

    public func callAsFunction(dia: Date) async throws -> Diario {
        let calendario = Calendar.current
        let metasAtuais = try await metas.metas()
        let hoje = calendario.startOfDay(for: relogio.agora)
        let diaEscolhido = calendario.startOfDay(for: dia)
        let semana = Semana.intervalo(contendo: diaEscolhido, inicioSemana: metasAtuais.inicioSemana, calendario: calendario)

        let itens = try await registros.itens(de: semana.start, ate: semana.end)
        let dias = Semana.dias(itens: itens, gastos: [], calendario: calendario)

        let faixa = Semana.datas(semana, calendario: calendario).map { data in
            let consumo = dias[data]?.consumo ?? 0
            let situacao: SituacaoDoDia = if data > hoje {
                .futuro
            } else if data == hoje {
                .hoje
            } else if let registrado = dias[data], registrado.registrado {
                .registrado(status(consumo: registrado.consumo, meta: metasAtuais.metaDiaria))
            } else {
                .semRegistro
            }
            return DiaNoDiario(data: data, consumo: consumo, situacao: situacao)
        }

        let doDia = itens.filter { calendario.isDate($0.data, inSameDayAs: diaEscolhido) }
        let porRefeicao = Dictionary(grouping: doDia, by: \.refeicao)
        let total = doDia.reduce(Nutrientes.zero) { $0 + $1.nutrientes }

        return Diario(
            dia: diaEscolhido,
            semana: faixa,
            itens: porRefeicao,
            total: total,
            meta: meta(do: diaEscolhido, hoje: hoje, semana: semana, dias: dias, metas: metasAtuais)
        )
    }

    /// A meta de hoje (e de um dia futuro desta semana) é a média disponível, a mesma da tela Semana.
    private func meta(
        do dia: Date,
        hoje: Date,
        semana: DateInterval,
        dias: [Date: Dia],
        metas: Metas
    ) -> Double {
        guard dia >= hoje, semana.contains(hoje) else { return metas.metaDiaria }
        let fechados = Semana.fechados(dias: dias, semana: semana, hoje: hoje)
        let diaDeHoje = dias[hoje] ?? Dia(data: hoje, consumo: 0)
        return calcular(metas: metas, diasFechados: fechados, hoje: diaDeHoje).metaDeHoje
    }
}
