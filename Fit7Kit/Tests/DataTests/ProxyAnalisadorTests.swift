import CryptoKit
@testable import Data
import Domain
import Foundation
@testable import Infrastructure
import Testing

/// Proxy de mentira: responde por rota, na ordem da lista de cada uma, e anota os pedidos.
private final class ProxyFalso: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var respostas: [String: [(status: Int, corpo: Foundation.Data)]] = [:]
    nonisolated(unsafe) static var pedidos: [(caminho: String, corpo: Foundation.Data, cabecalhos: [String: String])] = []

    override static func canInit(with _: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let caminho = request.url?.path ?? ""
        Self.pedidos.append((caminho, Self.corpo(de: request), request.allHTTPHeaderFields ?? [:]))
        var fila = Self.respostas[caminho] ?? []
        let resposta = fila.isEmpty ? (status: 500, corpo: Foundation.Data()) : fila.removeFirst()
        if fila.isEmpty, let ultima = Self.respostas[caminho]?.last { fila = [ultima] } // a última se repete
        Self.respostas[caminho] = fila
        let http = HTTPURLResponse(url: request.url!, statusCode: resposta.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: resposta.corpo)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    /// Dentro do URLProtocol o corpo chega como stream.
    private static func corpo(de pedido: URLRequest) -> Foundation.Data {
        if let corpo = pedido.httpBody { return corpo }
        guard let stream = pedido.httpBodyStream else { return Foundation.Data() }
        stream.open()
        defer { stream.close() }
        var dados = Foundation.Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let lidos = stream.read(&buffer, maxLength: buffer.count)
            guard lidos > 0 else { break }
            dados.append(buffer, count: lidos)
        }
        return dados
    }
}

private final class AtestadorFalso: Atestador, @unchecked Sendable {
    var chavesGeradas = 0
    var hashesAssinados: [Foundation.Data] = []
    var suportado: Bool { true }

    func gerarChave() async throws -> String {
        chavesGeradas += 1
        return "chave-nova-\(chavesGeradas)"
    }

    func atestar(chave _: String, clientDataHash _: Foundation.Data) async throws -> Foundation.Data { Foundation.Data([1, 2, 3]) }

    func assinar(chave _: String, clientDataHash: Foundation.Data) async throws -> Foundation.Data {
        hashesAssinados.append(clientDataHash)
        return Foundation.Data([9, 9])
    }
}

private final class GuardaFalsa: GuardaDaChave, @unchecked Sendable {
    var chave: String?
    init(_ chave: String?) { self.chave = chave }
    func ler() -> String? { chave }
    func gravar(_ chave: String?) { self.chave = chave }
}

@Suite("Cliente do fit7-proxy", .serialized)
struct ProxyAnalisadorTests {
    let fixture: Foundation.Data
    let sessao: URLSession

    init() throws {
        let url = try #require(Bundle.module.url(forResource: "proxy-analise-texto", withExtension: "json", subdirectory: "Fixtures"))
        fixture = try Foundation.Data(contentsOf: url)
        let configuracao = URLSessionConfiguration.ephemeral
        configuracao.protocolClasses = [ProxyFalso.self]
        sessao = URLSession(configuration: configuracao)
        ProxyFalso.pedidos = []
    }

    private func cliente(_ atestador: AtestadorFalso, _ guarda: GuardaFalsa) -> Fit7ProxyClient {
        Fit7ProxyClient(base: URL(string: "https://proxy.fit7")!, sessao: sessao, atestador: atestador, guarda: guarda)
    }

    func analises() -> [(caminho: String, corpo: Foundation.Data, cabecalhos: [String: String])] {
        ProxyFalso.pedidos.filter { $0.caminho == "/v1/analisar/texto" }
    }

    /// O servidor perdeu a chave (KV novo): o app registra outra sozinho e o pedido passa, sem a pessoa ver erro.
    @Test func chaveEsquecidaPeloServidorRegistraDeNovo() async throws {
        ProxyFalso.respostas = [
            "/v1/analisar/texto": [(401, Foundation.Data()), (200, fixture)],
            "/v1/attest/desafio": [(200, Foundation.Data(#"{"desafio":"d1"}"#.utf8))],
            "/v1/attest/registrar": [(204, Foundation.Data())],
        ]
        let atestador = AtestadorFalso()
        let guarda = GuardaFalsa("chave-velha")

        let itens = try await ProxyAnalisadorDeRefeicao(cliente: cliente(atestador, guarda)).analisar(texto: "95g arroz")

        #expect(itens.map(\.nome) == ["Arroz branco cozido", "Feijão preto cozido", "Frango à milanesa"])
        #expect(itens.map(\.preparo) == ["cozido", nil, "empanado e frito"])
        #expect(guarda.chave == "chave-nova-1")
        #expect(analises().map { $0.cabecalhos["X-Fit7-Chave"] } == ["chave-velha", "chave-nova-1"])
        // A asserção cobre o corpo exato que foi enviado.
        let ultima = try #require(analises().last)
        #expect(atestador.hashesAssinados.last == Foundation.Data(SHA256.hash(data: ultima.corpo)))
    }

    /// 401 depois de registrar de novo não vira laço: tenta uma vez e para.
    @Test func recusadoDeNovoParaNaSegundaTentativa() async {
        ProxyFalso.respostas = [
            "/v1/analisar/texto": [(401, Foundation.Data())],
            "/v1/attest/desafio": [(200, Foundation.Data(#"{"desafio":"d1"}"#.utf8))],
            "/v1/attest/registrar": [(204, Foundation.Data())],
        ]
        let analisador = ProxyAnalisadorDeRefeicao(cliente: cliente(AtestadorFalso(), GuardaFalsa("chave-velha")))

        await #expect(throws: ErroDeAnalise.servidor) { try await analisador.analisar(texto: "95g arroz") }
        #expect(analises().count == 2)
    }
}
