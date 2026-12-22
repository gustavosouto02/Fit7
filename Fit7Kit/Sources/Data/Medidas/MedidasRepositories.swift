import Domain
import Foundation

/// `medidas.json`: medidas caseiras do IBGE (POF 2008-2009) por alimento da TACO.
/// Gerado por `scripts/gerar_medidas.py`.
struct MedidasDTO: Decodable, Sendable {
    struct Item: Decodable, Sendable {
        let nome: String
        let gramas: Double
    }

    let fonte: String
    let medidas: [String: [Item]]
}

/// Medidas embarcadas, lidas uma vez na primeira consulta.
public actor MedidasIBGERepository: MedidaRepository {
    private var cache: [String: [Medida]]?
    private let url: URL?

    /// O arquivo embarcado no bundle do `Data`.
    static var arquivo: URL? { Bundle.module.url(forResource: "medidas", withExtension: "json") }

    public init() {
        url = Self.arquivo
    }

    public func medidas(de alimentoID: String) async -> [Medida] {
        carregar()[alimentoID] ?? []
    }

    private func carregar() -> [String: [Medida]] {
        if let cache { return cache }
        let lidas: [String: [Medida]] = if let url, let dados = try? Foundation.Data(contentsOf: url), let dto = try? JSONDecoder().decode(
            MedidasDTO.self,
            from: dados
        ) {
            dto.medidas.mapValues { itens in itens.map { Medida(nome: $0.nome, gramas: $0.gramas, origem: .ibge) } }
        } else {
            [:]
        }
        cache = lidas
        return lidas
    }
}

/// Última medida por alimento no `UserDefaults` (preferência de uso, não dado de saúde).
public struct PreferenciaDeMedidaNoUserDefaults: PreferenciaDeMedida {
    private static let chave = "fit7.medidas.ultima"

    public init() {}

    public func ultima(de alimentoID: String) async -> String? {
        (UserDefaults.standard.dictionary(forKey: Self.chave) as? [String: String])?[alimentoID]
    }

    public func lembrar(_ nomeDaMedida: String?, de alimentoID: String) async {
        var todas = (UserDefaults.standard.dictionary(forKey: Self.chave) as? [String: String]) ?? [:]
        todas[alimentoID] = nomeDaMedida
        UserDefaults.standard.set(todas, forKey: Self.chave)
    }
}

/// Para testes e previews.
public actor PreferenciaDeMedidaEmMemoria: PreferenciaDeMedida {
    private var ultimas: [String: String] = [:]

    public init() {}

    public func ultima(de alimentoID: String) async -> String? { ultimas[alimentoID] }

    public func lembrar(_ nomeDaMedida: String?, de alimentoID: String) async {
        ultimas[alimentoID] = nomeDaMedida
    }
}

/// Quantidade com medida ↔ colunas soltas do SwiftData e do JSON dos presets.
enum QuantidadeMapper {
    static func toDomain(numero: Double?, nome: String?, gramas: Double?, origem: String?) -> Quantidade? {
        guard let numero, let nome, let gramas, gramas > 0 else { return nil }
        return Quantidade(
            numero: numero,
            medida: Medida(nome: nome, gramas: gramas, origem: Medida.Origem(rawValue: origem ?? "") ?? .ibge)
        )
    }
}
