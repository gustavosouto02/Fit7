#if canImport(HealthKit)
import Foundation
import HealthKit

/// Energia de um dia no Apple Saúde, em kcal.
public struct EnergiaDiariaDTO: Sendable, Equatable {
    public let dia: Date
    public let basal: Double
    public let ativo: Double
}

/// Leitura de energia basal e ativa do Apple Saúde, somada por dia.
public final class HealthKitClient: @unchecked Sendable {
    // HKHealthStore é thread-safe; um por app.
    private let store = HKHealthStore()
    private let tipos: Set<HKObjectType> = [
        HKQuantityType(.basalEnergyBurned),
        HKQuantityType(.activeEnergyBurned),
        HKObjectType.workoutType(),
    ]

    public init() {}

    public var disponivel: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public func pedirLeitura() async throws {
        try await store.requestAuthorization(toShare: [], read: tipos)
    }

    /// Soma diária de basal e ativo entre `inicio` e `fim` (dias sem amostra não aparecem).
    public func energiaPorDia(de inicio: Date, ate fim: Date) async throws -> [EnergiaDiariaDTO] {
        async let basal = somaPorDia(.basalEnergyBurned, de: inicio, ate: fim)
        async let ativo = somaPorDia(.activeEnergyBurned, de: inicio, ate: fim)
        let (porBasal, porAtivo) = try await (basal, ativo)
        let dias = Set(porBasal.keys).union(porAtivo.keys).sorted()
        return dias.map { dia in
            EnergiaDiariaDTO(dia: dia, basal: porBasal[dia] ?? 0, ativo: porAtivo[dia] ?? 0)
        }
    }

    private func somaPorDia(_ identificador: HKQuantityTypeIdentifier, de inicio: Date, ate fim: Date) async throws -> [Date: Double] {
        let calendario = Calendar.current
        let tipo = HKQuantityType(identificador)
        let consulta = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: tipo, predicate: HKQuery.predicateForSamples(withStart: inicio, end: fim)),
            options: .cumulativeSum,
            anchorDate: calendario.startOfDay(for: inicio),
            intervalComponents: DateComponents(day: 1)
        )
        let colecao = try await consulta.result(for: store)
        var porDia: [Date: Double] = [:]
        for estatistica in colecao.statistics() {
            if let soma = estatistica.sumQuantity()?.doubleValue(for: .kilocalorie()), soma > 0 {
                porDia[calendario.startOfDay(for: estatistica.startDate)] = soma
            }
        }
        return porDia
    }
}
#endif
