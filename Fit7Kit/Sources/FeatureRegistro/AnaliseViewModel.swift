import Core
import Domain
import Foundation
import Observation
import OSLog

/// Texto ou foto → revisão → registro. A IA só sugere; nada é gravado antes de "Adicionar" (regra 4).
@MainActor
@Observable
public final class AnaliseViewModel {
    public enum Estado: Equatable {
        case pronto
        case analisando(inicio: Date)
        case revisao
        case erro(String)
    }

    /// Uma linha da revisão, já formatada.
    public struct Linha: Identifiable, Sendable {
        public let id: UUID
        public let nome: String
        /// "95 g" ou "1½ × Colher de arroz cheia · 68 g".
        public let quantidade: String
        public let kcal: String
        /// "Estimado · trocar" ou "Escolha o alimento"; `nil` quando casou com confiança.
        public let aviso: String?
    }

    public private(set) var estado: Estado = .pronto
    public var texto = ""
    public var contextoDaFoto = ""
    /// O que foi enviado, para o cabeçalho da revisão ("“95g arroz…”" ou "Foto").
    public private(set) var enviado: String?
    public private(set) var itens: [ItemEmRevisao] = []
    public private(set) var salvando = false
    /// Preset do plano da nutri para a refeição de destino, para comparar.
    private var planoDaRefeicao: [Refeicao: Preset] = [:]

    private let analisar: AnalisarRefeicao
    private let registrar: RegistrarRevisao
    private let presets: GerenciarPresets
    private let obterMedidas: ObterMedidas?
    private var ultimaFoto: Data?
    /// Item cuja quantidade está aberta na folha, com as medidas dele.
    public struct EdicaoDeQuantidade: Identifiable, Sendable {
        public let id: ItemEmRevisao.ID
        public let opcoes: OpcoesDeQuantidade
    }

    public var editando: EdicaoDeQuantidade?

    public init(analisar: AnalisarRefeicao, registrar: RegistrarRevisao, presets: GerenciarPresets, obterMedidas: ObterMedidas? = nil) {
        self.analisar = analisar
        self.registrar = registrar
        self.presets = presets
        self.obterMedidas = obterMedidas
    }

    // MARK: Eventos

    public func enviouTexto() async {
        let texto = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !texto.isEmpty else { return }
        enviado = "\u{201C}\(texto)\u{201D}"
        ultimaFoto = nil
        await executar { try await self.analisar(texto: texto) }
    }

    /// - Parameter jpeg: já reduzida para até 1024 px.
    public func tirouFoto(_ jpeg: Data) async {
        enviado = contextoDaFoto.isEmpty ? "Foto" : "Foto · \(contextoDaFoto)"
        ultimaFoto = jpeg
        let contexto = contextoDaFoto.isEmpty ? nil : contextoDaFoto
        await executar { try await self.analisar(foto: jpeg, contexto: contexto) }
    }

    public func tentarDeNovo() async {
        if let ultimaFoto {
            await tirouFoto(ultimaFoto)
        } else {
            await enviouTexto()
        }
    }

    public func voltar() {
        estado = .pronto
        itens = []
    }

    /// Abre a folha de quantidade do item: medidas do alimento, começando na quantidade dele.
    public func tocouQuantidade(_ id: ItemEmRevisao.ID) async {
        guard let item = itens.first(where: { $0.id == id }), let alimento = item.alimento else { return }
        let atual = item.quantidade ?? .gramas(item.gramas)
        let extras = ([item.quantidade?.medida, alimento.porcao] as [Medida?]).compactMap(\.self)
        let opcoes = await obterMedidas?(alimentoID: alimento.id, extras: extras, atual: atual)
            ?? OpcoesDeQuantidade(medidas: extras, inicial: atual)
        editando = EdicaoDeQuantidade(id: id, opcoes: opcoes)
    }

    public func fechouQuantidade() {
        editando = nil
    }

    public func mudouQuantidade(_ id: ItemEmRevisao.ID, para quantidade: Quantidade) async {
        editando = nil
        guard let indice = itens.firstIndex(where: { $0.id == id }) else { return }
        itens[indice].mudar(para: quantidade)
        await obterMedidas?.lembrar(quantidade, de: itens[indice].alimento?.id)
    }

    public func item(_ id: ItemEmRevisao.ID) -> ItemEmRevisao? {
        itens.first { $0.id == id }
    }

    public func removeu(_ id: ItemEmRevisao.ID) {
        itens.removeAll { $0.id == id }
        if itens.isEmpty { estado = .pronto }
    }

