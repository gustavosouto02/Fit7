import Foundation

/// Plano alimentar como o WebDiet imprime (antes de casar com a TACO).
struct PlanoWebDietDTO: Equatable {
    struct Troca: Equatable {
        let nome: String
        let medida: String
        let gramas: Double?
    }

    struct Item: Equatable {
        let nome: String
        let medida: String
        let gramas: Double
        var trocas: [Troca] = []
    }

    struct Refeicao: Equatable {
        let nome: String
        let horario: String?
        var itens: [Item] = []
        /// kcal da refeição segundo o "Relatório de nutrientes".
        var kcalDoRelatorio: Double?
    }

    struct Totais: Equatable {
        let kcal: Double
        let proteina: Double
        let carboidrato: Double
        let gordura: Double
    }

    var refeicoes: [Refeicao]
    var totais: Totais?
}

/// Uma coluna da tabela "Gráfico de evolução da composição corporal".
struct AvaliacaoWebDietDTO: Equatable {
    let data: Date
    let pesoKg: Double?
    let gorduraPercentual: Double?
    let massaGordaKg: Double?
    let massaMagraKg: Double?
    let cinturaCm: Double?
}

enum TipoDeDocumentoWebDiet: Equatable {
    case plano, evolucao
}

/// Lê o texto dos PDFs do WebDiet (paciente.me). Funciona com uma linha por célula (PDFKit em ordem de leitura)
/// e com "nome   medida" na mesma linha. Puro: sem PDF, sem banco, sem rede.
enum WebDietParser {
    static func tipo(_ texto: String) -> TipoDeDocumentoWebDiet? {
        let normalizado = texto.lowercased()
        if normalizado.contains("evolução da composição corporal") || normalizado.contains("peso atual (kg)") {
            return .evolucao
        }
        if normalizado.contains("planejamento alimentar") || normalizado.contains("opções de substituição") {
            return .plano
        }
        return nil
    }

    // MARK: - Plano

    static func plano(_ texto: String) -> PlanoWebDietDTO? {
        let todas = linhas(texto)
        let corte = todas.firstIndex { $0.hasPrefix("Relatório de nutrientes") } ?? todas.endIndex
        let corpo = Array(todas[..<corte]).filter { !ehCabecalhoOuRodape($0) }
        let relatorio = Array(todas[corte...])

        var refeicoes: [PlanoWebDietDTO.Refeicao] = []
        var nomePendente: String?
        var indice = 0
        while indice < corpo.count {
            let linha = corpo[indice]
            if linha.hasPrefix("•"), let alvo = alvoDaSubstituicao(linha) {
                var partes: [String] = []
                indice += 1
                while indice < corpo.count, !corpo[indice].hasPrefix("•"), !ehCabecalhoDeRefeicao(corpo, indice) {
                    partes.append(corpo[indice])
                    indice += 1
                }
                let trocas = partes.joined(separator: " ").components(separatedBy: " - ou - ").compactMap(troca)
                if !refeicoes.isEmpty { anexar(trocas, a: alvo, em: &refeicoes[refeicoes.count - 1]) }
                continue
            }
            if ehCabecalhoDeRefeicao(corpo, indice) {
                let (horario, nome) = separarHorario(linha)
                refeicoes.append(.init(nome: nome, horario: horario))
                nomePendente = nil
            } else if !refeicoes.isEmpty {
                lerAlimento(linha, em: &refeicoes[refeicoes.count - 1], nomePendente: &nomePendente)
            }
            indice += 1
        }
        guard !refeicoes.isEmpty, refeicoes.contains(where: { !$0.itens.isEmpty }) else { return nil }

        let (porRefeicao, totais) = lerRelatorio(relatorio)
        if porRefeicao.count == refeicoes.count {
            for (posicao, kcal) in porRefeicao.enumerated() {
                refeicoes[posicao].kcalDoRelatorio = kcal
            }
        }
        return PlanoWebDietDTO(refeicoes: refeicoes, totais: totais)
    }

