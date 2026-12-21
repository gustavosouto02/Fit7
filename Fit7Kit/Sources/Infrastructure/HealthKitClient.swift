#if canImport(HealthKit)
import Foundation
import HealthKit

/// Energia de um dia no Apple Saúde, em kcal.
public struct EnergiaDiariaDTO: Sendable, Equatable {
    public let dia: Date
    public let basal: Double
    public let ativo: Double
}

/// Medidas de uma avaliação para gravar no Apple Saúde.
public struct MedidaCorporalDTO: Sendable, Equatable {
    public let data: Date
    public let pesoKg: Double?
    /// 0,233 = 23,3%.
    public let gorduraFracao: Double?
    public let massaMagraKg: Double?
    public let cinturaCm: Double?

    public init(data: Date, pesoKg: Double?, gorduraFracao: Double?, massaMagraKg: Double?, cinturaCm: Double?) {
        self.data = data
        self.pesoKg = pesoKg
        self.gorduraFracao = gorduraFracao
        self.massaMagraKg = massaMagraKg
        self.cinturaCm = cinturaCm
    }
}

/// Leitura de energia basal e ativa do Apple Saúde, somada por dia, e escrita das medidas das avaliações.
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

    /// Grava peso, % de gordura, massa magra e cintura na data de cada avaliação. Cada amostra tem um
    /// identificador de sincronização: importar a mesma avaliação de novo substitui, não duplica.
    public func gravar(_ medidas: [MedidaCorporalDTO]) async throws {
        let tipos: Set<HKSampleType> = [
            HKQuantityType(.bodyMass),
            HKQuantityType(.bodyFatPercentage),
            HKQuantityType(.leanBodyMass),
            HKQuantityType(.waistCircumference),
        ]
        try await store.requestAuthorization(toShare: tipos, read: [])
        var amostras: [HKQuantitySample] = []
        for medida in medidas {
            let quilo = HKUnit.gramUnit(with: .kilo)
            if let valor = medida.pesoKg { amostras.append(amostra(.bodyMass, valor, quilo, medida.data)) }
            if let valor = medida.gorduraFracao { amostras.append(amostra(.bodyFatPercentage, valor, .percent(), medida.data)) }
            if let valor = medida.massaMagraKg { amostras.append(amostra(.leanBodyMass, valor, quilo, medida.data)) }
            if let valor = medida.cinturaCm {
                amostras.append(amostra(.waistCircumference, valor, .meterUnit(with: .centi), medida.data))
            }
        }
        guard !amostras.isEmpty else { return }
        try await store.save(amostras)
    }

    private func amostra(_ tipo: HKQuantityTypeIdentifier, _ valor: Double, _ unidade: HKUnit, _ data: Date) -> HKQuantitySample {
        let dia = ISO8601DateFormatter.string(from: data, timeZone: .current, formatOptions: [.withFullDate])
        return HKQuantitySample(
            type: HKQuantityType(tipo),
            quantity: HKQuantity(unit: unidade, doubleValue: valor),
            start: data,
            end: data,
            metadata: [
                HKMetadataKeySyncIdentifier: "fit7.avaliacao.\(tipo.rawValue).\(dia)",
                HKMetadataKeySyncVersion: 1,
            ]
        )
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