    /// A pessoa escolheu na Busca o alimento certo para um item.
    public func trocou(_ id: ItemEmRevisao.ID, por alimento: Alimento) {
        guard let indice = itens.firstIndex(where: { $0.id == id }) else { return }
        itens[indice].trocar(por: alimento)
    }

    /// Grava na refeição. Devolve `true` se gravou.
    public func adicionar(refeicao: Refeicao, dia: Date) async -> Bool {
        guard podeAdicionar, !salvando else { return false }
        salvando = true
        defer { salvando = false }
        do {
            try await registrar(itens, refeicao: refeicao, dia: dia)
            return true
        } catch {
            Log.logger("analise").error("Falha ao gravar a revisão: \(error.localizedDescription, privacy: .public)")
            estado = .erro("Não deu para salvar. Tente de novo.")
            return false
        }
    }

    /// Guarda a revisão como preset manual (ex.: uma refeição que se repete).
    public func salvarComoPreset(nome: String, refeicao: Refeicao) async {
        let itensDoPreset = itens.compactMap { item in item.alimento.map { ItemDoPreset(alimento: $0, gramas: item.gramas) } }
        guard !itensDoPreset.isEmpty else { return }
        try? await presets.salvar(Preset(nome: nome, refeicaoPadrao: refeicao, itens: itensDoPreset))
    }

    /// Carrega o preset do plano da nutri de cada refeição (o primeiro, que aparece no Diário).
    public func carregarPlano() async {
        let doPlano = await ((try? presets.todos()) ?? []).filter { $0.origem == .planoNutri && $0.mostrarNoDiario }
        planoDaRefeicao = Dictionary(doPlano.compactMap { preset in preset.refeicaoPadrao.map { ($0, preset) } }) { primeiro, _ in
            primeiro
        }
    }

    // MARK: Tela

    public var linhas: [Linha] {
        itens.map { item in
            Linha(
                id: item.id,
                nome: item.nomeSugerido,
                quantidade: Formatadores.quantidade(
                    numero: item.quantidade?.numero ?? item.gramas,
                    medida: item.quantidade?.medida?.nome,
                    gramas: item.gramas
                ),
                kcal: item.alimento == nil ? "—" : Formatadores.kcal(item.nutrientes.kcal),
                aviso: item.alimento == nil ? "Escolha o alimento" : (item.estimado ? "Estimado · trocar" : nil)
            )
        }
    }

    /// Todos os itens precisam de alimento da base: kcal nunca vem da IA.
    public var podeAdicionar: Bool {
        !itens.isEmpty && itens.allSatisfy { $0.alimento != nil }
    }

    /// "Adicionar · 588 kcal": soma das linhas como aparecem, para o total bater com o que se vê.
    public var tituloDoBotao: String {
        guard podeAdicionar else { return "Escolha os alimentos marcados" }
        let total = itens.reduce(0) { $0 + $1.nutrientes.kcal.rounded() }
        return "Adicionar · \(Formatadores.kcal(total)) kcal"
    }

    /// "Mesmas kcal do plano · −16 g de proteína", quando há plano para a refeição.
    public func comparacao(refeicao: Refeicao) -> String? {
        guard podeAdicionar, let plano = planoDaRefeicao[refeicao] else { return nil }
        return CompararComPlano()(itens, com: plano).mensagem
    }

    // MARK: Privado

    private func executar(_ analise: @escaping () async throws -> [ItemEmRevisao]) async {
        estado = .analisando(inicio: Date())
        do {
            let resultado = try await analise()
            itens = resultado
            estado = resultado.isEmpty ? .erro("Nenhum alimento reconhecido. Descreva de outro jeito ou use a Busca.") : .revisao
        } catch let erro as ErroDeAnalise {
            estado = .erro(Self.mensagem(erro))
        } catch {
            estado = .erro(Self.mensagem(.servidor))
        }
    }

    static func mensagem(_ erro: ErroDeAnalise) -> String {
        switch erro {
        case .semConexao: "Sem conexão. A Busca funciona offline."
        case .limiteDiario: "Limite de análises de hoje atingido. Use a Busca ou os presets."
        case .aparelhoNaoSuportado: "A análise por IA precisa de um iPhone (não roda no simulador)."
        case .iaOcupada: "A IA está ocupada agora. Tente de novo em instantes ou use a Busca."
        case .servidor: "A análise não respondeu. Tente de novo ou use a Busca."
        }
    }
}
