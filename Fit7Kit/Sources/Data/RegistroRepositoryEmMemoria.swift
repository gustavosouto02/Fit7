import Core
import Domain
import Foundation
import Infrastructure

/// Repositório em memória da Fase 0. Será trocado pelo de SwiftData sem mudar o Domain.
public actor RegistroRepositoryEmMemoria: RegistroRepository {
    private var diasGuardados: [Dia]
    private var metasAtuais: Metas

    public init(dias: [Dia] = [], metas: Metas = Metas(metaDiaria: 1_850)) {
        self.diasGuardados = dias
        self.metasAtuais = metas
    }

    public func dias(daSemanaQueContem data: Date, inicioSemana: Int) async throws -> [Dia] {
        var calendario = Calendar.current
        calendario.firstWeekday = inicioSemana
        guard let semana = calendario.dateInterval(of: .weekOfYear, for: data) else { return [] }
        return diasGuardados.filter { semana.contains($0.data) }
    }

    public func metas() async throws -> Metas {
        metasAtuais
    }

    public func salvar(_ dia: Dia) {
        let calendario = Calendar.current
        diasGuardados.removeAll { calendario.isDate($0.data, inSameDayAs: dia.data) }
        diasGuardados.append(dia)
    }
}
