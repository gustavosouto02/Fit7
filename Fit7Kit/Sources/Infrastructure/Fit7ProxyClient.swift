import CryptoKit
import Foundation
#if canImport(DeviceCheck)
import DeviceCheck
#endif

public enum ErroDoProxy: Error, Equatable, Sendable {
    case semConexao
    /// A chave do aparelho não foi aceita nem depois de registrar de novo.
    case naoAutorizado
    case limiteDiario
    /// Sem App Attest (simulador, Mac ou aparelho sem Secure Enclave).
    case naoSuportado
    /// 503 do proxy: o Gemini está sobrecarregado ou sem cota em todos os modelos.
    case ocupado
    case servidor(status: Int)
}

/// Chave do App Attest no Secure Enclave. Separado do cliente para os testes trocarem por um dublê.
public protocol Atestador: Sendable {
    var suportado: Bool { get }
    func gerarChave() async throws -> String
    func atestar(chave: String, clientDataHash: Foundation.Data) async throws -> Foundation.Data
    func assinar(chave: String, clientDataHash: Foundation.Data) async throws -> Foundation.Data
}

#if canImport(DeviceCheck)
/// `DCAppAttestService` do sistema. No simulador `suportado` é falso.
public struct AppAttestDoSistema: Atestador {
    public init() {}

    public var suportado: Bool { DCAppAttestService.shared.isSupported }

    public func gerarChave() async throws -> String {
        try await DCAppAttestService.shared.generateKey()
    }

    public func atestar(chave: String, clientDataHash: Foundation.Data) async throws -> Foundation.Data {
        try await DCAppAttestService.shared.attestKey(chave, clientDataHash: clientDataHash)
    }

    public func assinar(chave: String, clientDataHash: Foundation.Data) async throws -> Foundation.Data {
        try await DCAppAttestService.shared.generateAssertion(chave, clientDataHash: clientDataHash)
    }
}
#endif

/// Onde o id da chave registrada fica guardado (não é segredo: a chave privada não sai do Secure Enclave).
public protocol GuardaDaChave: Sendable {
    func ler() -> String?
    func gravar(_ chave: String?)
}

public struct GuardaDaChaveNoUserDefaults: GuardaDaChave {
    private static let nome = "fit7.appAttest.keyId"
    public init() {}
    public func ler() -> String? { UserDefaults.standard.string(forKey: Self.nome) }
    public func gravar(_ chave: String?) { UserDefaults.standard.set(chave, forKey: Self.nome) }
}

/// Cliente do `fit7-proxy`. Registra a chave do App Attest na primeira vez e assina cada pedido
/// sobre o corpo exato. Devolve o JSON da resposta como veio; quem decodifica é o `Data`.
public actor Fit7ProxyClient {
    private let base: URL
    private let sessao: URLSession
    private let atestador: any Atestador
    private let guarda: any GuardaDaChave

    public init(
        base: URL,
        sessao: URLSession = .shared,
        atestador: any Atestador,
        guarda: any GuardaDaChave = GuardaDaChaveNoUserDefaults()
    ) {
        self.base = base
        self.sessao = sessao
        self.atestador = atestador
        self.guarda = guarda
    }

    public func analisar(texto: String) async throws -> Foundation.Data {
        try await enviar("v1/analisar/texto", corpo: JSONSerialization.data(withJSONObject: ["texto": texto]))
    }

    public func analisar(fotoJPEG: Foundation.Data, contexto: String?) async throws -> Foundation.Data {
        var corpo = ["imagem": fotoJPEG.base64EncodedString()]
        if let contexto, !contexto.isEmpty { corpo["contexto"] = contexto }
        return try await enviar("v1/analisar/foto", corpo: JSONSerialization.data(withJSONObject: corpo))
    }

    /// Um 401 pode ser a chave que o servidor esqueceu (KV novo): registra de novo e tenta uma vez só.
    private func enviar(_ caminho: String, corpo: Foundation.Data) async throws -> Foundation.Data {
        guard atestador.suportado else { throw ErroDoProxy.naoSuportado }
        do {
            return try await enviarAssinado(caminho, corpo: corpo, chave: chaveRegistrada())
        } catch ErroDoProxy.naoAutorizado {
            guarda.gravar(nil)
            return try await enviarAssinado(caminho, corpo: corpo, chave: chaveRegistrada())
        }
    }

    private func enviarAssinado(_ caminho: String, corpo: Foundation.Data, chave: String) async throws -> Foundation.Data {
        let assercao: Foundation.Data
        do {
            assercao = try await atestador.assinar(chave: chave, clientDataHash: Self.sha256(corpo))
        } catch {
            // Chave apagada do Secure Enclave (app reinstalado, backup restaurado): registra outra.
            throw ErroDoProxy.naoAutorizado
        }
        var pedido = URLRequest(url: base.appending(path: caminho))
        pedido.httpMethod = "POST"
        pedido.httpBody = corpo
        // O proxy desiste em 28 s (troca de modelo e de formato incluídas); o app espera um pouco mais.
        pedido.timeoutInterval = 35
        pedido.setValue("application/json", forHTTPHeaderField: "Content-Type")
        pedido.setValue(chave, forHTTPHeaderField: "X-Fit7-Chave")
        pedido.setValue(assercao.base64EncodedString(), forHTTPHeaderField: "X-Fit7-Assercao")
        return try await executar(pedido)
    }

    private func chaveRegistrada() async throws -> String {
        if let chave = guarda.ler() { return chave }

        var pedidoDoDesafio = URLRequest(url: base.appending(path: "v1/attest/desafio"))
        pedidoDoDesafio.timeoutInterval = 15
        let resposta = try await JSONDecoder().decode([String: String].self, from: executar(pedidoDoDesafio))
        guard let desafio = resposta["desafio"] else { throw ErroDoProxy.servidor(status: 200) }

        let chave = try await atestador.gerarChave()
        let atestado = try await atestador.atestar(chave: chave, clientDataHash: Self.sha256(Foundation.Data(desafio.utf8)))
        var registro = URLRequest(url: base.appending(path: "v1/attest/registrar"))
        registro.httpMethod = "POST"
        registro.timeoutInterval = 15
        registro.setValue("application/json", forHTTPHeaderField: "Content-Type")
        registro.httpBody = try JSONSerialization.data(withJSONObject: [
            "keyId": chave,
            "attestation": atestado.base64EncodedString(),
            "desafio": desafio,
        ])
        do {
            _ = try await executar(registro)
        } catch ErroDoProxy.naoAutorizado {
            // A Apple não atestou (build de outro time, ambiente errado): não adianta tentar de novo.
            throw ErroDoProxy.naoSuportado
        }
        guarda.gravar(chave)
        return chave
    }

    private func executar(_ pedido: URLRequest) async throws -> Foundation.Data {
        let dados: Foundation.Data
        let resposta: URLResponse
        do {
            (dados, resposta) = try await sessao.data(for: pedido)
        } catch {
            throw ErroDoProxy.semConexao
        }
        let status = (resposta as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200 ..< 300: return dados
        case 401: throw ErroDoProxy.naoAutorizado
        case 429: throw ErroDoProxy.limiteDiario
        case 503: throw ErroDoProxy.ocupado
        default: throw ErroDoProxy.servidor(status: status)
        }
    }

    static func sha256(_ dados: Foundation.Data) -> Foundation.Data {
        Foundation.Data(SHA256.hash(data: dados))
    }
}
