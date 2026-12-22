import Core
import DesignSystem
import Domain
import PhotosUI
import SwiftUI

/// Modos Texto e Foto do sheet de registro: entrada → esqueleto → revisão.
struct AnaliseView: View {
    @Bindable var analise: AnaliseViewModel
    let registro: RegistroViewModel
    let modo: RegistroViewModel.Modo

    var body: some View {
        switch analise.estado {
        case .pronto:
            if modo == .foto { EntradaDeFoto(analise: analise) } else { EntradaDeTexto(analise: analise) }
        case let .analisando(inicio):
            ScrollView {
                AISkeleton(
                    linhas: 3,
                    enviado: analise.enviado,
                    inicio: inicio,
                    aoTentarDeNovo: { Task { await analise.tentarDeNovo() } },
                    aoBuscarManualmente: { registro.modo = .busca }
                )
                .padding(Spacing.s4)
            }
        case .revisao:
            RevisaoDaAnalise(analise: analise, registro: registro)
        case let .erro(mensagem):
            ContentUnavailableView {
                Label(mensagem, systemImage: "exclamationmark.triangle")
            } actions: {
                Button("Tentar de novo") { Task { await analise.tentarDeNovo() } }
                    .buttonStyle(.fit7Secundario)
                Button("Usar a Busca") {
                    analise.voltar()
                    registro.modo = .busca
                }
            }
            .frame(maxHeight: .infinity)
        }
    }
}

/// "95g arroz branco, 75g feijão preto…". O microfone do teclado dita (no aparelho, em português).
private struct EntradaDeTexto: View {
    @Bindable var analise: AnaliseViewModel
    @FocusState private var focado: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s3) {
            HStack(alignment: .bottom, spacing: Spacing.s2) {
                TextField("Ex.: 95g arroz, 75g feijão, 1 bife grelhado", text: $analise.texto, axis: .vertical)
                    .lineLimit(1 ... 6)
                    .focused($focado)
                    .submitLabel(.send)
                    .onSubmit { enviar() }
                    .font(Font.fit7.body)
                    .foregroundStyle(Color.fit7.textPrimary)
                    .padding(.vertical, Spacing.s3)
                    .padding(.leading, Spacing.s3)
                Button(action: enviar) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 30))
                        .frame(width: Metrics.touchMin, height: Metrics.touchMin)
                }
                .disabled(analise.texto.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("Analisar")
            }
            .background(Color.fit7.bgFill, in: .rect(cornerRadius: Radius.md, style: .continuous))
            Spacer()
        }
        .padding(.horizontal, Spacing.s4)
        .onAppear { focado = true }
    }

    private func enviar() {
        Task { await analise.enviouTexto() }
    }
}

/// Câmera do sistema ou galeria, com uma observação opcional ("feito na airfryer, sem óleo").
private struct EntradaDeFoto: View {
    @Bindable var analise: AnaliseViewModel
    @State private var abrindoCamera = false
    @State private var daGaleria: PhotosPickerItem?

    var body: some View {
        VStack(spacing: Spacing.s4) {
            TextField("Observação (opcional)", text: $analise.contextoDaFoto)
                .font(Font.fit7.body)
                .padding(.horizontal, Spacing.s3)
                .frame(minHeight: Metrics.touchMin)
                .background(Color.fit7.bgFill, in: .rect(cornerRadius: Radius.md, style: .continuous))
            Spacer()
            #if os(iOS)
            if CameraDoSistema.disponivel {
                Button {
                    abrindoCamera = true
                } label: {
                    Label("Tirar foto e analisar", systemImage: "camera.fill")
                }
                .buttonStyle(.fit7Primario)
            }
            #endif
            PhotosPicker(selection: $daGaleria, matching: .images) {
                Label("Escolher da galeria", systemImage: "photo.on.rectangle")
            }
            .buttonStyle(.fit7Secundario)
        }
        .padding(Spacing.s4)
        .onChange(of: daGaleria) { _, item in
            guard let item else { return }
            Task {
                daGaleria = nil
                guard let dados = try? await item.loadTransferable(type: Data.self), let jpeg = FotoParaIA.jpeg(de: dados) else { return }
                await analise.tirouFoto(jpeg)
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $abrindoCamera) {
            CameraDoSistema { imagem in
                abrindoCamera = false
                guard let imagem, let jpeg = FotoParaIA.jpeg(de: imagem) else { return }
                Task { await analise.tirouFoto(jpeg) }
            }
            .ignoresSafeArea()
        }
        #endif
    }
}

/// Itens sugeridos com stepper, aviso de estimado e o total. Grava só em "Adicionar".
private struct RevisaoDaAnalise: View {
    @Bindable var analise: AnaliseViewModel
    let registro: RegistroViewModel
    @State private var nomeDoPreset = ""
    @State private var nomeandoPreset = false

