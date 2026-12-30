import Core
import CryptoKit
import Foundation
import OSLog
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
    /// Uma linha por etapa no console do Xcode (filtro "rede"): caminho, status, tempo e o erro exato.
    /// Nunca o corpo: nada do texto ou da foto da refeição.
    private static let log = Log.logger("rede")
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
        Self.log.info("Análise: \(caminho, privacy: .public) para \(self.base.host() ?? "?", privacy: .public)")
        guard atestador.suportado else {
            Self.log.error("App Attest não suportado neste aparelho")
            throw ErroDoProxy.naoSuportado
        }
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
            Self.log.error("Assinatura do App Attest falhou: \(String(describing: error), privacy: .public)")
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
        Self.log.info("Sem chave registrada: registrando no App Attest")

        var pedidoDoDesafio = URLRequest(url: base.appending(path: "v1/attest/desafio"))
        pedidoDoDesafio.timeoutInterval = 15
        let resposta = try await JSONDecoder().decode([String: String].self, from: executar(pedidoDoDesafio))
        guard let desafio = resposta["desafio"] else { throw ErroDoProxy.servidor(status: 200) }

        let chave: String
        let atestado: Foundation.Data
        do {
            chave = try await atestador.gerarChave()
            // Fala com os servidores da Apple: é a etapa que costuma travar em rede ruim.
            atestado = try await atestador.atestar(chave: chave, clientDataHash: Self.sha256(Foundation.Data(desafio.utf8)))
        } catch {
            Self.log.error("App Attest da Apple falhou: \(String(describing: error), privacy: .public)")
            throw error
        }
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
        let caminho = pedido.url?.path() ?? "?"
        let inicio = Date()
        let dados: Foundation.Data
        let resposta: URLResponse
        do {
            (dados, resposta) = try await sessao.data(for: pedido)
        } catch {
            // O código do URLError diz o que houve: -1001 tempo esgotado, -1003 host não encontrado,
            // -1009 sem internet, -1200 TLS, -1005 conexão perdida.
            let codigo = (error as? URLError)?.code.rawValue ?? 0
            let ms = Int(Date().timeIntervalSince(inicio) * 1000)
            let motivo = error.localizedDescription
            Self.log.error("\(caminho, privacy: .public) falhou em \(ms) ms: URLError \(codigo) \(motivo, privacy: .public)")
            throw ErroDoProxy.semConexao
        }
        let status = (resposta as? HTTPURLResponse)?.statusCode ?? 0
        Self.log.info("\(caminho, privacy: .public) → \(status) em \(Int(Date().timeIntervalSince(inicio) * 1000)) ms")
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
