import Core
import DesignSystem
import Domain
import Foundation
import Observation
import OSLog

/// O que a tela Semana desenha, já formatado.
public struct SemanaTela: Sendable {
    public struct LinhaDoDeficit: Sendable, Identifiable {
        public var id: Date { data }
        public let data: Date
        public let dia: String
        public let gasto: String
        public let consumo: String
        public let deficit: String
        public let positivo: Bool
    }

    public let periodo: String
    public let semanaNova: Bool
    /// Média diária (semana em andamento) ou orçamento (semana nova).
    public let principal: String
    public let rotuloPrincipal: String
    public let unidadePrincipal: String
    public let status: StatusBadge.Tipo
    public let textoDoStatus: String
    public let meta: String
    public let grafico: [WeekChart.Dia]
    public let metaDiaria: Double
    public let media: Double?
    public let disponivel: Double
    public let statusDoGrafico: WeekChart.StatusDaSemana
    public let restamNaSemana: String
    public let porDia: String
    public let deficit: String
    public let gordura: String
    public let deficitPositivo: Bool
    public let gastoEstimado: Bool
    public let detalheDoDeficit: [LinhaDoDeficit]
    public let macros: [MacroBar.Item]?
}

@MainActor
@Observable
public final class SemanaViewModel {
    public enum Estado {
        case carregando
        case pronto(SemanaTela)
        case erro
    }

    public private(set) var estado: Estado = .carregando
    /// Avaliações da nutri; `nil` sem nenhuma importada (o card some).
    public private(set) var evolucao: EvolucaoTela?
    private let obterResumo: ObterResumoSemana
    private let conectarSaude: ConectarSaude
    private let obterEvolucao: ObterEvolucao?

    public init(
        obterResumo: ObterResumoSemana,
        conectarSaude: ConectarSaude = ConectarSaude(permissao: nil),
        obterEvolucao: ObterEvolucao? = nil
    ) {
        self.obterResumo = obterResumo
        self.conectarSaude = conectarSaude
        self.obterEvolucao = obterEvolucao
    }

    public var podeConectarSaude: Bool { conectarSaude.disponivel }

    public func carregar() async {
        do {
            estado = try await .pronto(Self.tela(de: obterResumo.painel()))
        } catch {
            Log.logger("semana").error("Falha ao carregar a semana: \(error.localizedDescription, privacy: .public)")
            estado = .erro
        }
        // Evolução é à parte: falhar aqui não derruba a semana.
        if let obterEvolucao {
            evolucao = await (try? obterEvolucao()).flatMap(EvolucaoTela.montar)
        }
    }

    public func tocouConectarSaude() async {
        try? await conectarSaude()
        await carregar()
    }

    static func tela(de painel: PainelDaSemana) -> SemanaTela {
        let resumo = painel.resumo
        let visual: (status: StatusBadge.Tipo, texto: String, grafico: WeekChart.StatusDaSemana) = switch resumo.status {
        case .dentro: (.positivo, "Dentro", .dentro)
        case .atencao: (.atencao, "Atenção", .atencao)
        case .acima: (.negativo, "Acima", .acima)
        }
        let kg = resumo.gorduraEstimadaKg
        return SemanaTela(
            periodo: periodo(painel.semana),
            semanaNova: painel.semanaNova,
            principal: Formatadores.kcal(painel.semanaNova ? resumo.orcamento : resumo.mediaAtual ?? 0),
            rotuloPrincipal: painel.semanaNova ? "Orçamento da semana" : "Média diária",
            unidadePrincipal: painel.semanaNova ? "kcal" : "kcal/dia",
            status: visual.status,
            textoDoStatus: visual.texto,
            meta: "Meta \(Formatadores.kcal(painel.metas.metaDiaria))",
            grafico: painel.dias.map(diaDoGrafico),
            metaDiaria: painel.metas.metaDiaria,
            media: resumo.mediaAtual,
            disponivel: resumo.metaDeHoje,
            statusDoGrafico: visual.grafico,
            restamNaSemana: Formatadores.kcal(resumo.saldoRestante),
            porDia: Formatadores.kcal(resumo.metaDeHoje),
            deficit: Formatadores.kcal(resumo.deficitReal),
            gordura: "≈ \(Formatadores.kg(-kg)) kg de gordura",
            deficitPositivo: resumo.deficitReal >= 0,
            gastoEstimado: resumo.gastoEstimado,
            detalheDoDeficit: painel.dias.compactMap(linhaDoDeficit),
            macros: painel.macrosMedios.map { media in
                [
                    MacroBar.Item(.proteina, gramas: media.proteina, meta: painel.metas.macros.proteina),
                    MacroBar.Item(.carboidrato, gramas: media.carboidrato, meta: painel.metas.macros.carboidrato),
                    MacroBar.Item(.gordura, gramas: media.gordura, meta: painel.metas.macros.gordura),
                ]
            }
        )
    }

    /// "15–21 dez"
    private static func periodo(_ semana: DateInterval) -> String {
        let fim = semana.end.addingTimeInterval(-1)
        let inicio = semana.start.formatted(.dateTime.day().locale(Formatadores.locale))
        let final = fim.formatted(.dateTime.day().month(.abbreviated).locale(Formatadores.locale))
        return "\(inicio)–\(final.replacingOccurrences(of: ".", with: ""))"
    }

    private static func diaDoGrafico(_ dia: DiaNoPainel) -> WeekChart.Dia {
        let estado: WeekChart.EstadoDoDia = switch dia.situacao {
        case .registrado(.dentro): .dentro
        case .registrado(.atencao): .atencao
        case .registrado(.acima): .acima
        case .registrado(.semRegistro), .semRegistro: .semRegistro
        case .hoje: .hoje
        case .futuro: .futuro
        }
        let nome = dia.data.formatted(.dateTime.weekday(.wide).locale(Formatadores.locale))
        let detalhe = dia.situacao == .semRegistro ? "\(nome): sem registro" : "\(nome): \(Formatadores.kcal(dia.consumo)) kcal"
        return WeekChart.Dia(data: dia.data, kcal: dia.consumo, estado: estado, detalhe: detalhe)
    }

    /// Só dias que entram no déficit: com registro, ou hoje.
    private static func linhaDoDeficit(_ dia: DiaNoPainel) -> SemanaTela.LinhaDoDeficit? {
        guard let gasto = dia.gasto else { return nil }
        switch dia.situacao {
        case .registrado, .hoje: break
        case .semRegistro, .futuro: return nil
        }
        let deficit = gasto - dia.consumo
        return SemanaTela.LinhaDoDeficit(
            data: dia.data,
            dia: dia.data.formatted(.dateTime.weekday(.wide).day().locale(Formatadores.locale)),
            gasto: Formatadores.kcal(gasto),
            consumo: Formatadores.kcal(dia.consumo),
            deficit: Formatadores.kcal(deficit),
            positivo: deficit >= 0
        )
    }
}