    var body: some View {
        List {
            Section {
                ForEach(analise.linhas) { linha in
                    linhaDoItem(linha)
                        .listRowBackground(Color.fit7.bgElevated)
                        .swipeActions {
                            Button("Remover", systemImage: "trash", role: .destructive) { analise.removeu(linha.id) }
                        }
                }
            } header: {
                VStack(alignment: .leading, spacing: Spacing.s1) {
                    if let enviado = analise.enviado {
                        Text(enviado)
                            .lineLimit(2)
                            .foregroundStyle(Color.fit7.textSecondary)
                    }
                    if let comparacao = analise.comparacao(refeicao: registro.refeicao) {
                        Label(comparacao, systemImage: "list.clipboard")
                            .monospacedDigit()
                            .foregroundStyle(Color.fit7.textPrimary)
                    }
                }
                .font(Font.fit7.footnote)
                .textCase(nil)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) {
            Button(analise.tituloDoBotao) {
                Task { await registro.adicionouDaAnalise() }
            }
            .buttonStyle(.fit7Primario)
            .disabled(!analise.podeAdicionar || analise.salvando)
            .padding(Spacing.s4)
            .background(Color.fit7.bgElevated)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Salvar como preset", systemImage: "bolt.badge.plus") {
                    nomeDoPreset = registro.refeicao.titulo
                    nomeandoPreset = true
                }
                .disabled(!analise.podeAdicionar)
            }
        }
        .alert("Salvar como preset", isPresented: $nomeandoPreset) {
            TextField("Nome", text: $nomeDoPreset)
            Button("Salvar") {
                Task { await analise.salvarComoPreset(nome: nomeDoPreset, refeicao: registro.refeicao) }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .task { await analise.carregarPlano() }
        .sheet(item: $analise.editando) { edicao in
            if let item = analise.item(edicao.id), let alimento = item.alimento {
                FolhaDeQuantidade(
                    titulo: item.nomeSugerido,
                    detalhe: alimento.nome,
                    porCemGramas: alimento.porCemGramas,
                    opcoes: edicao.opcoes,
                    botao: "Pronto"
                ) { quantidade in
                    Task { await analise.mudouQuantidade(edicao.id, para: quantidade) }
                }
                .presentationDetents([.medium, .large])
                .presentationBackground(Color.fit7.bgElevated)
            }
        }
    }

    private func linhaDoItem(_ linha: AnaliseViewModel.Linha) -> some View {
        HStack(spacing: Spacing.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(linha.nome)
                    .font(Font.fit7.callout)
                    .foregroundStyle(Color.fit7.textPrimary)
                    .lineLimit(2)
                if let aviso = linha.aviso {
                    Button(aviso) { registro.trocar(linha.id) }
                        .font(Font.fit7.caption)
                        .foregroundStyle(Color.fit7.warning)
                        .buttonStyle(.plain)
                        .accessibilityHint("Abre a busca para escolher o alimento")
                } else {
                    Text(linha.quantidade)
                        .font(Font.fit7.caption)
                        .monospacedDigit()
                        .foregroundStyle(Color.fit7.textSecondary)
                }
            }
            Spacer(minLength: Spacing.s2)
            Text(linha.kcal)
                .font(Font.fit7.kpiSmall)
                .monospacedDigit()
                .contentTransition(.numericText())
                .frame(minWidth: 40, alignment: .trailing)
                .accessibilityLabel(linha.kcal == "—" ? "Sem quilocalorias" : "\(linha.kcal) quilocalorias")
        }
        .frame(minHeight: Metrics.touchMin)
        .contentShape(.rect)
        // Tocar na linha abre a quantidade: gramas ou medida caseira.
        .onTapGesture { Task { await analise.tocouQuantidade(linha.id) } }
        .accessibilityAction(named: "Mudar quantidade") { Task { await analise.tocouQuantidade(linha.id) } }
    }
}

#if DEBUG
/// IA, TACO e repositórios de mentira, com a revisão do canvas.
private struct ExemploDeAnalise: AnalisadorDeRefeicao, CasadorDeAlimentos, AlimentoRepository, PresetRepository {
    static let alimentos = [
        "Arroz branco cozido": Alimento(
            id: "taco:3", fonte: .taco, nome: "Arroz, tipo 1, cozido", detalhe: "Cereais",
            porCemGramas: Nutrientes(kcal: 128, proteina: 2.5, carboidrato: 28.1, gordura: 0.2)
        ),
        "Feijão preto cozido": Alimento(
            id: "taco:567", fonte: .taco, nome: "Feijão, preto, cozido", detalhe: "Leguminosas",
            porCemGramas: Nutrientes(kcal: 77, proteina: 4.5, carboidrato: 14, gordura: 0.5)
        ),
        "Frango à milanesa": Alimento(
            id: "taco:999", fonte: .taco, nome: "Frango, empanado", detalhe: "Carnes",
            porCemGramas: Nutrientes(kcal: 240, proteina: 18, carboidrato: 12, gordura: 13)
        ),
    ]

