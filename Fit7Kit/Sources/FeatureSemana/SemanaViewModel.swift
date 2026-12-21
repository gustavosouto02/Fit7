import Domain
import Foundation
import Observation

@MainActor
@Observable
public final class SemanaViewModel {
    public enum Estado: Equatable {
        case carregando
        case pronto(ResumoSemana)
        case erro
    }

    public private(set) var estado: Estado = .carregando
    private let obterResumo: ObterResumoSemana

    public init(obterResumo: ObterResumoSemana) {
        self.obterResumo = obterResumo
    }

    public func carregar() async {
        do {
            estado = .pronto(try await obterResumo())
        } catch {
            estado = .erro
        }
    }
}
