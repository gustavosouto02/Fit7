import Domain
import Foundation

enum ItemRegistradoMapper {
    static func toDomain(_ record: ItemRegistradoRecord) -> ItemRegistrado {
        ItemRegistrado(
            id: record.id,
            data: record.data,
            refeicao: Refeicao(rawValue: record.refeicao) ?? .lanche,
            nome: record.nome,
            alimentoID: record.alimentoID,
            gramas: record.gramas,
            nutrientes: Nutrientes(
                kcal: record.kcal,
                proteina: record.proteina,
                carboidrato: record.carboidrato,
                gordura: record.gordura
            ),
            estimado: record.estimado,
            quantidade: QuantidadeMapper.toDomain(
                numero: record.quantidadeNumero,
                nome: record.medidaNome,
                gramas: record.medidaGramas,
                origem: record.medidaOrigem
            )
        )
    }

    static func toRecord(_ item: ItemRegistrado) -> ItemRegistradoRecord {
        let record = ItemRegistradoRecord(
            id: item.id,
            data: item.data,
            refeicao: item.refeicao.rawValue,
            nome: item.nome,
            alimentoID: item.alimentoID,
            gramas: item.gramas,
            kcal: item.nutrientes.kcal,
            proteina: item.nutrientes.proteina,
            carboidrato: item.nutrientes.carboidrato,
            gordura: item.nutrientes.gordura,
            estimado: item.estimado
        )
        gravarQuantidade(item.quantidade, em: record)
        return record
    }

    /// Atualiza um registro existente sem trocar o id.
    static func atualizar(_ record: ItemRegistradoRecord, com item: ItemRegistrado) {
        record.data = item.data
        record.refeicao = item.refeicao.rawValue
        record.nome = item.nome
        record.alimentoID = item.alimentoID
        record.gramas = item.gramas
        record.kcal = item.nutrientes.kcal
        record.proteina = item.nutrientes.proteina
        record.carboidrato = item.nutrientes.carboidrato
        record.gordura = item.nutrientes.gordura
        record.estimado = item.estimado
        gravarQuantidade(item.quantidade, em: record)
    }

    private static func gravarQuantidade(_ quantidade: Quantidade?, em record: ItemRegistradoRecord) {
        record.quantidadeNumero = quantidade?.medida == nil ? nil : quantidade?.numero
        record.medidaNome = quantidade?.medida?.nome
        record.medidaGramas = quantidade?.medida?.gramas
        record.medidaOrigem = quantidade?.medida?.origem.rawValue
    }
}

enum MetasMapper {
    static let padrao = Metas(metaDiaria: 1850, inicioSemana: 2)

    static func toDomain(_ record: MetasRecord) -> Metas {
        Metas(
            metaDiaria: record.metaDiaria,
            inicioSemana: record.inicioSemana,
            tmb: record.tmb,
            macros: Nutrientes(
                kcal: 0,
                proteina: record.metaProteina,
                carboidrato: record.metaCarboidrato,
                gordura: record.metaGordura
            )
        )
    }

    static func atualizar(_ record: MetasRecord, com metas: Metas) {
        record.metaDiaria = metas.metaDiaria
        record.inicioSemana = metas.inicioSemana
        record.tmb = metas.tmb
        record.metaProteina = metas.macros.proteina
        record.metaCarboidrato = metas.macros.carboidrato
        record.metaGordura = metas.macros.gordura
    }
}
