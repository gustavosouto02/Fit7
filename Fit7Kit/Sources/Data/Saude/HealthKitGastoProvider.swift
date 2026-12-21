#if canImport(HealthKit)
import Domain
import Foundation
import Infrastructure

/// Gasto do Apple Saúde para a semana; dias sem dados ficam para a TMB no `Domain`.
public struct HealthKitGastoProvider: GastoEnergeticoProvider, PermissaoDeSaude, EscritaDeSaude {
    private let cliente: HealthKitClient

    public init(cliente: HealthKitClient = HealthKitClient()) {
        self.cliente = cliente
    }

    public var disponivel: Bool { cliente.disponivel }

    public func pedirAcesso() async throws {
        try await cliente.pedirLeitura()
    }

    public func gravar(_ avaliacoes: [Avaliacao]) async throws {
        guard cliente.disponivel else { return }
        try await cliente.gravar(avaliacoes.map { avaliacao in
            MedidaCorporalDTO(
                data: avaliacao.data,
                pesoKg: avaliacao.pesoKg,
                gorduraFracao: avaliacao.gorduraPercentual.map { $0 / 100 },
                massaMagraKg: avaliacao.massaMagraKg,
                cinturaCm: avaliacao.cinturaCm
            )
        })
    }

    public func gasto(de inicio: Date, ate fim: Date) async throws -> [GastoDiario] {
        guard cliente.disponivel else { return [] }
        return try await cliente.energiaPorDia(de: inicio, ate: fim).map { energia in
            GastoDiario(data: energia.dia, basal: energia.basal, ativo: energia.ativo, fonte: .saude)
        }
    }
}
#endif
