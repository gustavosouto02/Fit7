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
        /// "2 × Colher de arroz cheia", quando foi registrado por medida.
        public let medida: String?
        public let kcal: String
        public let estimado: Bool
        /// Tem gramas para mudar. Sem gramas (só kcal), o toque só oferece apagar.
        public let editavel: Bool
    }

    public struct Secao: Sendable, Identifiable {
        public var id: Refeicao { refeicao }
        public let refeicao: Refeicao
        public let titulo: String
        /// `nil` quando a refeição está vazia.
        public let subtotal: String?
        public let linhas: [Linha]
    }

    /// Dia desta tela; identidade da página no pager de dias.
    public let dia: Date
    public let dias: [DaySelector.Dia]
    /// Número principal: quanto ainda cabe no dia (ou quanto passou).
    public let restam: String
    public let rotuloRestam: String
    public let passou: Bool
    /// "1.120 de 1.860"
    public let consumoDaMeta: String
    /// Consumo ÷ meta, de 0 a 1, para a barra do card.
    public let progresso: Double
    /// O dia escolhido é hoje (sem botão "Hoje").
    public let ehHoje: Bool
    /// "P 111 g · C 98 g · G 33 g"
    public let macros: String
    public let secoes: [Secao]
}

/// Faixa de "Desfazer" que aparece por alguns segundos depois de uma ação no Diário.
public struct Desfazer: Identifiable, Sendable {
    public let id = UUID()
    public let texto: String
    let criados: [ItemRegistrado]
    let apagados: [ItemRegistrado]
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
    /// Presets marcados para aparecer no Diário, na ordem de criação.
    public private(set) var chips: [Preset] = []
    public private(set) var desfazer: Desfazer?
    /// Dia anterior (−1) e seguinte (+1), já carregados: o pager mostra o vizinho entrando enquanto o dedo arrasta.
    public private(set) var vizinhos: [Int: DiarioTela] = [:]

    private let obterDiario: ObterDiario
    private let presets: GerenciarPresets
    private let registrarPreset: RegistrarPreset
    private let editar: EditarDiario
    private let obterMedidas: ObterMedidas?
    private let relogio: any Relogio
    private var ultimo: Diario?
    private var diariosVizinhos: [Int: Diario] = [:]

    /// Item com a folha de quantidade aberta.
    public struct EdicaoDeQuantidade: Identifiable, Sendable {
        public let id: ItemRegistrado.ID
        public let nome: String
        public let porCemGramas: Nutrientes
        public let opcoes: OpcoesDeQuantidade
    }

    public var editando: EdicaoDeQuantidade?

    public init(
        obterDiario: ObterDiario,
        presets: GerenciarPresets,
        registrarPreset: RegistrarPreset,
        editar: EditarDiario,
        obterMedidas: ObterMedidas? = nil,
        relogio: any Relogio = RelogioDoSistema()
    ) {
        self.obterDiario = obterDiario
        self.presets = presets
        self.registrarPreset = registrarPreset
        self.editar = editar
        self.obterMedidas = obterMedidas
        self.relogio = relogio
        diaSelecionado = Calendar.current.startOfDay(for: relogio.agora)
    }

    public func aoAparecer() async {
        await carregar(reabrir: true)
    }

    // MARK: - Ações (cada uma deixa um "Desfazer")

    public func tocouPreset(_ preset: Preset) async {
        await executar { [self] in
            let criados = try await registrarPreset(preset, dia: diaSelecionado)
            let destino = criados.first?.refeicao.titulo ?? "diário"
            return Desfazer(texto: "\(preset.nome) no \(destino)", criados: criados, apagados: [])
        }
    }

    public func apagou(_ linha: DiarioTela.Linha.ID) async {
        guard let item = item(linha) else { return }
        await executar { [self] in
            try await editar.apagar([item])
            return Desfazer(texto: "\(item.nome) apagado", criados: [], apagados: [item])
        }
    }

    /// Tocou no item (ou "Editar" no menu de segurar): abre a folha com as medidas do alimento.
    public func tocouQuantidade(_ linha: DiarioTela.Linha.ID) async {
        guard let item = item(linha), item.gramas > 0 else { return }
        let atual = item.quantidade ?? .gramas(item.gramas)
        let extras = (item.quantidade?.medida).map { [$0] } ?? []
        let opcoes = await obterMedidas?(alimentoID: item.alimentoID, extras: extras, atual: atual)
            ?? OpcoesDeQuantidade(medidas: extras, inicial: atual)
        // Nutrientes por 100 g a partir do que foi gravado: vale também para item estimado ou de produto.
        let fator = 100 / item.gramas
        editando = EdicaoDeQuantidade(
            id: item.id,
            nome: item.nome,
            porCemGramas: Nutrientes(
                kcal: item.nutrientes.kcal * fator,
                proteina: item.nutrientes.proteina * fator,
                carboidrato: item.nutrientes.carboidrato * fator,
                gordura: item.nutrientes.gordura * fator
            ),
            opcoes: opcoes
        )
    }

