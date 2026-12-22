import Foundation

/// Nutrientes de uma quantidade de alimento. Na TACO, sempre por 100 g.
public struct Nutrientes: Sendable, Equatable, Hashable {
    public var kcal: Double
    public var proteina: Double
    public var carboidrato: Double
    public var gordura: Double

    public init(kcal: Double, proteina: Double, carboidrato: Double, gordura: Double) {
        self.kcal = kcal
        self.proteina = proteina
        self.carboidrato = carboidrato
        self.gordura = gordura
    }

    public static let zero = Nutrientes(kcal: 0, proteina: 0, carboidrato: 0, gordura: 0)

    /// Converte valores por 100 g para a quantidade informada.
    public func paraGramas(_ gramas: Double) -> Nutrientes {
        let fator = gramas / 100
        return Nutrientes(kcal: kcal * fator, proteina: proteina * fator, carboidrato: carboidrato * fator, gordura: gordura * fator)
    }

    public static func + (lhs: Nutrientes, rhs: Nutrientes) -> Nutrientes {
        Nutrientes(
            kcal: lhs.kcal + rhs.kcal,
            proteina: lhs.proteina + rhs.proteina,
            carboidrato: lhs.carboidrato + rhs.carboidrato,
            gordura: lhs.gordura + rhs.gordura
        )
    }
}

/// Alimento de uma base de composição: a TACO ou um produto do Open Food Facts.
public struct Alimento: Sendable, Equatable, Hashable, Identifiable {
    public enum Fonte: String, Sendable, Hashable {
        case taco, produto
    }

    /// Único entre as fontes: "taco:410", "off:7891000100103".
    public let id: String
    public let fonte: Fonte
    public let nome: String
    /// Categoria da TACO ou marca do produto.
    public let detalhe: String
    public let porCemGramas: Nutrientes
    /// Porção do rótulo (produtos do Open Food Facts); vira uma opção na tela de quantidade.
    public let porcao: Medida?

    public init(id: String, fonte: Fonte, nome: String, detalhe: String, porCemGramas: Nutrientes, porcao: Medida? = nil) {
        self.id = id
        self.fonte = fonte
        self.nome = nome
        self.detalhe = detalhe
        self.porCemGramas = porCemGramas
        self.porcao = porcao
    }
}

public enum Refeicao: String, Sendable, CaseIterable, Hashable {
    case cafeDaManha, almoco, lanche, jantar

    public var titulo: String {
        switch self {
        case .cafeDaManha: "Café da manhã"
        case .almoco: "Almoço"
        case .lanche: "Lanche"
        case .jantar: "Jantar"
        }
    }

    /// Refeição provável para o horário, usada quando o usuário não escolhe.
    public static func sugerida(para data: Date, calendario: Calendar = .current) -> Refeicao {
        switch calendario.component(.hour, from: data) {
        case 4 ..< 11: .cafeDaManha
        case 11 ..< 15: .almoco
        case 15 ..< 18: .lanche
        default: .jantar
        }
    }
}

/// Um alimento registrado no diário. Kcal e macros já calculados para as gramas.
public struct ItemRegistrado: Sendable, Equatable, Identifiable {
    public let id: UUID
    public var data: Date
    public var refeicao: Refeicao
    public var nome: String
    /// Id do alimento na base (`Alimento.id`). `nil` quando o item foi estimado.
    public var alimentoID: String?
    public var gramas: Double
    public var nutrientes: Nutrientes
    /// `true` quando não houve correspondência confiável na base.
    public var estimado: Bool
    /// Como a pessoa contou ("1½ × Colher de arroz cheia"); `nil` = só gramas. As gramas continuam valendo.
    public var quantidade: Quantidade?

    public init(
        id: UUID = UUID(),
        data: Date,
        refeicao: Refeicao,
        nome: String,
        alimentoID: String?,
        gramas: Double,
        nutrientes: Nutrientes,
        estimado: Bool = false,
        quantidade: Quantidade? = nil
    ) {
        self.id = id
        self.data = data
        self.refeicao = refeicao
        self.nome = nome
        self.alimentoID = alimentoID
        self.gramas = gramas
        self.nutrientes = nutrientes
        self.estimado = estimado
        self.quantidade = quantidade
    }

    /// Item a partir de um alimento da base: os nutrientes vêm sempre dela.
    public init(
        id: UUID = UUID(),
        alimento: Alimento,
        gramas: Double,
        refeicao: Refeicao,
        data: Date,
        quantidade: Quantidade? = nil
    ) {
        self.init(
            id: id,
            data: data,
            refeicao: refeicao,
            nome: alimento.nome,
            alimentoID: alimento.id,
            gramas: gramas,
            nutrientes: alimento.porCemGramas.paraGramas(gramas),
            quantidade: quantidade
        )
    }

    /// Nova quantidade do mesmo alimento: nutrientes proporcionais às gramas novas.
    public func comQuantidade(_ nova: Quantidade) -> ItemRegistrado {
        var item = self
        let fator = gramas > 0 ? nova.gramas / gramas : 0
        item.nutrientes = Nutrientes(
            kcal: nutrientes.kcal * fator,
            proteina: nutrientes.proteina * fator,
            carboidrato: nutrientes.carboidrato * fator,
            gordura: nutrientes.gordura * fator
        )
        item.gramas = nova.gramas
        item.quantidade = nova.medida == nil ? nil : nova
        return item
    }
}