    func analisar(texto _: String) async throws -> [ItemSugerido] {
        try await Task.sleep(for: .seconds(1))
        return [
            ItemSugerido(nome: "Arroz branco cozido", preparo: nil, gramas: 95, confianca: 0.92),
            ItemSugerido(nome: "Feijão preto cozido", preparo: nil, gramas: 75, confianca: 0.88),
            ItemSugerido(nome: "Frango à milanesa", preparo: nil, gramas: 170, confianca: 0.41),
            ItemSugerido(nome: "Molho da casa", preparo: nil, gramas: 30, confianca: 0.7),
        ]
    }

    func analisar(foto _: Data, contexto _: String?) async throws -> [ItemSugerido] { try await analisar(texto: "") }
    func melhorCorrespondencia(_ nome: String) async throws -> Alimento? { Self.alimentos[nome] }
    func buscar(_: String, limite _: Int) async throws -> [Alimento] { Array(Self.alimentos.values) }
    func alimento(id: Alimento.ID) async throws -> Alimento? { Self.alimentos.values.first { $0.id == id } }
    func todos() async throws -> [Preset] { [] }
    func salvar(_: Preset) async throws {}
    func remover(id _: Preset.ID) async throws {}

    @MainActor
    static func registro() -> RegistroViewModel {
        let exemplo = ExemploDeAnalise()
        let registros = RegistrosDeExemplo()
        let analise = AnaliseViewModel(
            analisar: AnalisarRefeicao(analisador: exemplo, casador: exemplo),
            registrar: RegistrarRevisao(registros: registros),
            presets: GerenciarPresets(presets: exemplo)
        )
        analise.texto = "95g arroz branco, 75g feijão preto, 170g frango à milanesa, molho da casa"
        return RegistroViewModel(
            dia: Date(),
            refeicao: .almoco,
            buscarAlimentos: BuscarAlimentos(base: exemplo, produtos: nil),
            porCodigoDeBarras: BuscarPorCodigoDeBarras(produtos: nil),
            registrarItens: RegistrarItens(registros: registros),
            gerenciarPresets: GerenciarPresets(presets: exemplo),
            registrarPreset: RegistrarPreset(registros: registros),
            analise: analise
        )
    }
}

/// Diário que não guarda nada.
private struct RegistrosDeExemplo: RegistroRepository {
    func itens(de _: Date, ate _: Date) async throws -> [ItemRegistrado] { [] }
    func salvar(_: [ItemRegistrado]) async throws {}
    func remover(id _: ItemRegistrado.ID) async throws {}
}

#Preview("Revisão da IA") {
    let registro = ExemploDeAnalise.registro()
    PreviewTemas {
        RegistroView(viewModel: registro)
            .frame(height: 800)
            .task { await registro.analise?.enviouTexto() }
    }
}

#Preview("Texto") {
    PreviewTemas {
        RegistroView(viewModel: ExemploDeAnalise.registro())
            .frame(height: 600)
    }
}
#endif
