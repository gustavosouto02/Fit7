import Foundation

/// O que a IA reconheceu num texto ou foto. Sem kcal: só alimento e gramas (regra 3).
public struct ItemSugerido: Sendable, Equatable {
    public let nome: String
    /// "grelhado", "frito"; `nil` quando não se aplica.
    public let preparo: String?
    public let gramas: Double
    /// 0 a 1. Abaixo de `ItemEmRevisao.confiancaMinima` o item chega marcado como estimado.
    public let confianca: Double

    public init(nome: String, preparo: String?, gramas: Double, confianca: Double) {
        self.nome = nome
        self.preparo = preparo
        self.gramas = gramas
        self.confianca = confianca
    }
}

/// Analisa texto ou foto pelo proxy. Implementado no `Data`; nunca grava nada.
public protocol AnalisadorDeRefeicao: Sendable {
    func analisar(texto: String) async throws -> [ItemSugerido]
    /// - Parameter foto: JPEG com até 1024 px no lado maior.
    func analisar(foto: Data, contexto: String?) async throws -> [ItemSugerido]
}

/// Nome escrito por alguém (IA, nutri) → alimento da base. Implementado sobre a TACO no `Data`.
public protocol CasadorDeAlimentos: Sendable {
    func melhorCorrespondencia(_ nome: String) async throws -> Alimento?
}

public enum ErroDeAnalise: Error, Sendable, Equatable {
    case semConexao
    /// Limite diário de análises do aparelho.
    case limiteDiario
    /// Sem App Attest (simulador ou aparelho antigo).
    case aparelhoNaoSuportado
    /// Todos os modelos sobrecarregados ou sem cota agora: vale tentar de novo em instantes.
    case iaOcupada
    case servidor
}

/// Um item na tela de revisão. Kcal e macros vêm sempre do alimento da base.
public struct ItemEmRevisao: Sendable, Equatable, Identifiable {
    /// Abaixo disso a sugestão da IA chega como estimada, mesmo casando com a TACO.
    public static let confiancaMinima = 0.6

    public let id: UUID
    /// Como a IA chamou ("Frango à milanesa"); a linha mostra isto.
    public let nomeSugerido: String
    /// `nil` = nenhum alimento da base casou: a pessoa precisa escolher antes de salvar.
    public var alimento: Alimento?
    public var gramas: Double
    public var estimado: Bool
    /// Medida escolhida na revisão; `nil` = só gramas.
    public var quantidade: Quantidade?

    public init(id: UUID = UUID(), nomeSugerido: String, alimento: Alimento?, gramas: Double, estimado: Bool) {
        self.id = id
        self.nomeSugerido = nomeSugerido
        self.alimento = alimento
        self.gramas = gramas
        self.estimado = estimado
    }

    public var nutrientes: Nutrientes {
        alimento?.porCemGramas.paraGramas(gramas) ?? .zero
    }

    /// A pessoa escolheu o alimento certo na busca: deixa de ser estimado.
    public mutating func trocar(por alimento: Alimento) {
        self.alimento = alimento
        estimado = false
        quantidade = nil
    }

    public mutating func mudar(para quantidade: Quantidade) {
        gramas = quantidade.gramas
        self.quantidade = quantidade.medida == nil ? nil : quantidade
    }
}

/// Texto ou foto → itens para revisar, casados com a TACO. Não grava: quem grava é `RegistrarRevisao`.
public struct AnalisarRefeicao: Sendable {
    private let analisador: any AnalisadorDeRefeicao
    private let casador: any CasadorDeAlimentos

    public init(analisador: any AnalisadorDeRefeicao, casador: any CasadorDeAlimentos) {
        self.analisador = analisador
        self.casador = casador
    }

    public func callAsFunction(texto: String) async throws -> [ItemEmRevisao] {
        try await revisar(analisador.analisar(texto: texto))
    }

    public func callAsFunction(foto: Data, contexto: String?) async throws -> [ItemEmRevisao] {
        try await revisar(analisador.analisar(foto: foto, contexto: contexto))
    }

    func revisar(_ sugestoes: [ItemSugerido]) async -> [ItemEmRevisao] {
        var itens: [ItemEmRevisao] = []
        for sugestao in sugestoes where sugestao.gramas > 0 {
            let alimento = await casar(sugestao)
            itens.append(ItemEmRevisao(
                nomeSugerido: sugestao.nome,
                alimento: alimento,
                gramas: sugestao.gramas.rounded(),
                estimado: alimento == nil || sugestao.confianca < ItemEmRevisao.confiancaMinima
            ))
        }
        return itens
    }

