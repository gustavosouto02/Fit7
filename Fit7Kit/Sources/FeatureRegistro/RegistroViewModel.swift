import Core
import Domain
import Foundation
import Observation
import OSLog

@MainActor
@Observable
public final class RegistroViewModel {
    public enum Modo: Hashable, CaseIterable {
        case texto, foto, busca, presets

        var titulo: String {
            switch self {
            case .texto: "Texto"
            case .foto: "Foto"
            case .busca: "Busca"
            case .presets: "Presets"
            }
        }
    }

    public struct Resultado: Identifiable, Sendable {
        public var id: String { alimento.id }
        public let alimento: Alimento
        public let nome: String
        /// "TACO" ou a marca do produto.
        public let fonte: String
        /// kcal por 100 g, formatado.
        public let kcal: String
    }

    public var modo: Modo = .busca
    public var refeicao: Refeicao
    public let dia: Date
    public var termo = ""
    public private(set) var resultados: [Resultado] = []
    /// Com o campo vazio, a Busca mostra o que foi registrado nos últimos dias.
    public private(set) var recentes: [Resultado] = []
    /// Sem rede ou Open Food Facts fora: a busca segue só com a TACO.
    public private(set) var produtosIndisponiveis = false
    public private(set) var aviso: String?
    /// Alimento tocado na Busca: abre a folha de quantidade.
    public var selecionado: Alimento?
    /// Medidas do alimento selecionado e a quantidade que já vem marcada.
    public private(set) var opcoes: OpcoesDeQuantidade?
    public private(set) var salvando = false
    /// Vira `true` depois de gravar preset ou revisão da IA; a tela fecha o sheet.
    public private(set) var concluido = false
    /// Itens gravados pela Busca nesta abertura do sheet. A Busca não fecha: a pessoa vai somando.
    public private(set) var adicionados: [ItemRegistrado] = []
    public private(set) var presets: [Preset] = []
    /// Texto e Foto; `nil` quando a IA não está configurada (sem `Fit7ProxyURL`).
    public let analise: AnaliseViewModel?
    /// Item da revisão que a pessoa está trocando pela Busca.
    public private(set) var trocando: ItemEmRevisao.ID?
    private var modoAntesDeTrocar: Modo = .texto

    private let buscarAlimentos: BuscarAlimentos
    private let porCodigoDeBarras: BuscarPorCodigoDeBarras
    private let registrarItens: RegistrarItens
    private let gerenciarPresets: GerenciarPresets
    private let registrarPreset: RegistrarPreset
    private let obterMedidas: ObterMedidas?
    private let alimentosRecentes: AlimentosRecentes?
    private let aoEscolher: (@MainActor (Alimento, Quantidade) -> Void)?

    /// - Parameter aoEscolher: modo "escolher alimento" (editor de preset): devolve o alimento e a quantidade sem gravar no diário.
    public init(
        dia: Date,
        refeicao: Refeicao,
        buscarAlimentos: BuscarAlimentos,
        porCodigoDeBarras: BuscarPorCodigoDeBarras,
        registrarItens: RegistrarItens,
        gerenciarPresets: GerenciarPresets,
        registrarPreset: RegistrarPreset,
        analise: AnaliseViewModel? = nil,
        obterMedidas: ObterMedidas? = nil,
        alimentosRecentes: AlimentosRecentes? = nil,
        aoEscolher: (@MainActor (Alimento, Quantidade) -> Void)? = nil
    ) {
        self.dia = dia
        self.refeicao = refeicao
        self.buscarAlimentos = buscarAlimentos
        self.porCodigoDeBarras = porCodigoDeBarras
        self.registrarItens = registrarItens
        self.gerenciarPresets = gerenciarPresets
        self.registrarPreset = registrarPreset
        self.obterMedidas = obterMedidas
        self.alimentosRecentes = alimentosRecentes
        self.aoEscolher = aoEscolher
        self.analise = aoEscolher == nil ? analise : nil
        // Com IA, o sheet abre no Texto (o jeito mais rápido); sem ela, na Busca.
        modo = self.analise == nil ? .busca : .texto
    }

    /// Escolhendo um alimento para um preset: só a busca, sem gravar no diário.
    public var modoEscolha: Bool { aoEscolher != nil }

    public func carregarRecentes() async {
        recentes = await ((try? alimentosRecentes?()) ?? []).map(Self.resultado)
    }

    public func carregarPresets() async {
        presets = await (try? gerenciarPresets.todos()) ?? []
    }

