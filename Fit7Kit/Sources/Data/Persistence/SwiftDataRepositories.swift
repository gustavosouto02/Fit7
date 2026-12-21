import Domain
import Foundation
import SwiftData

/// Diário no SwiftData. Escreve fora da main thread (ModelActor).
@ModelActor
public actor SwiftDataRegistroRepository: RegistroRepository {
    public static func criar(container: ModelContainer) -> SwiftDataRegistroRepository {
        SwiftDataRegistroRepository(modelContainer: container)
    }

    public func itens(de inicio: Date, ate fim: Date) async throws -> [ItemRegistrado] {
        let descritor = FetchDescriptor<ItemRegistradoRecord>(
            predicate: #Predicate { $0.data >= inicio && $0.data < fim },
            sortBy: [SortDescriptor(\.data)]
        )
        return try modelContext.fetch(descritor).map(ItemRegistradoMapper.toDomain)
    }

    public func salvar(_ itens: [ItemRegistrado]) async throws {
        for item in itens {
            let id = item.id
            let existente = try modelContext.fetch(
                FetchDescriptor<ItemRegistradoRecord>(predicate: #Predicate { $0.id == id })
            ).first
            if let existente {
                ItemRegistradoMapper.atualizar(existente, com: item)
            } else {
                modelContext.insert(ItemRegistradoMapper.toRecord(item))
            }
        }
        try modelContext.save()
    }

    public func remover(id: ItemRegistrado.ID) async throws {
        try modelContext.delete(model: ItemRegistradoRecord.self, where: #Predicate { $0.id == id })
        try modelContext.save()
    }
}

/// Metas no SwiftData.
@ModelActor
public actor SwiftDataMetasRepository: MetasRepository {
    public static func criar(container: ModelContainer) -> SwiftDataMetasRepository {
        SwiftDataMetasRepository(modelContainer: container)
    }

    public func metas() async throws -> Metas {
        try modelContext.fetch(FetchDescriptor<MetasRecord>()).first.map(MetasMapper.toDomain) ?? MetasMapper.padrao
    }

    public func salvar(_ metas: Metas) async throws {
        if let atual = try modelContext.fetch(FetchDescriptor<MetasRecord>()).first {
            MetasMapper.atualizar(atual, com: metas)
        } else {
            let novo = MetasRecord(metaDiaria: metas.metaDiaria, inicioSemana: metas.inicioSemana)
            MetasMapper.atualizar(novo, com: metas)
            modelContext.insert(novo)
        }
        try modelContext.save()
    }
}

/// Presets no SwiftData, na ordem em que foram criados.
@ModelActor
public actor SwiftDataPresetRepository: PresetRepository {
    public static func criar(container: ModelContainer) -> SwiftDataPresetRepository {
        SwiftDataPresetRepository(modelContainer: container)
    }

    public func todos() async throws -> [Preset] {
        let descritor = FetchDescriptor<PresetRecord>(sortBy: [SortDescriptor(\.criadoEm)])
        return try modelContext.fetch(descritor).map(PresetMapper.toDomain)
    }

    public func salvar(_ preset: Preset) async throws {
        let id = preset.id
        let json = try PresetMapper.itensJSON(preset)
        if let existente = try modelContext.fetch(FetchDescriptor<PresetRecord>(predicate: #Predicate { $0.id == id })).first {
            existente.nome = preset.nome
            existente.refeicaoPadrao = preset.refeicaoPadrao?.rawValue
            existente.mostrarNoDiario = preset.mostrarNoDiario
            existente.itensJSON = json
            existente.origem = preset.origem.rawValue
        } else {
            modelContext.insert(PresetRecord(
                id: preset.id,
                nome: preset.nome,
                refeicaoPadrao: preset.refeicaoPadrao?.rawValue,
                mostrarNoDiario: preset.mostrarNoDiario,
                itensJSON: json,
                origem: preset.origem.rawValue,
                criadoEm: Date()
            ))
        }
        try modelContext.save()
    }

    public func remover(id: Preset.ID) async throws {
        try modelContext.delete(model: PresetRecord.self, where: #Predicate { $0.id == id })
        try modelContext.save()
    }
}

/// Avaliações da nutri no SwiftData; a mesma data substitui a anterior.
@ModelActor
public actor SwiftDataAvaliacaoRepository: AvaliacaoRepository {
    public static func criar(container: ModelContainer) -> SwiftDataAvaliacaoRepository {
        SwiftDataAvaliacaoRepository(modelContainer: container)
    }

    public func todas() async throws -> [Avaliacao] {
        try modelContext.fetch(FetchDescriptor<AvaliacaoRecord>(sortBy: [SortDescriptor(\.data)])).map { record in
            Avaliacao(
                data: record.data,
                pesoKg: record.pesoKg,
                gorduraPercentual: record.gorduraPercentual,
                massaGordaKg: record.massaGordaKg,
                massaMagraKg: record.massaMagraKg,
                cinturaCm: record.cinturaCm
            )
        }
    }

    public func salvar(_ avaliacoes: [Avaliacao]) async throws {
        for avaliacao in avaliacoes {
            let data = avaliacao.data
            let record = try modelContext.fetch(FetchDescriptor<AvaliacaoRecord>(predicate: #Predicate { $0.data == data })).first
                ?? AvaliacaoRecord(data: data)
            record.pesoKg = avaliacao.pesoKg
            record.gorduraPercentual = avaliacao.gorduraPercentual
            record.massaGordaKg = avaliacao.massaGordaKg
            record.massaMagraKg = avaliacao.massaMagraKg
            record.cinturaCm = avaliacao.cinturaCm
            modelContext.insert(record)
        }
        try modelContext.save()
    }
}
