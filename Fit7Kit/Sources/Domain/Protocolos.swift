import Foundation

/// Onde os dias ficam guardados. Implementado no `Data` (SwiftData).
public protocol RegistroRepository: Sendable {
    func dias(daSemanaQueContem data: Date, inicioSemana: Int) async throws -> [Dia]
    func metas() async throws -> Metas
}

/// Gasto calórico do aparelho. Implementado no `Data` sobre o HealthKit da `Infrastructure`.
public protocol GastoEnergeticoProvider: Sendable {
    /// Basal e ativo de cada dia no intervalo, em kcal.
    func gasto(de inicio: Date, ate fim: Date) async throws -> [GastoDiario]
}

public struct GastoDiario: Sendable, Equatable {
    public let data: Date
    public let basal: Double
    public let ativo: Double

    public init(data: Date, basal: Double, ativo: Double) {
        self.data = data
        self.basal = basal
        self.ativo = ativo
    }
}
