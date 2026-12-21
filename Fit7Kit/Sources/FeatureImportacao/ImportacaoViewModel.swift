import Core
import DesignSystem
import Domain
import Foundation
import Observation
import OSLog

/// Revisão do plano alimentar antes de criar os presets.
public struct RevisaoDoPlano: Sendable {
    public struct LinhaDePreset: Sendable, Identifiable {
        public let id: UUID
        public let nome: String
        public let kcal: String
        /// Itens que não casaram com a TACO ("2 estimados"); `nil` quando todos casaram.
        public let estimados: String?
    }

    public let etapas: [ImportSteps.Etapa]
    /// "1.402"; `nil` quando o PDF não trouxe o total do dia.
    public let meta: String?
    public let macrosDaMeta: String?
    public let presets: [LinhaDePreset]
    public let botao: String
}

/// Revisão das avaliações corporais antes de salvar.
public struct RevisaoDasAvaliacoes: Sendable {
    public struct Linha: Sendable, Identifiable {
        public var id: Date { data }
        public let data: Date
        public let dia: String
        public let peso: String?
        public let gordura: String?
    }

    public let etapas: [ImportSteps.Etapa]
    public let linhas: [Linha]
    public let botao: String
}

@MainActor
@Observable
public final class ImportacaoViewModel {
    public enum Estado {
        case lendo
        case plano(RevisaoDoPlano)
        case avaliacoes(RevisaoDasAvaliacoes)
        /// PDF ou imagem que não é do WebDiet.
        case desconhecido
        case erro
        /// Salvo; o texto diz onde ("No app e no Apple Saúde").
        case salvo(String)
    }

    public private(set) var estado: Estado = .lendo
    public private(set) var salvando = false
    /// Na revisão do plano: a meta diária e os macros passam a ser os do plano.
    public var usarMetaDoPlano = true

    private let arquivo: URL
    private let importar: ImportarDocumento
    private let confirmar: ConfirmarImportacao
    private var documento: DocumentoImportado?

    public init(arquivo: URL, importar: ImportarDocumento, confirmar: ConfirmarImportacao) {
        self.arquivo = arquivo
        self.importar = importar
        self.confirmar = confirmar
    }

    public func aoAparecer() async {
        guard documento == nil else { return }
        do {
            let lido = try await importar(arquivo)
            documento = lido
            estado = switch lido {
            case let .plano(plano, paginas): .plano(Self.revisao(plano, paginas: paginas))
            case let .avaliacoes(lista, paginas): .avaliacoes(Self.revisao(lista, paginas: paginas))
            case .desconhecido: .desconhecido
            }
        } catch {
            Log.logger("importacao").error("Falha ao ler o documento: \(error.localizedDescription, privacy: .public)")
            estado = .erro
        }
    }

    public func tocouConfirmar() async {
        guard let documento, !salvando else { return }
        salvando = true
        defer { salvando = false }
        do {
            switch documento {
            case let .plano(plano, _):
                try await confirmar.plano(plano, usarMeta: usarMetaDoPlano && plano.metaSugerida != nil)
                estado = .salvo(plano.presets.count == 1 ? "1 preset criado" : "\(plano.presets.count) presets criados")
            case let .avaliacoes(lista, _):
                let noSaude = try await confirmar.avaliacoes(lista)
                estado = .salvo(noSaude ? "Salvo no app e no Apple Saúde" : "Salvo no app")
            case .desconhecido:
                return
            }
        } catch {
            Log.logger("importacao").error("Falha ao salvar a importação: \(error.localizedDescription, privacy: .public)")
            estado = .erro
        }
    }

    static func revisao(_ plano: PlanoImportado, paginas: Int) -> RevisaoDoPlano {
        let refeicoes = plano.presets.count
        var etapas = etapasIniciais(paginas: paginas, formato: "Plano alimentar · WebDiet")
        etapas.append(.init(
            id: "estrutura",
            titulo: "Extrair refeições",
            detalhe: refeicoes == 1 ? "1 refeição" : "\(refeicoes) refeições",
            estado: .concluida
        ))
        etapas.append(.init(
            id: "taco",
            titulo: "Casar com a TACO",
            detalhe: "\(plano.alimentosCasados) de \(plano.totalDeAlimentos) alimentos",
            estado: .concluida
        ))
        if let diferenca = plano.diferencaDoTotal {
            let percentual = diferenca.formatted(.percent.precision(.fractionLength(0)).locale(Formatadores.locale))
            // Mais de 5% de diferença entre a TACO e o PDF: vale olhar os itens estimados.
            etapas.append(.init(
                id: "totais",
                titulo: "Conferir com os totais",
                detalhe: diferenca > 0.05 ? "\(percentual) de diferença · revise os estimados" : "\(percentual) de diferença",
                estado: diferenca > 0.05 ? .erro : .concluida
            ))
        }

        let meta = plano.metaSugerida
        return RevisaoDoPlano(
            etapas: etapas,
            meta: meta.map { Formatadores.kcal($0.kcal) },
            macrosDaMeta: meta.map {
                "P \(Formatadores.gramas($0.proteina)) · C \(Formatadores.gramas($0.carboidrato)) · G \(Formatadores.gramas($0.gordura)) g"
            },
            presets: plano.presets.map { preset in
                let estimados = preset.itens.filter(\.estimado).count
                return .init(
                    id: preset.id,
                    nome: preset.nome,
                    kcal: Formatadores.kcal(preset.total.kcal),
                    estimados: estimados == 0 ? nil : (estimados == 1 ? "1 estimado" : "\(estimados) estimados")
                )
            },
            botao: refeicoes == 1 ? "Criar 1 preset" : "Criar \(refeicoes) presets"
        )
    }

    static func revisao(_ avaliacoes: [Avaliacao], paginas: Int) -> RevisaoDasAvaliacoes {
        let ordenadas = avaliacoes.sorted { $0.data > $1.data }
        var etapas = etapasIniciais(paginas: paginas, formato: "Evolução · WebDiet")
        etapas.append(.init(
            id: "estrutura",
            titulo: "Extrair avaliações",
            detalhe: ordenadas.count == 1 ? "1 avaliação" : "\(ordenadas.count) avaliações",
            estado: .concluida
        ))
        return RevisaoDasAvaliacoes(
            etapas: etapas,
            linhas: ordenadas.map { avaliacao in
                .init(
                    data: avaliacao.data,
                    dia: avaliacao.data.formatted(.dateTime.day().month(.twoDigits).year().locale(Formatadores.locale)),
                    peso: avaliacao.pesoKg.map { "\(decimal($0)) kg" },
                    gordura: avaliacao.gorduraPercentual.map { "\(decimal($0))%" }
                )
            },
            botao: ordenadas.count == 1 ? "Salvar 1 avaliação" : "Salvar \(ordenadas.count) avaliações"
        )
    }

    private static func etapasIniciais(paginas: Int, formato: String) -> [ImportSteps.Etapa] {
        [
            .init(id: "ler", titulo: "Ler o arquivo", detalhe: paginas == 1 ? "1 página" : "\(paginas) páginas", estado: .concluida),
            .init(id: "formato", titulo: "Reconhecer o formato", detalhe: formato, estado: .concluida),
        ]
    }

    /// `75.0` → "75,0".
    static func decimal(_ valor: Double) -> String {
        valor.formatted(.number.precision(.fractionLength(1)).locale(Formatadores.locale))
    }
}
