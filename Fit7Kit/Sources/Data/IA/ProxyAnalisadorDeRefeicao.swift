import Core
import Domain
import Foundation
import Infrastructure
import OSLog

/// Resposta do `fit7-proxy`: `POST /v1/analisar/texto` e `/foto`.
struct ItensAnalisadosDTO: Decodable, Sendable {
    struct Item: Decodable, Sendable {
        let nome: String
        let preparo: String?
        let gramas: Double
        let confianca: Double
    }

    let itens: [Item]
}

enum ItemAnalisadoMapper {
    static func toDomain(_ dto: ItensAnalisadosDTO) -> [ItemSugerido] {
        dto.itens.map { ItemSugerido(nome: $0.nome, preparo: $0.preparo, gramas: $0.gramas, confianca: $0.confianca) }
    }

    static func erro(_ erro: any Error) -> ErroDeAnalise {
        // Só o tipo do erro e o status HTTP, nunca o texto ou a foto: aparece no console do Xcode.
        Log.logger("ia").error("Análise falhou: \(String(describing: erro), privacy: .public)")
        switch erro as? ErroDoProxy {
        case .semConexao: return .semConexao
        case .limiteDiario: return .limiteDiario
        case .naoSuportado: return .aparelhoNaoSuportado
        case .ocupado: return .iaOcupada
        case .naoAutorizado, .servidor, nil: return .servidor
        }
    }
}

/// Texto e foto vão ao `fit7-proxy`, que chama o Gemini. Só o texto ou a foto saem do aparelho (regra 8).
public struct ProxyAnalisadorDeRefeicao: AnalisadorDeRefeicao {
    private let cliente: Fit7ProxyClient

    public init(cliente: Fit7ProxyClient) {
        self.cliente = cliente
    }

    /// Com o App Attest do aparelho. `nil` sem endereço `https` (proxy ainda não publicado) ou sem DeviceCheck.
    public static func doAparelho(endereco: String?) -> ProxyAnalisadorDeRefeicao? {
        #if canImport(DeviceCheck)
        guard let endereco, let base = URL(string: endereco), base.scheme == "https", base.host() != nil else { return nil }
        return ProxyAnalisadorDeRefeicao(cliente: Fit7ProxyClient(base: base, atestador: AppAttestDoSistema()))
        #else
        return nil
        #endif
    }

    public func analisar(texto: String) async throws -> [ItemSugerido] {
        try await decodificar { try await cliente.analisar(texto: texto) }
    }

    public func analisar(foto: Foundation.Data, contexto: String?) async throws -> [ItemSugerido] {
        try await decodificar { try await cliente.analisar(fotoJPEG: foto, contexto: contexto) }
    }

    private func decodificar(_ pedido: () async throws -> Foundation.Data) async throws -> [ItemSugerido] {
        let dados: Foundation.Data
        do {
            dados = try await pedido()
        } catch {
            throw ItemAnalisadoMapper.erro(error)
        }
        guard let dto = try? JSONDecoder().decode(ItensAnalisadosDTO.self, from: dados) else { throw ErroDeAnalise.servidor }
        return ItemAnalisadoMapper.toDomain(dto)
    }
}
