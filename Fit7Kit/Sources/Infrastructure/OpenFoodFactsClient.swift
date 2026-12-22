import Core
import Foundation

/// Nutrientes por 100 g, como o Open Food Facts manda.
public struct OpenFoodFactsNutrientesDTO: Decodable, Sendable, Equatable {
    public let energyKcal100g: Double?
    public let proteins100g: Double?
    public let carbohydrates100g: Double?
    public let fat100g: Double?

    enum CodingKeys: String, CodingKey {
        case energyKcal100g = "energy-kcal_100g"
        case proteins100g = "proteins_100g"
        case carbohydrates100g = "carbohydrates_100g"
        case fat100g = "fat_100g"
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        energyKcal100g = c.numero(.energyKcal100g)
        proteins100g = c.numero(.proteins100g)
        carbohydrates100g = c.numero(.carbohydrates100g)
        fat100g = c.numero(.fat100g)
    }
}

/// Produto como o Open Food Facts devolve (só os campos pedidos em `fields`).
public struct OpenFoodFactsProdutoDTO: Decodable, Sendable, Equatable {
    public let code: String
    public let productName: String?
    public let productNamePt: String?
    public let brands: String?
    public let nutriments: OpenFoodFactsNutrientesDTO?
    /// Porção do rótulo em gramas; o OFF manda como número ou texto.
    public let servingQuantity: Double?

    enum CodingKeys: String, CodingKey {
        case code, brands, nutriments
        case productName = "product_name"
        case productNamePt = "product_name_pt"
        case servingQuantity = "serving_quantity"
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decode(String.self, forKey: .code)
        productName = try c.decodeIfPresent(String.self, forKey: .productName)
        productNamePt = try c.decodeIfPresent(String.self, forKey: .productNamePt)
        brands = try c.decodeIfPresent(String.self, forKey: .brands)
        nutriments = try c.decodeIfPresent(OpenFoodFactsNutrientesDTO.self, forKey: .nutriments)
        servingQuantity = c.numero(.servingQuantity)
    }
}

private extension KeyedDecodingContainer {
    /// O OFF às vezes manda número como texto ("8") ou vazio. Os dois viram Double ou nil.
    func numero(_ chave: Key) -> Double? {
        if let valor = try? decodeIfPresent(Double.self, forKey: chave) { return valor }
        if let texto = try? decodeIfPresent(String.self, forKey: chave) {
            return Double(texto.replacingOccurrences(of: ",", with: "."))
        }
        return nil
    }
}

public enum ErroDoOpenFoodFacts: Error, Equatable {
    case respostaInvalida(status: Int)
}

/// Cliente HTTP do Open Food Facts (sem chave; a API pede um User-Agent identificável).
public struct OpenFoodFactsClient: Sendable {
    private static let campos = "code,product_name,product_name_pt,brands,nutriments,serving_quantity"
    private let sessao: URLSession
    private let base: URL

    public init(sessao: URLSession = .shared, base: URL = URL(string: "https://world.openfoodfacts.org")!) {
        self.sessao = sessao
        self.base = base
    }

    public func produto(codigo: String) async throws -> OpenFoodFactsProdutoDTO? {
        var componentes = URLComponents(url: base.appending(path: "api/v2/product/\(codigo).json"), resolvingAgainstBaseURL: false)
        componentes?.queryItems = [URLQueryItem(name: "fields", value: Self.campos)]
        return try await Self.decodificarProduto(baixar(componentes?.url))
    }

    public func buscar(_ termo: String, limite: Int) async throws -> [OpenFoodFactsProdutoDTO] {
        var componentes = URLComponents(url: base.appending(path: "cgi/search.pl"), resolvingAgainstBaseURL: false)
        componentes?.queryItems = [
            URLQueryItem(name: "search_terms", value: termo),
            URLQueryItem(name: "search_simple", value: "1"),
            URLQueryItem(name: "json", value: "1"),
            URLQueryItem(name: "page_size", value: String(limite)),
            URLQueryItem(name: "countries_tags_en", value: "brazil"),
            URLQueryItem(name: "fields", value: Self.campos),
        ]
        return try await Self.decodificarBusca(baixar(componentes?.url))
    }

    /// `GET /api/v2/product/{codigo}.json` → produto, ou `nil` quando o código não existe (status 0).
    public static func decodificarProduto(_ dados: Data) throws -> OpenFoodFactsProdutoDTO? {
        struct Resposta: Decodable {
            let status: Int
            let product: OpenFoodFactsProdutoDTO?
        }
        let resposta = try JSONDecoder().decode(Resposta.self, from: dados)
        return resposta.status == 1 ? resposta.product : nil
    }

    /// `GET /cgi/search.pl?json=1` → produtos.
    public static func decodificarBusca(_ dados: Data) throws -> [OpenFoodFactsProdutoDTO] {
        struct Resposta: Decodable {
            let products: [OpenFoodFactsProdutoDTO]
        }
        return try JSONDecoder().decode(Resposta.self, from: dados).products
    }

    private func baixar(_ url: URL?) async throws -> Data {
        guard let url else { throw URLError(.badURL) }
        var pedido = URLRequest(url: url, timeoutInterval: 8)
        pedido.setValue("Fit7/0.1 (iOS; github.com/gustavosouto02/Fit7)", forHTTPHeaderField: "User-Agent")
        let (dados, resposta) = try await sessao.data(for: pedido)
        if let http = resposta as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode), http.statusCode != 404 {
            throw ErroDoOpenFoodFacts.respostaInvalida(status: http.statusCode)
        }
        return dados
    }
}