    /// Linha de alimento: nome (a medida vem na linha seguinte), medida do nome pendente, ou os dois juntos.
    private static func lerAlimento(_ linha: String, em refeicao: inout PlanoWebDietDTO.Refeicao, nomePendente: inout String?) {
        if let quantidade = Quantidade(linha), let nome = nomePendente {
            refeicao.itens.append(.init(nome: nome, medida: quantidade.medida, gramas: quantidade.gramas))
            nomePendente = nil
        } else if let (nome, quantidade) = Quantidade.naMesmaLinha(linha) {
            refeicao.itens.append(.init(nome: nome, medida: quantidade.medida, gramas: quantidade.gramas))
            nomePendente = nil
        } else {
            // Nome que quebrou em duas linhas continua o anterior.
            nomePendente = nomePendente.map { "\($0) \(linha)" } ?? linha
        }
    }

    /// Medida caseira + gramas: "2 Colher(es) de arroz cheia(s) (90g)", "1 Xícara(s) chá (200ml)", "170g".
    struct Quantidade: Equatable {
        let medida: String
        let gramas: Double

        /// O NSRegularExpression é imutável e seguro entre threads.
        private nonisolated(unsafe) static let padrao = try? NSRegularExpression(
            pattern: #"^(\d+(?:[.,]\d+)?)\s*(?:(.*?)\s*\((\d+(?:[.,]\d+)?)\s*(?:g|ml)\)|(?:g|ml))$"#,
            options: [.caseInsensitive]
        )

        init?(_ texto: String) {
            let linha = texto.trimmingCharacters(in: .whitespaces)
            guard let padrao = Self.padrao,
                  let achado = padrao.firstMatch(in: linha, range: NSRange(linha.startIndex..., in: linha))
            else { return nil }
            let grupo = { (indice: Int) -> String? in
                Range(achado.range(at: indice), in: linha).map { String(linha[$0]) }
            }
            // Medida com dígito no meio ("2 Fatia(s) 3 ...") é texto, não quantidade.
            if let meio = grupo(2), meio.contains(where: \.isNumber) { return nil }
            guard let numero = grupo(3) ?? grupo(1), let gramas = numeroBR(numero) else { return nil }
            medida = grupo(3) == nil ? linha : linha.replacingOccurrences(
                of: #"\s*\(\d+(?:[.,]\d+)?\s*(?:g|ml)\)$"#,
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
            self.gramas = gramas
        }

        /// "Café coado (suave) 1 Xícara(s) chá (200ml)" → nome e quantidade.
        static func naMesmaLinha(_ linha: String) -> (String, Quantidade)? {
            var inicio = linha.startIndex
            while let espaco = linha[inicio...].firstIndex(of: " ") {
                let resto = linha[linha.index(after: espaco)...]
                if resto.first?.isNumber == true, let quantidade = Quantidade(String(resto)) {
                    let nome = linha[..<espaco].trimmingCharacters(in: .whitespaces)
                    if !nome.isEmpty { return (nome, quantidade) }
                }
                inicio = linha.index(after: espaco)
            }
            return nil
        }
    }

    private static let palavrasDeRefeicao = [
        "café", "desjejum", "colação", "almoço", "lanche", "ceia", "jantar", "pré-treino", "pós-treino", "refeição",
    ]

    /// Cabeçalho de refeição: começa por uma palavra de refeição e é seguido por um alimento (nome + quantidade).
    private static func ehCabecalhoDeRefeicao(_ linhas: [String], _ indice: Int) -> Bool {
        let (_, nome) = separarHorario(linhas[indice])
        let minusculo = nome.lowercased()
        guard palavrasDeRefeicao.contains(where: { minusculo.hasPrefix($0) }), Quantidade(linhas[indice]) == nil,
              Quantidade.naMesmaLinha(linhas[indice]) == nil, indice + 1 < linhas.count else { return false }
        let proxima = linhas[indice + 1]
        if Quantidade.naMesmaLinha(proxima) != nil { return true }
        return Quantidade(proxima) == nil && indice + 2 < linhas.count && Quantidade(linhas[indice + 2]) != nil
    }

    /// "17:00 - Ceia/lanche" → ("17:00", "Ceia/lanche").
    private static func separarHorario(_ linha: String) -> (String?, String) {
        let padrao = #"^(\d{1,2}:\d{2})\s*-\s*(.+)$"#
        guard let faixa = linha.range(of: padrao, options: .regularExpression) else { return (nil, linha) }
        let partes = linha[faixa].components(separatedBy: " - ")
        guard partes.count >= 2 else { return (nil, linha) }
        return (
            partes[0].trimmingCharacters(in: .whitespaces),
            partes.dropFirst().joined(separator: " - ").trimmingCharacters(in: .whitespaces)
        )
    }