    public func mudouQuantidade(_ linha: DiarioTela.Linha.ID, para quantidade: Quantidade) async {
        editando = nil
        guard let item = item(linha) else { return }
        do {
            try await editar.alterarQuantidade(item, para: quantidade)
            await obterMedidas?.lembrar(quantidade, de: item.alimentoID)
            await carregar(reabrir: false)
        } catch {
            Log.logger("diario").error("Falha ao mudar a quantidade: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Copia a mesma refeição do dia anterior ao escolhido.
    public func repetirDeOntem(_ refeicao: Refeicao) async {
        guard let ontem = Calendar.current.date(byAdding: .day, value: -1, to: diaSelecionado) else { return }
        await executar { [self] in
            let criados = try await editar.repetir(refeicao, de: ontem, em: diaSelecionado)
            let texto = criados.isEmpty ? "Ontem não tem \(refeicao.titulo)" : "\(refeicao.titulo) de ontem repetido"
            return Desfazer(texto: texto, criados: criados, apagados: [])
        }
    }

    public func desfez() async {
        guard let desfazer else { return }
        self.desfazer = nil
        do {
            try await editar.apagar(desfazer.criados)
            try await editar.restaurar(desfazer.apagados)
        } catch {
            Log.logger("diario").error("Falha ao desfazer: \(error.localizedDescription, privacy: .public)")
        }
        await recarregar()
    }

    public func fechouDesfazer(_ id: Desfazer.ID) {
        if desfazer?.id == id { desfazer = nil }
    }

    private func executar(_ acao: () async throws -> Desfazer) async {
        do {
            desfazer = try await acao()
        } catch {
            Log.logger("diario").error("Falha na ação do diário: \(error.localizedDescription, privacy: .public)")
        }
        await recarregar()
    }

    private func item(_ id: DiarioTela.Linha.ID) -> ItemRegistrado? {
        ultimo?.itens.values.lazy.flatMap(\.self).first { $0.id == id }
    }

    public func selecionou(_ dia: Date) async {
        diaSelecionado = dia
        await carregar(reabrir: true)
    }

    /// O pager terminou de deslizar até o vizinho (−1 ou +1). Troca na hora, com o que já estava carregado,
    /// para a página que entrou não piscar; depois recarrega o dia e os novos vizinhos.
    public func mostrouVizinho(_ deslocamento: Int) {
        guard let diario = diariosVizinhos[deslocamento],
              let dia = Calendar.current.date(byAdding: .day, value: deslocamento, to: diaSelecionado) else { return }
        let anterior = ultimo
        diaSelecionado = dia
        ultimo = diario
        abertas = Set(diario.itens.keys)
        if diario.ehHoje { abertas.insert(refeicaoSugerida) }
        estado = .pronto(Self.tela(de: diario))
        diariosVizinhos = anterior.map { [-deslocamento: $0] } ?? [:]
        vizinhos = diariosVizinhos.mapValues(Self.tela)
        Task { await carregar(reabrir: false) }
    }

    public func voltouParaHoje() async {
        await selecionou(Calendar.current.startOfDay(for: relogio.agora))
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
            chips = try await presets.todos().filter(\.mostrarNoDiario)
            ultimo = diario
            if reabrir {
                abertas = Set(diario.itens.keys)
                if diario.ehHoje { abertas.insert(refeicaoSugerida) }
            } else {
                abertas.formUnion(diario.itens.keys)
            }
            estado = .pronto(Self.tela(de: diario))
            await carregarVizinhos()
        } catch {
            Log.logger("diario").error("Falha ao carregar o diário: \(error.localizedDescription, privacy: .public)")
            estado = .erro
        }
    }

    private func carregarVizinhos() async {
        let dia = diaSelecionado
        var novos: [Int: Diario] = [:]
        for deslocamento in [-1, 1] {
            guard let vizinho = Calendar.current.date(byAdding: .day, value: deslocamento, to: dia) else { continue }
            novos[deslocamento] = try? await obterDiario(dia: vizinho)
        }
        // A pessoa pode ter trocado de dia enquanto carregava.
        guard dia == diaSelecionado else { return }
        diariosVizinhos = novos
        vizinhos = novos.mapValues(Self.tela)
    }

    static func tela(de diario: Diario) -> DiarioTela {
        let passou = diario.restam < 0
        return DiarioTela(
            dia: diario.dia,
            dias: diario.semana.map(diaDaFaixa),
            restam: Formatadores.kcal(abs(diario.restam)),
            rotuloRestam: passou ? "acima" : "restam",
            passou: passou,
            consumoDaMeta: "\(Formatadores.kcal(diario.total.kcal)) de \(Formatadores.kcal(diario.meta))",
            progresso: diario.meta > 0 ? min(1, max(0, diario.total.kcal / diario.meta)) : 0,
            ehHoje: diario.ehHoje,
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
                            medida: item.quantidade?.medida.map { medida in
                                let numero = item.quantidade?.numero ?? 1
                                return numero == 1 ? medida.nome : "\(Formatadores.fracao(numero)) × \(medida.nome)"
                            },
                            kcal: Formatadores.kcal(item.nutrientes.kcal),
                            estimado: item.estimado,
                            editavel: item.gramas > 0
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
