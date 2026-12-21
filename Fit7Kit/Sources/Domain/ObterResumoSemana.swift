import Foundation

/// Busca a semana no repositório e calcula o resumo. É o que a tela Semana chama.
public struct ObterResumoSemana: Sendable {
    private let repositorio: any RegistroRepository
    private let agora: @Sendable () -> Date
    private let calcular = CalcularResumoSemana()

    public init(repositorio: any RegistroRepository, agora: @escaping @Sendable () -> Date = { Date() }) {
        self.repositorio = repositorio
        self.agora = agora
    }

    public func callAsFunction() async throws -> ResumoSemana {
        let hoje = agora()
        let metas = try await repositorio.metas()
        let dias = try await repositorio.dias(daSemanaQueContem: hoje, inicioSemana: metas.inicioSemana)

        let calendario = Calendar.current
        let inicioDeHoje = calendario.startOfDay(for: hoje)
        let fechados = dias
            .filter { calendario.startOfDay(for: $0.data) < inicioDeHoje }
            .sorted { $0.data < $1.data }
        let diaDeHoje = dias.first { calendario.isDate($0.data, inSameDayAs: hoje) } ?? Dia(data: hoje, consumo: 0)

        return calcular(metas: metas, diasFechados: fechados, hoje: diaDeHoje)
    }
}