    private static func alvoDaSubstituicao(_ linha: String) -> String? {
        guard let para = linha.range(of: "substituição para ", options: .caseInsensitive) else { return nil }
        var alvo = String(linha[para.upperBound...]).trimmingCharacters(in: .whitespaces)
        if alvo.hasSuffix(":") { alvo.removeLast() }
        return alvo
    }

    /// "Pão de forma - marca x - 2 Fatia(s) (50g)" → nome "Pão de forma - marca x", medida "2 Fatia(s)", 50 g.
    private static func troca(_ texto: String) -> PlanoWebDietDTO.Troca? {
        let limpo = texto.trimmingCharacters(in: .whitespaces)
        guard let separador = limpo.range(of: " - ", options: .backwards) else { return nil }
        let nome = limpo[..<separador.lowerBound].trimmingCharacters(in: .whitespaces)
        let medida = limpo[separador.upperBound...].trimmingCharacters(in: .whitespaces)
        guard !nome.isEmpty else { return nil }
        let quantidade = Quantidade(medida)
        return .init(nome: nome, medida: quantidade?.medida ?? medida, gramas: quantidade?.gramas)
    }

    private static func anexar(_ trocas: [PlanoWebDietDTO.Troca], a alvo: String, em refeicao: inout PlanoWebDietDTO.Refeicao) {
        let chave = TextoDeBusca.normalizar(alvo)
        let posicao = refeicao.itens.lastIndex { TextoDeBusca.normalizar($0.nome) == chave } ?? refeicao.itens.indices.last
        if let posicao { refeicao.itens[posicao].trocas += trocas }
    }

