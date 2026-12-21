import Foundation

/// Consumo e gasto de um dia. Valores em kcal.
public struct Dia: Sendable, Equatable, Identifiable {
    public var id: Date { data }
    public let data: Date
    public var consumo: Double
    /// Gasto em repouso (HealthKit `basalEnergyBurned`).
    public var basal: Double
    /// Gasto ativo (HealthKit `activeEnergyBurned`). Nunca aumenta a meta.
    public var ativo: Double
    /// `false` quando o usuário não registrou nada no dia. Dia sem registro é neutro:
    /// fica fora da média e do déficit, e conta como a meta no orçamento.
    public var registrado: Bool
    /// `true` quando o gasto veio da TMB (sem dados do Watch), não do Apple Saúde.
    public var gastoEstimado: Bool

    public init(
        data: Date,
        consumo: Double,
        basal: Double = 0,
        ativo: Double = 0,
        registrado: Bool = true,
        gastoEstimado: Bool = false
    ) {
        self.data = data
        self.consumo = consumo
        self.basal = basal
        self.ativo = ativo
        self.registrado = registrado
        self.gastoEstimado = gastoEstimado
    }

    /// Dia sem nenhum item registrado.
    public static func semRegistro(_ data: Date) -> Dia {
        Dia(data: data, consumo: 0, registrado: false)
    }

    public var gasto: Double { basal + ativo }
}

/// Metas do usuário.
public struct Metas: Sendable, Equatable {
    public var metaDiaria: Double
    /// 1 = domingo … 7 = sábado (`Calendar.weekday`). Padrão: segunda.
    public var inicioSemana: Int
    /// Gasto basal por dia usado quando não há dados do Watch (taxa metabólica basal).
    public var tmb: Double
    /// Gramas por dia de proteína, carboidrato e gordura (kcal fica zerado).
    public var macros: Nutrientes

    public static let macrosPadrao = Nutrientes(kcal: 0, proteina: 150, carboidrato: 190, gordura: 55)

    public init(metaDiaria: Double, inicioSemana: Int = 2, tmb: Double = 1780, macros: Nutrientes = Metas.macrosPadrao) {
        self.metaDiaria = metaDiaria
        self.inicioSemana = inicioSemana
        self.tmb = tmb
        self.macros = macros
    }

    public var orcamentoSemanal: Double { metaDiaria * 7 }
}

public enum StatusDia: Sendable, Equatable {
    case dentro, atencao, acima, semRegistro
}

public enum StatusSemana: Sendable, Equatable {
    case dentro, atencao, acima
}

/// Gordura corporal equivalente a 1 kg, em kcal.
public let kcalPorKgDeGordura: Double = 7700
