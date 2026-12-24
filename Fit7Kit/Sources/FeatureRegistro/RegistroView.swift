import Core
import DesignSystem
import Domain
import SwiftUI

/// Sheet de registro: Texto e Foto (IA com revisão), Busca (TACO, produtos, código de barras) e Presets.
public struct RegistroView: View {
    @State private var viewModel: RegistroViewModel
    @State private var lendoCodigo = false
    @FocusState private var buscaFocada: Bool
    @Environment(\.dismiss) private var dismiss

    public init(viewModel: RegistroViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.s4) {
                if viewModel.modoEscolha {
                    busca
                } else if viewModel.trocando != nil {
                    trocandoItem
                    busca
                } else {
                    SegmentedPills(RegistroViewModel.Modo.allCases.map { ($0, $0.titulo) }, selecao: $viewModel.modo)
                        .padding(.horizontal, Spacing.s4)
                    conteudo
                }
            }
            .padding(.top, Spacing.s2)
            .background(Color.fit7.bgElevated)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    if viewModel.modoEscolha {
                        Text("Adicionar ao preset").font(Font.fit7.headline)
                    } else {
                        seletorDeRefeicao
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    if viewModel.adicionados.isEmpty {
                        Button("Fechar") { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if !viewModel.adicionados.isEmpty {
                        Button("Concluir") { dismiss() }
                            .fontWeight(.semibold)
                    }
                }
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }
        .presentationDetents([.large])
        .sheet(item: $viewModel.selecionado) { alimento in
            folhaDeQuantidade(alimento)
        }
        .onChange(of: viewModel.concluido) { _, concluido in
            if concluido { dismiss() }
        }
        .sensoryFeedback(.success, trigger: viewModel.concluido)
        .sensoryFeedback(.success, trigger: viewModel.adicionados.count)
        .onChange(of: viewModel.adicionados.count) { buscaFocada = true }
        #if os(iOS)
        .sheet(isPresented: $lendoCodigo) { leitor }
        #endif
    }

    @ViewBuilder private var conteudo: some View {
        switch viewModel.modo {
        case .busca:
            busca
        case .texto, .foto:
            if let analise = viewModel.analise {
                AnaliseView(analise: analise, registro: viewModel, modo: viewModel.modo)
            } else {
                ContentUnavailableView(
                    "Análise por IA indisponível",
                    systemImage: "sparkles",
                    description: Text("Use a Busca ou os presets.")
                )
                .frame(maxHeight: .infinity)
            }
        case .presets:
            listaDePresets
        }
    }

    private var busca: some View {
        VStack(alignment: .leading, spacing: Spacing.s3) {
            campoDeBusca
                .padding(.horizontal, Spacing.s4)
            if let aviso = viewModel.aviso {
                StatusBadge(aviso, icone: "exclamationmark.triangle", tipo: .atencao)
                    .padding(.horizontal, Spacing.s4)
            } else if let resumo = viewModel.resumoDosAdicionados {
                StatusBadge(resumo, icone: "checkmark", tipo: .positivo)
                    .padding(.horizontal, Spacing.s4)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: resumo)
            } else if viewModel.produtosIndisponiveis {
                StatusBadge("Sem conexão: só a TACO", icone: "wifi.slash", tipo: .neutro)
                    .padding(.horizontal, Spacing.s4)
            }
            let mostrandoRecentes = viewModel.termo.isEmpty && !viewModel.recentes.isEmpty
            List {
                Section {
                    ForEach(mostrandoRecentes ? viewModel.recentes : viewModel.resultados) { resultado in
                        Button { Task { await viewModel.escolheu(resultado.alimento) } } label: {
                            linha(resultado)
                        }
                        .listRowBackground(
                            viewModel.selecionado?.id == resultado.id ? Color.fit7.bgFillPressed : Color.fit7.bgElevated
                        )
                    }
                } header: {
                    if mostrandoRecentes {
                        Text("Recentes")
                            .font(Font.fit7.footnote)
                            .foregroundStyle(Color.fit7.textSecondary)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
        }
        .task { await viewModel.carregarRecentes() }
        .task(id: viewModel.termo) {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            await viewModel.buscar()
        }
        .onAppear { buscaFocada = true }
    }

    /// Busca aberta por "Estimado · trocar": o alimento escolhido substitui o da revisão.
    private var trocandoItem: some View {
        HStack {
            Text("Escolha o alimento certo")
                .font(Font.fit7.subheadline)
                .foregroundStyle(Color.fit7.textSecondary)
            Spacer()
            Button("Voltar à revisão") { viewModel.desistiuDeTrocar() }
                .font(Font.fit7.subheadline)
        }
        .padding(.horizontal, Spacing.s4)
    }

    private var listaDePresets: some View {
        List(viewModel.presets) { preset in
            Button {
                Task { await viewModel.escolheuPreset(preset) }
            } label: {
                HStack {
                    Image(systemName: "bolt.fill").foregroundStyle(Color.fit7.textSecondary)
                    Text(preset.nome)
                        .font(Font.fit7.callout)
                        .foregroundStyle(Color.fit7.textPrimary)
                    Spacer()
                    Text("\(Formatadores.kcal(preset.total.kcal)) kcal")
                        .font(Font.fit7.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.fit7.textSecondary)
                }
                .frame(minHeight: Metrics.touchMin)
                .contentShape(.rect)
            }
            .listRowBackground(Color.fit7.bgElevated)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay {
            if viewModel.presets.isEmpty {
                ContentUnavailableView(
                    "Nenhum preset ainda",
                    systemImage: "bolt",
                    description: Text("Crie em Ajustes › Presets.")
                )
            }
        }
        .task { await viewModel.carregarPresets() }
    }

    private var campoDeBusca: some View {
        HStack(spacing: Spacing.s2) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.fit7.textSecondary)
            TextField("Buscar alimento", text: $viewModel.termo)
                .focused($buscaFocada)
                .autocorrectionDisabled()
                .submitLabel(.search)
            #if os(iOS)
            if LeitorDeCodigoDeBarras.disponivel {
                Button { lendoCodigo = true } label: {
                    Image(systemName: "barcode.viewfinder")
                        .frame(width: Metrics.touchMin, height: Metrics.touchMin)
                }
                .accessibilityLabel("Ler código de barras")
            }
            #endif
        }
        .font(Font.fit7.body)
        .foregroundStyle(Color.fit7.textPrimary)
        .padding(.leading, Spacing.s3)
        .frame(minHeight: Metrics.touchMin)
        .background(Color.fit7.bgFill, in: .rect(cornerRadius: Radius.md, style: .continuous))
    }

    /// Quantidade em gramas ou medida caseira (IBGE, rótulo), com a kcal da escolha.
    @ViewBuilder private func folhaDeQuantidade(_ alimento: Alimento) -> some View {
        if let opcoes = viewModel.opcoes {
            FolhaDeQuantidade(
                titulo: alimento.nome,
                detalhe: alimento.fonte == .taco ? "TACO" : alimento.detalhe,
                porCemGramas: alimento.porCemGramas,
                opcoes: opcoes,
                botao: viewModel.tituloDoBotao
            ) { quantidade in
                Task { await viewModel.adicionar(quantidade) }
            }
            .presentationDetents([.medium, .large])
            .presentationBackground(Color.fit7.bgElevated)
        }
    }

    #if os(iOS)
    private var leitor: some View {
        LeitorDeCodigoDeBarras { codigo in
            lendoCodigo = false
            Task { await viewModel.leuCodigoDeBarras(codigo) }
        }
        .ignoresSafeArea()
    }
    #endif
}

extension RegistroView {
    private func linha(_ resultado: RegistroViewModel.Resultado) -> some View {
        HStack(spacing: Spacing.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(resultado.nome)
                    .font(Font.fit7.callout)
                    .foregroundStyle(Color.fit7.textPrimary)
                    .lineLimit(2)
                Text(resultado.fonte)
                    .font(Font.fit7.caption)
                    .foregroundStyle(Color.fit7.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.s2)
            Text("\(resultado.kcal) kcal")
                .font(Font.fit7.subheadline)
                .monospacedDigit()
                .foregroundStyle(Color.fit7.textSecondary)
        }
        .frame(minHeight: Metrics.touchMin)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Toque para escolher a quantidade.")
    }

