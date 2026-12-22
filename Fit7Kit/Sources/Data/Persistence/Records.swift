import Foundation
import SwiftData

/// Item do diário no SwiftData. Nunca sai do módulo Data.
@Model
final class ItemRegistradoRecord {
    @Attribute(.unique) var id: UUID
    var data: Date
    var refeicao: String
    var nome: String
    var alimentoID: String?
    var gramas: Double
    var kcal: Double
    var proteina: Double
    var carboidrato: Double
    var gordura: Double
    var estimado: Bool
    // Medida caseira (opcional): migração leve, itens antigos ficam só com gramas.
    var quantidadeNumero: Double?
    var medidaNome: String?
    var medidaGramas: Double?
    var medidaOrigem: String?

    init(
        id: UUID,
        data: Date,
        refeicao: String,
        nome: String,
        alimentoID: String?,
        gramas: Double,
        kcal: Double,
        proteina: Double,
        carboidrato: Double,
        gordura: Double,
        estimado: Bool
    ) {
        self.id = id
        self.data = data
        self.refeicao = refeicao
        self.nome = nome
        self.alimentoID = alimentoID
        self.gramas = gramas
        self.kcal = kcal
        self.proteina = proteina
        self.carboidrato = carboidrato
        self.gordura = gordura
        self.estimado = estimado
    }
}

/// Metas do usuário. Existe no máximo um registro.
@Model
final class MetasRecord {
    var metaDiaria: Double
    var inicioSemana: Int
    // Campos novos com valor padrão: o SwiftData migra sozinho quem já tinha metas salvas.
    var tmb: Double = 1780
    var metaProteina: Double = 150
    var metaCarboidrato: Double = 190
    var metaGordura: Double = 55

    init(metaDiaria: Double, inicioSemana: Int) {
        self.metaDiaria = metaDiaria
        self.inicioSemana = inicioSemana
    }
}

/// Preset salvo. Os itens vão como JSON: a lista é pequena e sempre lida inteira.
@Model
final class PresetRecord {
    @Attribute(.unique) var id: UUID
    var nome: String
    var refeicaoPadrao: String?
    var mostrarNoDiario: Bool
    var itensJSON: Foundation.Data
    var origem: String
    var criadoEm: Date

    init(
        id: UUID,
        nome: String,
        refeicaoPadrao: String?,
        mostrarNoDiario: Bool,
        itensJSON: Foundation.Data,
        origem: String,
        criadoEm: Date
    ) {
        self.id = id
        self.nome = nome
        self.refeicaoPadrao = refeicaoPadrao
        self.mostrarNoDiario = mostrarNoDiario
        self.itensJSON = itensJSON
        self.origem = origem
        self.criadoEm = criadoEm
    }
}

/// Avaliação da nutri. Uma por data.
@Model
final class AvaliacaoRecord {
    @Attribute(.unique) var data: Date
    var pesoKg: Double?
    var gorduraPercentual: Double?
    var massaGordaKg: Double?
    var massaMagraKg: Double?
    var cinturaCm: Double?

    init(data: Date) {
        self.data = data
    }
}

/// Cria o container do SwiftData do app.
public enum Fit7Persistencia {
    public static func container(emMemoria: Bool = false) throws -> ModelContainer {
        let schema = Schema([ItemRegistradoRecord.self, MetasRecord.self, PresetRecord.self, AvaliacaoRecord.self])
        let configuracao = ModelConfiguration(schema: schema, isStoredInMemoryOnly: emMemoria)
        return try ModelContainer(for: schema, configurations: [configuracao])
    }
}