    /// "Relatório de nutrientes": kcal de cada refeição, na ordem, e a linha "Total das refeições".
    private static func lerRelatorio(_ linhas: [String]) -> ([Double], PlanoWebDietDTO.Totais?) {
        let texto = linhas.joined(separator: "\n")
        let semTotal = texto.components(separatedBy: "Total das refeições")
        let porRefeicao = numeros(#"(\d+(?:[.,]\d+)?)\s*Kcal"#, em: semTotal.first ?? "")
        guard semTotal.count > 1 else { return (porRefeicao, nil) }
        let depois = semTotal[1]
        let gramas = numeros(#"(\d+(?:[.,]\d+)?)\s*g\b"#, em: depois)
        guard gramas.count >= 3, let kcal = numeros(#"(\d+(?:[.,]\d+)?)\s*Kcal"#, em: depois).first else {
            return (porRefeicao, nil)
        }
        // Ordem das colunas no WebDiet: Proteínas, Lipídeos, Carboidratos, Calorias.
        return (porRefeicao, .init(kcal: kcal, proteina: gramas[0], carboidrato: gramas[2], gordura: gramas[1]))
    }

    // MARK: - Evolução

    private static var rotulos: [(chave: WritableKeyPath<ColunaDeAvaliacao, Double?>, prefixo: String)] {
        [
            (\.peso, "Peso atual"),
            (\.gordura, "Percentual de Gordura"),
            (\.massaGorda, "Massa de gordura"),
            (\.massaMagra, "Massa livre de gordura"),
            (\.cintura, "Circunferência da Cintura"),
        ]
    }

    private struct ColunaDeAvaliacao {
        var peso: Double?
        var gordura: Double?
        var massaGorda: Double?
        var massaMagra: Double?
        var cintura: Double?
    }

    static func avaliacoes(_ texto: String) -> [AvaliacaoWebDietDTO] {
        let todas = linhas(texto).filter { !ehCabecalhoOuRodape($0) }
        guard let inicio = todas.firstIndex(where: { $0.hasPrefix("Parâmetro") }) else { return [] }

        var datas: [Date] = []
        for linha in todas[inicio...].dropFirst() {
            let achadas = numerosDeData(linha)
            if achadas.isEmpty, linha != "-" { break }
            datas += achadas
        }
        guard !datas.isEmpty else { return [] }

        var colunas = Array(repeating: ColunaDeAvaliacao(), count: datas.count)
        for rotulo in rotulos {
            guard let posicao = todas.firstIndex(where: { $0.hasPrefix(rotulo.prefixo) }) else { continue }
            let valores = valoresDaLinha(todas, aPartirDe: posicao, quantidade: datas.count)
            for (coluna, valor) in valores.enumerated() where coluna < colunas.count {
                colunas[coluna][keyPath: rotulo.chave] = valor
            }
        }
        return zip(datas, colunas).map { data, coluna in
            AvaliacaoWebDietDTO(
                data: data,
                pesoKg: coluna.peso,
                gorduraPercentual: coluna.gordura,
                massaGordaKg: coluna.massaGorda,
                massaMagraKg: coluna.massaMagra,
                cinturaCm: coluna.cintura
            )
        }
    }

    /// Valores de uma linha da tabela: o resto da linha do rótulo e as linhas seguintes.
    /// "86.6 ↓ (-2.6)" vale 86.6; "-" é coluna vazia.
    private static func valoresDaLinha(_ linhas: [String], aPartirDe posicao: Int, quantidade: Int) -> [Double?] {
        let rotulo = linhas[posicao]
        let resto = rotulo.range(of: ")", options: .backwards).map { String(rotulo[$0.upperBound...]) } ?? ""
        var texto = ([resto] + linhas[(posicao + 1)...].prefix(quantidade * 2 + 2)).joined(separator: " ")
        texto = texto.replacingOccurrences(of: #"\([+-]?\d+(?:[.,]\d+)?\)"#, with: " ", options: .regularExpression)
        texto = texto.replacingOccurrences(of: "↓", with: " ").replacingOccurrences(of: "↑", with: " ")
        var valores: [Double?] = []
        for token in texto.split(whereSeparator: \.isWhitespace) {
            if token == "-" {
                valores.append(nil)
            } else if let numero = numeroBR(String(token)) {
                valores.append(numero)
            } else {
                break
            }
            if valores.count == quantidade { break }
        }
        return valores
    }

    // MARK: - Texto

    /// Linhas sem vazias, com ligaduras tipográficas desfeitas ("ﬂocos" → "flocos").
    static func linhas(_ texto: String) -> [String] {
        texto
            .replacingOccurrences(of: "\u{FB01}", with: "fi")
            .replacingOccurrences(of: "\u{FB02}", with: "fl")
            .replacingOccurrences(of: "\u{FB00}", with: "ff")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{000C}", with: "\n")
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: #"\s{2,}"#, with: "  ", options: .regularExpression) }
            .filter { !$0.isEmpty }
    }

    private static func ehCabecalhoOuRodape(_ linha: String) -> Bool {
        linha == "Cardápio Semanal" || linha == "Planejamento alimentar" || linha == ":" || linha.hasPrefix("http")
            || linha.hasPrefix("Página ") || linha.hasPrefix("Nome:")
            || linha.range(of: #"^\d{2}/\d{2}/\d{4},\s"#, options: .regularExpression) != nil
    }

    private static func numerosDeData(_ linha: String) -> [Date] {
        let formato = Date.ParseStrategy(
            format: "\(day: .twoDigits)/\(month: .twoDigits)/\(year: .defaultDigits)",
            timeZone: .current
        )
        return linha.split(whereSeparator: \.isWhitespace).compactMap { token in
            guard token.range(of: #"^\d{2}/\d{2}/\d{4}$"#, options: .regularExpression) != nil else { return nil }
            return try? Date(String(token), strategy: formato)
        }
    }

    private static func numeros(_ padrao: String, em texto: String) -> [Double] {
        guard let expressao = try? NSRegularExpression(pattern: padrao, options: [.caseInsensitive]) else { return [] }
        return expressao.matches(in: texto, range: NSRange(texto.startIndex..., in: texto)).compactMap { achado in
            Range(achado.range(at: 1), in: texto).flatMap { numeroBR(String(texto[$0])) }
        }
    }

    /// "1.5", "1,5", "146.7" → Double. O WebDiet usa ponto decimal.
    static func numeroBR(_ texto: String) -> Double? {
        Double(texto.replacingOccurrences(of: ",", with: "."))
    }
}
