import Foundation

/// Medida caseira de um alimento: "Colher de arroz cheia" = 45 g. O app sempre grava em gramas;
/// a medida só diz como a pessoa contou.
public struct Medida: Sendable, Equatable, Hashable {
    public enum Origem: String, Sendable, Hashable {
        /// Tabela de medidas referidas do IBGE (POF 2008-2009), casada com a TACO.
        case ibge
        /// Medida que a nutri escreveu no plano.
        case plano
        /// Porção do rótulo (Open Food Facts).
        case rotulo
    }

    public let nome: String
    public let gramas: Double
    public let origem: Origem

    public init(nome: String, gramas: Double, origem: Origem) {
        self.nome = nome
        self.gramas = gramas
        self.origem = origem
    }
}

/// Quanto a pessoa comeu: um número numa medida, ou só gramas quando `medida` é `nil`.
public struct Quantidade: Sendable, Equatable {
    public var numero: Double
    public var medida: Medida?

    public init(numero: Double, medida: Medida?) {
        self.numero = numero
        self.medida = medida
    }

    public static func gramas(_ gramas: Double) -> Quantidade {
        Quantidade(numero: gramas, medida: nil)
    }

    public var gramas: Double {
        medida.map { numero * $0.gramas } ?? numero
    }

    /// Passo do stepper: meia medida, ou 10 g.
    public var passo: Double { medida == nil ? 10 : 0.5 }

    public func somando(passos: Int) -> Quantidade {
        var nova = self
        nova.numero = max(passo, numero + Double(passos) * passo)
        return nova
    }
}

/// Medidas da base para um alimento (hoje: a tabela do IBGE para a TACO).
public protocol MedidaRepository: Sendable {
    func medidas(de alimentoID: String) async -> [Medida]
}

/// Última medida usada em cada alimento, para já vir marcada da próxima vez.
public protocol PreferenciaDeMedida: Sendable {
    func ultima(de alimentoID: String) async -> String?
    func lembrar(_ nomeDaMedida: String?, de alimentoID: String) async
}

/// As opções da tela de quantidade e o que já vem escolhido.
public struct OpcoesDeQuantidade: Sendable, Equatable {
    /// Sem "Gramas": a tela sempre mostra Gramas primeiro.
    public let medidas: [Medida]
    public let inicial: Quantidade

    public init(medidas: [Medida], inicial: Quantidade) {
        self.medidas = medidas
        self.inicial = inicial
    }
}

public struct ObterMedidas: Sendable {
    private let base: any MedidaRepository
    private let preferencia: any PreferenciaDeMedida

    public init(base: any MedidaRepository, preferencia: any PreferenciaDeMedida) {
        self.base = base
        self.preferencia = preferencia
    }

    /// - Parameters:
    ///   - extras: medida do plano e porção do rótulo, quando houver.
    ///   - atual: quantidade de um item que já existe (editar). Sem ela, vale a última medida usada
    ///     no alimento (1 unidade dela) ou 100 g.
    public func callAsFunction(alimentoID: String?, extras: [Medida] = [], atual: Quantidade? = nil) async -> OpcoesDeQuantidade {
        let daBase = if let alimentoID { await base.medidas(de: alimentoID) } else { [Medida]() }
        // Plano e rótulo primeiro: são as medidas desta pessoa e deste produto.
        var medidas: [Medida] = []
        for medida in extras + daBase where medida.gramas > 0 && !medidas.contains(where: { $0.nome == medida.nome }) {
            medidas.append(medida)
        }
        if let atual {
            return OpcoesDeQuantidade(medidas: medidas, inicial: atual)
        }
        if let alimentoID, let nome = await preferencia.ultima(de: alimentoID), let medida = medidas.first(where: { $0.nome == nome }) {
            return OpcoesDeQuantidade(medidas: medidas, inicial: Quantidade(numero: 1, medida: medida))
        }
        return OpcoesDeQuantidade(medidas: medidas, inicial: .gramas(100))
    }

    /// Guarda a medida escolhida (ou "gramas", com `nil`) para a próxima vez.
    public func lembrar(_ quantidade: Quantidade, de alimentoID: String?) async {
        guard let alimentoID else { return }
        await preferencia.lembrar(quantidade.medida?.nome, de: alimentoID)
    }
}
