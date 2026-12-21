import Core
import DesignSystem
import Domain
import Foundation
import Observation
import OSLog

/// O que a tela Diário desenha, já formatado.
public struct DiarioTela: Sendable {
    public struct Linha: Sendable, Identifiable {
        public let id: UUID
        public let nome: String
        public let gramas: String
        public let kcal: String
        public let estimado: Bool
    }

    public struct Secao: Sendable, Identifiable {
        public var id: Refeicao { refeicao }
        public let refeicao: Refeicao
        public let titulo: String
        /// `nil` quando a refeição está vazia.
        public let subtotal: String?
        public let linhas: [Linha]
    }

    public let dias: [DaySelector.Dia]
    /// Número principal: quanto ainda cabe no dia (ou quanto passou).
    public let restam: String
    public let rotuloRestam: String
    public let passou: Bool
    /// "1.120 de 1.860"
    public let consumoDaMeta: String
    /// "P 111 g · C 98 g · G 33 g"
    public let macros: String
    public let secoes: [Secao]
}

@MainActor
@Observable
public final class DiarioViewModel {
    public enum Estado {
        case carregando
        case pronto(DiarioTela)
        case erro
    }

    public private(set) var estado: Estado = .carregando
    public private(set) var diaSelecionado: Date
    /// Refeições abertas na tela. Começam abertas as que têm itens e a do horário atual.
    public var abertas: Set<Refeicao> = []

    private let obterDiario: ObterDiario
    private let relogio: any Relogio

    public init(obterDiario: ObterDiario, relogio: any Relogio = RelogioDoSistema()) {
        self.obterDiario = obterDiario
        self.relogio = relogio
        diaSelecionado = Calendar.current.startOfDay(for: relogio.agora)
    }

    public func aoAparecer() async {
        await carregar(reabrir: true)
    }

    public func selecionou(_ dia: Date) async {
        diaSelecionado = dia
        await carregar(reabrir: true)
    }

    /// Depois de registrar, apagar ou desfazer.
    public func recarregar() async {
        await carregar(reabrir: false)
    }

    /// Refeição em que o + registra: a do horário, se o dia escolhido é hoje.
    public var refeicaoSugerida: Refeicao {
        Refeicao.sugerida(para: relogio.agora)
    }

    private func carregar(reabrir: Bool) async {
        do {
            let diario = try await obterDiario(dia: diaSelecionado)
            if reabrir {
                abertas = Set(diario.itens.keys)
                if diario.ehHoje { abertas.insert(refeicaoSugerida) }
            } else {
                abertas.formUnion(diario.itens.keys)
            }
            estado = .pronto(Self.tela(de: diario))
        } catch {
            Log.logger("diario").error("Falha ao carregar o diário: \(error.localizedDescription, privacy: .public)")
            estado = .erro
        }
    }

    static func tela(de diario: Diario) -> DiarioTela {
        let passou = diario.restam < 0
        return DiarioTela(
            dias: diario.semana.map(diaDaFaixa),
            restam: Formatadores.kcal(abs(diario.restam)),
            rotuloRestam: passou ? "acima" : "restam",
            passou: passou,
            consumoDaMeta: "\(Formatadores.kcal(diario.total.kcal)) de \(Formatadores.kcal(diario.meta))",
            macros: [
                "P \(Formatadores.gramas(diario.total.proteina)) g",
                "C \(Formatadores.gramas(diario.total.carboidrato)) g",
                "G \(Formatadores.gramas(diario.total.gordura)) g",
            ].joined(separator: " · "),
            secoes: Refeicao.allCases.map { refeicao in
                let itens = diario.itens[refeicao] ?? []
                let subtotal = itens.reduce(0) { $0 + $1.nutrientes.kcal }
                return DiarioTela.Secao(
                    refeicao: refeicao,
                    titulo: refeicao.titulo,
                    subtotal: itens.isEmpty ? nil : "\(Formatadores.kcal(subtotal)) kcal",
                    linhas: itens.map { item in
                        DiarioTela.Linha(
                            id: item.id,
                            nome: item.nome,
                            gramas: "\(Formatadores.gramas(item.gramas)) g",
                            kcal: Formatadores.kcal(item.nutrientes.kcal),
                            estimado: item.estimado
                        )
                    }
                )
            }
        )
    }

    private static func diaDaFaixa(_ dia: DiaNoDiario) -> DaySelector.Dia {
        let status: DaySelector.Status = switch dia.situacao {
        case .registrado(.dentro): .dentro
        case .registrado(.atencao): .atencao
        case .registrado(.acima): .acima
        case .registrado(.semRegistro), .semRegistro: .semRegistro
        case .hoje: .hoje
        case .futuro: .futuro
        }
        let semana = dia.data.formatted(.dateTime.weekday(.abbreviated).locale(Formatadores.locale))
            .replacingOccurrences(of: ".", with: "")
            .uppercased()
        let extenso = dia.data.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Formatadores.locale))
        let consumo = dia.consumo > 0 ? ", \(Formatadores.kcal(dia.consumo)) quilocalorias" : ""
        let hoje = dia.situacao == .hoje ? ", hoje" : ""
        return DaySelector.Dia(
            data: dia.data,
            abreviacao: semana,
            numero: dia.data.formatted(.dateTime.day()),
            status: status,
            descricao: "\(extenso)\(consumo)\(hoje)"
        )
    }
}