    /// Primeiro com o preparo ("frango grelhado"), que diferencia na TACO; depois só o nome.
    private func casar(_ sugestao: ItemSugerido) async -> Alimento? {
        if let comPreparo = nomeComPreparo(sugestao), let alimento = try? await casador.melhorCorrespondencia(comPreparo) {
            return alimento
        }
        return try? await casador.melhorCorrespondencia(sugestao.nome)
    }

    private func nomeComPreparo(_ sugestao: ItemSugerido) -> String? {
        guard let preparo = sugestao.preparo, !sugestao.nome.localizedCaseInsensitiveContains(preparo) else { return nil }
        return "\(sugestao.nome) \(preparo)"
    }
}

/// Grava os itens que a pessoa confirmou na revisão.
public struct RegistrarRevisao: Sendable {
    private let registros: any RegistroRepository
    private let relogio: any Relogio

    public init(registros: any RegistroRepository, relogio: any Relogio = RelogioDoSistema()) {
        self.registros = registros
        self.relogio = relogio
    }

    /// Só itens com alimento da base: kcal nunca vem da IA.
    public func callAsFunction(_ itens: [ItemEmRevisao], refeicao: Refeicao, dia: Date) async throws {
        let data = Horario.combinar(dia: dia, horaDe: relogio.agora)
        let registrados = itens.compactMap { item -> ItemRegistrado? in
            guard let alimento = item.alimento, item.gramas > 0 else { return nil }
            var registrado = ItemRegistrado(
                alimento: alimento, gramas: item.gramas, refeicao: refeicao, data: data, quantidade: item.quantidade
            )
            registrado.estimado = item.estimado
            return registrado
        }
        guard !registrados.isEmpty else { return }
        try await registros.salvar(registrados)
    }
}

/// Registro contra o preset do plano da nutri para a mesma refeição.
public struct ComparacaoComPlano: Sendable, Equatable {
    /// `registro − plano`.
    public let diferenca: Nutrientes
    /// Alimentos do registro que o plano não tem, e do plano que o registro não tem.
    public let extras: [String]
    public let faltantes: [String]
    /// "Mesmas kcal do plano · −16 g de proteína"
    public let mensagem: String
}

public struct CompararComPlano: Sendable {
    /// Até 5% de diferença de kcal conta como "mesmas kcal".
    static let toleranciaDeKcal = 0.05
    /// Diferença de macro que vale mencionar.
    static let macroRelevante = 10.0

    public init() {}

    public func callAsFunction(_ itens: [ItemEmRevisao], com plano: Preset) -> ComparacaoComPlano {
        let registro = itens.reduce(Nutrientes.zero) { $0 + $1.nutrientes }
        let doPlano = plano.total
        let diferenca = Nutrientes(
            kcal: registro.kcal - doPlano.kcal,
            proteina: registro.proteina - doPlano.proteina,
            carboidrato: registro.carboidrato - doPlano.carboidrato,
            gordura: registro.gordura - doPlano.gordura
        )
        let idsDoRegistro = Set(itens.compactMap(\.alimento?.id))
        let idsDoPlano = Set(plano.itens.compactMap(\.alimentoID))
        return ComparacaoComPlano(
            diferenca: diferenca,
            extras: itens.filter { $0.alimento.map { !idsDoPlano.contains($0.id) } ?? true }.map(\.nomeSugerido),
            faltantes: plano.itens.filter { $0.alimentoID.map { !idsDoRegistro.contains($0) } ?? true }.map(\.nome),
            mensagem: Self.mensagem(diferenca, kcalDoPlano: doPlano.kcal)
        )
    }

    static func mensagem(_ diferenca: Nutrientes, kcalDoPlano: Double) -> String {
        let kcal: String
        if kcalDoPlano > 0, abs(diferenca.kcal) / kcalDoPlano <= toleranciaDeKcal {
            kcal = "Mesmas kcal do plano"
        } else {
            let valor = Int(abs(diferenca.kcal).rounded()).formatted(.number.locale(Locale(identifier: "pt_BR")))
            kcal = "\(valor) kcal \(diferenca.kcal > 0 ? "acima" : "abaixo") do plano"
        }
        // O macro que mais se afastou; empate fica com a ordem P, C, G.
        // Compara em gramas inteiras, como a tela mostra; `max(by:)` fica com o primeiro em caso de empate.
        let macros = [("proteína", diferenca.proteina), ("carboidrato", diferenca.carboidrato), ("gordura", diferenca.gordura)]
            .map { (nome: $0.0, gramas: Int($0.1.rounded())) }
        guard let maior = macros.max(by: { abs($0.gramas) < abs($1.gramas) }),
              Double(abs(maior.gramas)) >= macroRelevante
        else { return kcal }
        return "\(kcal) · \(maior.gramas < 0 ? "\u{2212}" : "+")\(abs(maior.gramas)) g de \(maior.nome)"
    }
}
