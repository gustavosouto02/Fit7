import Domain
import Foundation

enum WebDietMapper {
    /// Plano do PDF → presets. Kcal e macros vêm da TACO; item sem correspondência fica `estimado`,
    /// com a kcal que sobra no total da refeição do PDF repartida pelas gramas.
    static func toDomain(_ dto: PlanoWebDietDTO, casar: (String) -> Alimento?) -> PlanoImportado {
        let bases = dto.refeicoes.map { nomeBase($0.nome) }
        var vistos: [String: Int] = [:]
        var totalDeAlimentos = 0
        var casados = 0

        let presets = dto.refeicoes.enumerated().map { posicao, refeicao in
            let base = bases[posicao]
            let ordem = vistos[base, default: 0]
            vistos[base] = ordem + 1
            let repetida = bases.filter { $0 == base }.count > 1
            let letra = String(UnicodeScalar(UInt8(65 + min(ordem, 25))))

            var itens = refeicao.itens.map { item in
                totalDeAlimentos += 1
                let alimento = casar(item.nome)
                if alimento != nil { casados += 1 }
                return ItemDoPreset(
                    nome: item.nome,
                    alimentoID: alimento?.id,
                    gramas: item.gramas,
                    porCemGramas: alimento?.porCemGramas ?? .zero,
                    medida: item.medida,
                    trocas: item.trocas.map { Troca(nome: $0.nome, medida: $0.medida, gramas: $0.gramas) },
                    estimado: alimento == nil,
                    // A medida da nutri vira a quantidade do item: "1 × 2 Colher(es) de arroz cheia(s)" = 90 g.
                    quantidade: item.gramas > 0 && !item.medida.isEmpty
                        ? Quantidade(numero: 1, medida: Medida(nome: item.medida, gramas: item.gramas, origem: .plano))
                        : nil,
                    gramasDoPlano: item.gramas > 0 ? item.gramas : nil
                )
            }
            estimarSemCorrespondencia(&itens, kcalDaRefeicao: refeicao.kcalDoRelatorio)

            return Preset(
                nome: repetida ? "\(base) \(letra)" : base,
                refeicaoPadrao: refeicaoDoNome(base),
                mostrarNoDiario: ordem == 0,
                itens: itens,
                origem: .planoNutri
            )
        }

        let meta = dto.totais.map { Nutrientes(kcal: $0.kcal, proteina: $0.proteina, carboidrato: $0.carboidrato, gordura: $0.gordura) }
        // O total do PDF soma uma opção de cada refeição: a primeira de cada grupo.
        let calculado = presets.filter(\.mostrarNoDiario).reduce(0) { $0 + $1.total.kcal }
        let diferenca = meta.flatMap { $0.kcal > 0 ? abs(calculado - $0.kcal) / $0.kcal : nil }

        return PlanoImportado(
            presets: presets,
            metaSugerida: meta,
            totalDeAlimentos: totalDeAlimentos,
            alimentosCasados: casados,
            diferencaDoTotal: diferenca
        )
    }

    static func toDomain(_ dto: AvaliacaoWebDietDTO) -> Avaliacao {
        Avaliacao(
            data: dto.data,
            pesoKg: dto.pesoKg,
            gorduraPercentual: dto.gorduraPercentual,
            massaGordaKg: dto.massaGordaKg,
            massaMagraKg: dto.massaMagraKg,
            cinturaCm: dto.cinturaCm
        )
    }

    /// "Café da manhã (opção)" → "Café da manhã".
    static func nomeBase(_ nome: String) -> String {
        nome.replacingOccurrences(of: #"\s*\(opção\)\s*$"#, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: .whitespaces)
    }

    static func refeicaoDoNome(_ nome: String) -> Refeicao? {
        let texto = TextoDeBusca.normalizar(nome)
        if texto.hasPrefix("cafe") || texto.hasPrefix("desjejum") { return .cafeDaManha }
        if texto.hasPrefix("almoco") { return .almoco }
        if texto.hasPrefix("jantar") { return .jantar }
        if texto.hasPrefix("lanche") || texto.hasPrefix("ceia") || texto.hasPrefix("colacao") { return .lanche }
        return nil
    }

    private static func estimarSemCorrespondencia(_ itens: inout [ItemDoPreset], kcalDaRefeicao: Double?) {
        let semCorrespondencia = itens.indices.filter { itens[$0].estimado }
        guard let kcalDaRefeicao, !semCorrespondencia.isEmpty else { return }
        let casada = itens.filter { !$0.estimado }.reduce(0) { $0 + $1.nutrientes.kcal }
        let sobra = max(kcalDaRefeicao - casada, 0)
        let gramas = semCorrespondencia.reduce(0) { $0 + itens[$1].gramas }
        guard gramas > 0 else { return }
        for indice in semCorrespondencia where itens[indice].gramas > 0 {
            let kcal = sobra * itens[indice].gramas / gramas
            itens[indice].porCemGramas = Nutrientes(kcal: kcal / itens[indice].gramas * 100, proteina: 0, carboidrato: 0, gordura: 0)
        }
    }
}
