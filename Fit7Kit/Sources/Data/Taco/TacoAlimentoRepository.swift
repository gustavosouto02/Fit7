import Domain
import Foundation

/// Formato de `Resources/taco.json` (gerado a partir da TACO 4ª ed., NEPA-UNICAMP).
struct TacoArquivoDTO: Decodable, Sendable {
    struct AlimentoDTO: Decodable, Sendable {
        let id: Int
        let nome: String
        let categoria: String
        let kcal: Double?
        let proteina: Double?
        let carboidrato: Double?
        let lipidios: Double?
        let fibra: Double?
    }

    let fonte: String
    let alimentos: [AlimentoDTO]
}

enum TacoMapper {
    /// Sem kcal na tabela → fora da base (kcal sempre vem da TACO, nunca é inventada).
    static func toDomain(_ dto: TacoArquivoDTO.AlimentoDTO) -> Alimento? {
        guard let kcal = dto.kcal else { return nil }
        return Alimento(
            id: "taco:\(dto.id)",
            fonte: .taco,
            nome: dto.nome,
            detalhe: dto.categoria,
            porCemGramas: Nutrientes(
                kcal: kcal,
                proteina: dto.proteina ?? 0,
                carboidrato: dto.carboidrato ?? 0,
                gordura: dto.lipidios ?? 0
            )
        )
    }
}

enum TextoDeBusca {
    /// "Feijão, Carioca" → "feijao carioca".
    static func normalizar(_ texto: String) -> String {
        texto
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "pt_BR"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

public enum ErroDaTaco: Error, Equatable {
    case arquivoAusente
}

/// TACO embarcada. Carrega o JSON no primeiro uso e busca em memória, sem acento.
public actor TacoAlimentoRepository: AlimentoRepository {
    private struct Entrada: Sendable {
        let alimento: Alimento
        let chave: String
        let palavras: [String]
    }

    private var indice: [Entrada]?
    private var porID: [String: Alimento] = [:]
    private let url: URL?

    public init() {
        url = Bundle.module.url(forResource: "taco", withExtension: "json")
    }

    /// Carrega agora, para não pagar o custo na primeira busca.
    public func preparar() throws {
        _ = try carregar()
    }

    public func buscar(_ termo: String, limite: Int = 30) throws -> [Alimento] {
        let consulta = TextoDeBusca.normalizar(termo).split(separator: " ").map(String.init)
        guard !consulta.isEmpty else { return [] }
        let entradas = try carregar()

        let encontrados = entradas.filter { entrada in
            consulta.allSatisfy { termo in entrada.palavras.contains { $0.hasPrefix(termo) } }
        }
        let ordenados = encontrados.sorted { a, b in
            let pa = Self.pontuar(a, consulta: consulta)
            let pb = Self.pontuar(b, consulta: consulta)
            if pa != pb { return pa > pb }
            return a.chave.count < b.chave.count
        }
        return ordenados.prefix(limite).map(\.alimento)
    }

    public func alimento(id: Alimento.ID) throws -> Alimento? {
        _ = try carregar()
        return porID[id]
    }

    private func carregar() throws -> [Entrada] {
        if let indice { return indice }
        guard let url else { throw ErroDaTaco.arquivoAusente }
        let arquivo = try JSONDecoder().decode(TacoArquivoDTO.self, from: Foundation.Data(contentsOf: url))
        let alimentos = arquivo.alimentos.compactMap(TacoMapper.toDomain)
        let entradas = alimentos.map { alimento in
            let chave = TextoDeBusca.normalizar(alimento.nome)
            return Entrada(alimento: alimento, chave: chave, palavras: chave.split(separator: " ").map(String.init))
        }
        indice = entradas
        porID = Dictionary(uniqueKeysWithValues: alimentos.map { ($0.id, $0) })
        return entradas
    }

    /// Mais pontos quando o nome começa pela primeira palavra buscada.
    private static func pontuar(_ entrada: Entrada, consulta: [String]) -> Int {
        guard let primeira = consulta.first else { return 0 }
        return entrada.palavras.first?.hasPrefix(primeira) == true ? 1 : 0
    }
}
