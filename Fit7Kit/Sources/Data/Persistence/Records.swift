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

    init(metaDiaria: Double, inicioSemana: Int) {
        self.metaDiaria = metaDiaria
        self.inicioSemana = inicioSemana
    }
}

/// Cria o container do SwiftData do app.
public enum Fit7Persistencia {
    public static func container(emMemoria: Bool = false) throws -> ModelContainer {
        let schema = Schema([ItemRegistradoRecord.self, MetasRecord.self])
        let configuracao = ModelConfiguration(schema: schema, isStoredInMemoryOnly: emMemoria)
        return try ModelContainer(for: schema, configurations: [configuracao])
    }
}