    private var seletorDeRefeicao: some View {
        Menu {
            Picker("Refeição", selection: $viewModel.refeicao) {
                ForEach(Refeicao.allCases, id: \.self) { refeicao in
                    Text(refeicao.titulo).tag(refeicao)
                }
            }
        } label: {
            HStack(spacing: Spacing.s1) {
                Text(viewModel.refeicao.titulo)
                Image(systemName: "chevron.down").imageScale(.small)
            }
            .font(Font.fit7.headline)
            .foregroundStyle(Color.fit7.textPrimary)
        }
        .accessibilityLabel("Refeição: \(viewModel.refeicao.titulo)")
    }
}

#if DEBUG
private struct BaseDeExemplo: AlimentoRepository {
    let alimentos = [
        Alimento(
            id: "taco:410",
            fonte: .taco,
            nome: "Frango, peito, sem pele, grelhado",
            detalhe: "Carnes",
            porCemGramas: Nutrientes(kcal: 159, proteina: 32, carboidrato: 0, gordura: 2.5)
        ),
        Alimento(
            id: "taco:409",
            fonte: .taco,
            nome: "Frango, peito, sem pele, cozido",
            detalhe: "Carnes",
            porCemGramas: Nutrientes(kcal: 163, proteina: 31.5, carboidrato: 0, gordura: 3.2)
        ),
    ]

    func buscar(_: String, limite _: Int) async throws -> [Alimento] { alimentos }
    func alimento(id: Alimento.ID) async throws -> Alimento? { alimentos.first { $0.id == id } }
}

private actor SemRegistro: RegistroRepository {
    func itens(de _: Date, ate _: Date) async throws -> [ItemRegistrado] { [] }
    func salvar(_: [ItemRegistrado]) async throws {}
    func remover(id _: ItemRegistrado.ID) async throws {}
}

private struct SemPresets: PresetRepository {
    func todos() async throws -> [Preset] { [] }
    func salvar(_: Preset) async throws {}
    func remover(id _: Preset.ID) async throws {}
}

#Preview {
    let viewModel = RegistroViewModel(
        dia: Date(),
        refeicao: .almoco,
        buscarAlimentos: BuscarAlimentos(base: BaseDeExemplo(), produtos: nil),
        porCodigoDeBarras: BuscarPorCodigoDeBarras(produtos: nil),
        registrarItens: RegistrarItens(registros: SemRegistro()),
        gerenciarPresets: GerenciarPresets(presets: SemPresets()),
        registrarPreset: RegistrarPreset(registros: SemRegistro())
    )
    viewModel.termo = "frango"
    return RegistroView(viewModel: viewModel)
        .preferredColorScheme(.dark)
}
#endif
