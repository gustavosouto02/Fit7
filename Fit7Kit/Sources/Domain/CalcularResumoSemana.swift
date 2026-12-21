import Foundation

/// Tudo o que a tela Semana mostra, já calculado.
public struct ResumoSemana: Sendable, Equatable {
    public let orcamento: Double
    /// Média dos dias fechados com registro. `nil` se nenhum tiver registro.
    public let mediaAtual: Double?
    public let saldoRestante: Double
    /// Média disponível para os dias que faltam, hoje incluído. É a meta adaptada de hoje.
    public let metaDeHoje: Double
    public let restamHoje: Double
    public let gastoTotal: Double
    public let deficitReal: Double
    public let gorduraEstimadaKg: Double
    /// `nil` sem dias fechados.
    public let projecaoSemanaKg: Double?
    public let status: StatusSemana
    /// Dias fechados sem nenhum registro (contados como neutros).
    public let diasSemRegistro: Int
    /// Algum dia do déficit usou a TMB por falta de dados do Watch.
    public let gastoEstimado: Bool
}

/// Calcula o resumo da semana. Função pura; as fórmulas estão na skill `fit7-domain-rules`.
public struct CalcularResumoSemana: Sendable {
    public init() {}

    /// - Parameters:
    ///   - metas: metas do usuário.
    ///   - diasFechados: dias da semana anteriores a hoje, em ordem.
    ///   - hoje: o dia de hoje (consumo e gasto até agora).
    public func callAsFunction(metas: Metas, diasFechados: [Dia], hoje: Dia) -> ResumoSemana {
        let orcamento = metas.orcamentoSemanal
        let registrados = diasFechados.filter(\.registrado)
        let diasSemRegistro = diasFechados.count - registrados.count

        // Dia sem registro é neutro: no orçamento, vale exatamente a meta.
        let consumoFechado = diasFechados.reduce(0) { $0 + ($1.registrado ? $1.consumo : metas.metaDiaria) }
        let saldo = orcamento - consumoFechado - hoje.consumo
        let diasRestantes = Double(max(7 - diasFechados.count, 1))
        let metaDeHoje = (orcamento - consumoFechado) / diasRestantes

        // Média e déficit só com o que foi registrado (hoje sempre entra no déficit).
        let consumoRegistrado = registrados.reduce(0) { $0 + $1.consumo }
        let mediaAtual: Double? = registrados.isEmpty ? nil : consumoRegistrado / Double(registrados.count)
        let considerados = registrados + [hoje]
        let gastoTotal = considerados.reduce(0) { $0 + $1.gasto }
        let deficit = gastoTotal - consumoRegistrado - hoje.consumo

        let projecao: Double? = diasFechados.isEmpty ? nil : {
            let gastoMedio = diasFechados.reduce(0) { $0 + $1.gasto } / Double(diasFechados.count)
            return (gastoMedio * 7 - orcamento) / kcalPorKgDeGordura
        }()

        return ResumoSemana(
            orcamento: orcamento,
            mediaAtual: mediaAtual,
            saldoRestante: saldo,
            metaDeHoje: metaDeHoje,
            restamHoje: metaDeHoje - hoje.consumo,
            gastoTotal: gastoTotal,
            deficitReal: deficit,
            gorduraEstimadaKg: deficit / kcalPorKgDeGordura,
            projecaoSemanaKg: projecao,
            status: Self.status(saldo: saldo, metaDeHoje: metaDeHoje, metaDiaria: metas.metaDiaria),
            diasSemRegistro: diasSemRegistro,
            gastoEstimado: considerados.contains(where: \.gastoEstimado)
        )
    }

    static func status(saldo: Double, metaDeHoje: Double, metaDiaria: Double) -> StatusSemana {
        if saldo < 0 { return .acima }
        if metaDeHoje < metaDiaria * 0.9 { return .atencao }
        return .dentro
    }
}

/// Status de um dia: ≤ 100% dentro, até 115% atenção, acima disso acima.
public struct CalcularStatusDia: Sendable {
    public init() {}

    public func callAsFunction(_ dia: Dia, meta: Double) -> StatusDia {
        dia.registrado ? callAsFunction(consumo: dia.consumo, meta: meta) : .semRegistro
    }

    public func callAsFunction(consumo: Double, meta: Double) -> StatusDia {
        guard meta > 0 else { return .dentro }
        let proporcao = consumo / meta
        if proporcao <= 1.0 { return .dentro }
        if proporcao <= 1.15 { return .atencao }
        return .acima
    }
}
