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
                )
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
                gordura100g: item.porCemGramas.gordura
            )
        })
    }
}