    public func escolheuPreset(_ preset: Preset) async {
        guard !salvando else { return }
        salvando = true
        defer { salvando = false }
        do {
            try await registrarPreset(preset, dia: dia, refeicao: refeicao)
            concluido = true
        } catch {
            Log.logger("registro").error("Falha ao registrar preset: \(error.localizedDescription, privacy: .public)")
            aviso = "Não deu para salvar. Tente de novo."
        }
    }

    /// Chamado a cada mudança do termo (a tela espera 250 ms entre teclas).
    public func buscar() async {
        let termo = termo
        aviso = nil
        guard !termo.trimmingCharacters(in: .whitespaces).isEmpty else {
            resultados = []
            return
        }
        do {
            let daBase = try await buscarAlimentos.naBase(termo)
            guard termo == self.termo else { return }
            resultados = daBase.map(Self.resultado)
            let produtos = await buscarAlimentos.emProdutos(termo)
            guard termo == self.termo else { return }
            produtosIndisponiveis = produtos == nil
            resultados += (produtos ?? []).map(Self.resultado)
        } catch {
            Log.logger("registro").error("Falha na busca: \(error.localizedDescription, privacy: .public)")
            aviso = "Não deu para buscar agora."
        }
    }

    public func leuCodigoDeBarras(_ codigo: String) async {
        switch await porCodigoDeBarras(codigo) {
        case let .encontrado(alimento):
            await escolheu(alimento)
        case .naoEncontrado:
            aviso = "Produto não encontrado. Busque pelo nome."
        case .semConexao:
            aviso = "Sem conexão para ler o código. Busque pelo nome."
        }
    }

    /// "Estimado · trocar" na revisão: a Busca escolhe o alimento daquele item.
    public func trocar(_ id: ItemEmRevisao.ID) {
        modoAntesDeTrocar = modo
        trocando = id
        termo = analise?.itens.first { $0.id == id }?.nomeSugerido ?? ""
        modo = .busca
    }

    public func desistiuDeTrocar() {
        trocando = nil
        modo = modoAntesDeTrocar
    }

    public func adicionouDaAnalise() async {
        guard let analise, await analise.adicionar(refeicao: refeicao, dia: dia) else { return }
        concluido = true
    }

    public func escolheu(_ alimento: Alimento) async {
        if let trocando {
            analise?.trocou(trocando, por: alimento)
            desistiuDeTrocar()
            return
        }
        let extras = alimento.porcao.map { [$0] } ?? []
        opcoes = await obterMedidas?(alimentoID: alimento.id, extras: extras)
            ?? OpcoesDeQuantidade(medidas: extras, inicial: .gramas(100))
        selecionado = alimento
    }

    public func desistiu() {
        selecionado = nil
    }

    /// "Adicionar ao Almoço" (ou "ao preset" no modo escolha); a kcal fica na folha.
    public var tituloDoBotao: String {
        "Adicionar ao \(modoEscolha ? "preset" : refeicao.titulo)"
    }

    /// "2 adicionados · 341 kcal"; `nil` antes do primeiro.
    public var resumoDosAdicionados: String? {
        guard !adicionados.isEmpty else { return nil }
        let kcal = adicionados.reduce(0) { $0 + $1.nutrientes.kcal }
        let rotulo = adicionados.count == 1 ? "adicionado" : "adicionados"
        return "\(adicionados.count) \(rotulo) · \(Formatadores.kcal(kcal)) kcal"
    }

    public func adicionar(_ quantidade: Quantidade) async {
        guard let selecionado, !salvando else { return }
        await obterMedidas?.lembrar(quantidade, de: selecionado.id)
        if let aoEscolher {
            aoEscolher(selecionado, quantidade)
            self.selecionado = nil
            concluido = true
            return
        }
        salvando = true
        defer { salvando = false }
        do {
            let item = try await registrarItens(selecionado, quantidade: quantidade, refeicao: refeicao, dia: dia)
            self.selecionado = nil
            adicionados.append(item)
            // Pronto para o próximo alimento.
            termo = ""
            resultados = []
            await carregarRecentes()
        } catch {
            Log.logger("registro").error("Falha ao registrar: \(error.localizedDescription, privacy: .public)")
            aviso = "Não deu para salvar. Tente de novo."
        }
    }

    private static func resultado(_ alimento: Alimento) -> Resultado {
        Resultado(
            alimento: alimento,
            nome: alimento.nome,
            fonte: alimento.fonte == .taco ? "TACO" : alimento.detalhe,
            kcal: Formatadores.kcal(alimento.porCemGramas.kcal)
        )
    }
}
