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
    /// Sem rede ou Open Food Facts fora: a busca segue só com a TACO.
    public private(set) var produtosIndisponiveis = false
    public private(set) var aviso: String?
    public private(set) var selecionado: Alimento?
    public var gramas = 100
    public private(set) var salvando = false
    /// Vira `true` depois de gravar; a tela fecha o sheet.
    public private(set) var concluido = false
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
    private let aoEscolher: (@MainActor (Alimento, Double) -> Void)?

    /// - Parameter aoEscolher: modo "escolher alimento" (editor de preset): devolve o alimento e as gramas sem gravar no diário.
    public init(
        dia: Date,
        refeicao: Refeicao,
        buscarAlimentos: BuscarAlimentos,
        porCodigoDeBarras: BuscarPorCodigoDeBarras,
        registrarItens: RegistrarItens,
        gerenciarPresets: GerenciarPresets,
        registrarPreset: RegistrarPreset,
        analise: AnaliseViewModel? = nil,
        aoEscolher: (@MainActor (Alimento, Double) -> Void)? = nil
    ) {
        self.dia = dia
        self.refeicao = refeicao
        self.buscarAlimentos = buscarAlimentos
        self.porCodigoDeBarras = porCodigoDeBarras
        self.registrarItens = registrarItens
        self.gerenciarPresets = gerenciarPresets
        self.registrarPreset = registrarPreset
        self.aoEscolher = aoEscolher
        self.analise = aoEscolher == nil ? analise : nil
        // Com IA, o sheet abre no Texto (o jeito mais rápido); sem ela, na Busca.
        modo = self.analise == nil ? .busca : .texto
    }

    /// Escolhendo um alimento para um preset: só a busca, sem gravar no diário.
    public var modoEscolha: Bool { aoEscolher != nil }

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
            escolheu(alimento)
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

    public func escolheu(_ alimento: Alimento) {
        if let trocando {
            analise?.trocou(trocando, por: alimento)
            desistiuDeTrocar()
            return
        }
        selecionado = alimento
        gramas = 100
    }

    public func desistiu() {
        selecionado = nil
    }

    public var kcalDoSelecionado: Double {
        (selecionado?.porCemGramas.kcal ?? 0) * Double(gramas) / 100
    }

    /// "Adicionar ao Almoço · 159 kcal"
    public var tituloDoBotao: String {
        let destino = modoEscolha ? "preset" : refeicao.titulo
        return "Adicionar ao \(destino) · \(Formatadores.kcal(kcalDoSelecionado)) kcal"
    }

    public func adicionar() async {
        guard let selecionado, !salvando else { return }
        if let aoEscolher {
            aoEscolher(selecionado, Double(gramas))
            concluido = true
            return
        }
        salvando = true
        defer { salvando = false }
        do {
            try await registrarItens(selecionado, gramas: Double(gramas), refeicao: refeicao, dia: dia)
            concluido = true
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
