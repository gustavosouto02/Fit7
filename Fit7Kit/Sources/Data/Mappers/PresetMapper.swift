import Domain
import Foundation

/// Item do preset como vai no JSON do `PresetRecord`.
struct ItemDoPresetDTO: Codable, Sendable {
    let id: UUID
    let nome: String
    let alimentoID: String?
    let gramas: Double
    let kcal100g: Double
    let proteina100g: Double
    let carboidrato100g: Double
    let gordura100g: Double
    // Campos da Fase 6: opcionais para ler presets salvos antes deles.
    let medida: String?
    let trocas: [TrocaDTO]?
    let estimado: Bool?
    // Medida caseira escolhida no editor ou vinda do plano: opcional, presets antigos não têm.
    let quantidade: QuantidadeDTO?
    let gramasDoPlano: Double?

    struct QuantidadeDTO: Codable, Sendable {
        let numero: Double
        let medida: String
        let gramas: Double
        let origem: String
    }

    struct TrocaDTO: Codable, Sendable {
        let nome: String
        let medida: String
        let gramas: Double?
    }
}

enum PresetMapper {
    static func toDomain(_ record: PresetRecord) throws -> Preset {
        let itens = try JSONDecoder().decode([ItemDoPresetDTO].self, from: record.itensJSON).map { dto in
            ItemDoPreset(
                id: dto.id,
                nome: dto.nome,
                alimentoID: dto.alimentoID,
                gramas: dto.gramas,
                porCemGramas: Nutrientes(
                    kcal: dto.kcal100g,
                    proteina: dto.proteina100g,
                    carboidrato: dto.carboidrato100g,
                    gordura: dto.gordura100g
                ),
                medida: dto.medida,
                trocas: (dto.trocas ?? []).map { Troca(nome: $0.nome, medida: $0.medida, gramas: $0.gramas) },
                estimado: dto.estimado ?? false,
                quantidade: dto.quantidade.flatMap {
                    QuantidadeMapper.toDomain(numero: $0.numero, nome: $0.medida, gramas: $0.gramas, origem: $0.origem)
                },
                gramasDoPlano: dto.gramasDoPlano
            )
        }
        return Preset(
            id: record.id,
            nome: record.nome,
            refeicaoPadrao: record.refeicaoPadrao.flatMap(Refeicao.init(rawValue:)),
            mostrarNoDiario: record.mostrarNoDiario,
            itens: itens,
            origem: Preset.Origem(rawValue: record.origem) ?? .manual
        )
    }

    static func itensJSON(_ preset: Preset) throws -> Foundation.Data {
        try JSONEncoder().encode(preset.itens.map { item in
            ItemDoPresetDTO(
                id: item.id,
                nome: item.nome,
                alimentoID: item.alimentoID,
                gramas: item.gramas,
                kcal100g: item.porCemGramas.kcal,
                proteina100g: item.porCemGramas.proteina,
                carboidrato100g: item.porCemGramas.carboidrato,
                gordura100g: item.porCemGramas.gordura,
                medida: item.medida,
                trocas: item.trocas.map { ItemDoPresetDTO.TrocaDTO(nome: $0.nome, medida: $0.medida, gramas: $0.gramas) },
                estimado: item.estimado,
                quantidade: item.quantidade.flatMap { quantidade in
                    quantidade.medida.map {
                        ItemDoPresetDTO.QuantidadeDTO(
                            numero: quantidade.numero,
                            medida: $0.nome,
                            gramas: $0.gramas,
                            origem: $0.origem.rawValue
                        )
                    }
                },
                gramasDoPlano: item.gramasDoPlano
            )
        })
    }
}
