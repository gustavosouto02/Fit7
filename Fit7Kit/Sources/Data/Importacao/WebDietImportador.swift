import Domain
import Foundation
import Infrastructure

/// Lê PDFs e imagens do WebDiet no próprio aparelho: nada vai para a rede.
public struct WebDietImportador: ImportadorDeDocumento {
    private let leitor: LeitorDeDocumentoClient
    private let taco: TacoAlimentoRepository

    public init(leitor: LeitorDeDocumentoClient = LeitorDeDocumentoClient(), taco: TacoAlimentoRepository) {
        self.leitor = leitor
        self.taco = taco
    }

    public func ler(_ arquivo: URL) async throws -> DocumentoImportado {
        let lido = try await leitor.ler(arquivo)
        return try await interpretar(lido.texto, paginas: lido.paginas)
    }

    /// Texto já extraído → documento. Separado de `ler` para os testes usarem texto.
    func interpretar(_ texto: String, paginas: Int) async throws -> DocumentoImportado {
        switch WebDietParser.tipo(texto) {
        case .plano:
            guard let dto = WebDietParser.plano(texto) else { return .desconhecido(paginas: paginas) }
            var correspondencias: [String: Alimento] = [:]
            for nome in Set(dto.refeicoes.flatMap { $0.itens.map(\.nome) }) {
                correspondencias[nome] = try await taco.melhorCorrespondencia(nome)
            }
            return .plano(WebDietMapper.toDomain(dto) { correspondencias[$0] }, paginas: paginas)
        case .evolucao:
            let avaliacoes = WebDietParser.avaliacoes(texto).map(WebDietMapper.toDomain)
            return avaliacoes.isEmpty ? .desconhecido(paginas: paginas) : .avaliacoes(avaliacoes, paginas: paginas)
        case nil:
            return .desconhecido(paginas: paginas)
        }
    }
}
