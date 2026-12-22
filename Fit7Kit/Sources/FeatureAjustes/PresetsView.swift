import Core
import DesignSystem
import Domain
import SwiftUI

/// Ajustes › Presets: lista simples; tocar abre o editor, "+" cria um novo.
public struct PresetsView: View {
    @State private var viewModel: PresetsViewModel
    private let escolherAlimento: EscolherAlimento

    public init(viewModel: PresetsViewModel, escolherAlimento: EscolherAlimento) {
        _viewModel = State(initialValue: viewModel)
        self.escolherAlimento = escolherAlimento
    }

    public var body: some View {
        List {
            ForEach(viewModel.presets) { preset in
                NavigationLink {
                    PresetEditorView(preset: preset, viewModel: viewModel, escolherAlimento: escolherAlimento) { salvo in
                        Task { await viewModel.salvou(salvo) }
                    } aoApagar: {
                        Task { await viewModel.apagou(preset.id) }
                    }
                } label: {
                    LabeledContent(preset.nome, value: PresetsViewModel.kcal(preset))
                        .monospacedDigit()
                }
                .listRowBackground(Color.fit7.bgSurface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.fit7.bgBase)
        .overlay {
            if viewModel.carregou, viewModel.presets.isEmpty {
                ContentUnavailableView(
                    "Nenhum preset",
                    systemImage: "bolt",
                    description: Text("Um preset registra uma refeição inteira com um toque.")
                )
            }
        }
        .navigationTitle("Presets")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                NavigationLink {
                    PresetEditorView(preset: Preset(nome: ""), viewModel: viewModel, escolherAlimento: escolherAlimento) { salvo in
                        Task { await viewModel.salvou(salvo) }
                    } aoApagar: {}
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Novo preset")
            }
        }
        .task { await viewModel.aoAparecer() }
    }
}

/// Pede ao app para abrir a busca de alimentos e devolve o escolhido (a busca mora em outra feature).
public struct EscolherAlimento {
    public let abrir: @MainActor (@escaping @MainActor (Alimento, Quantidade) -> Void) -> Void

    public init(_ abrir: @escaping @MainActor (@escaping @MainActor (Alimento, Quantidade) -> Void) -> Void) {
        self.abrir = abrir
    }
}

/// Editor de preset: nome, refeição, mostrar no Diário e itens em gramas ou medida caseira.
struct PresetEditorView: View {
    @State private var preset: Preset
    @State private var editando: EdicaoDoItem?
    private let viewModel: PresetsViewModel
    private let escolherAlimento: EscolherAlimento
    private let aoSalvar: (Preset) -> Void
    private let aoApagar: () -> Void
    @Environment(\.dismiss) private var dismiss

    /// Item com a folha de quantidade aberta.
    struct EdicaoDoItem: Identifiable {
        let id: ItemDoPreset.ID
        let opcoes: OpcoesDeQuantidade
    }

    init(
        preset: Preset,
        viewModel: PresetsViewModel,
        escolherAlimento: EscolherAlimento,
        aoSalvar: @escaping (Preset) -> Void,
        aoApagar: @escaping () -> Void
    ) {
        _preset = State(initialValue: preset)
        self.viewModel = viewModel
        self.escolherAlimento = escolherAlimento
        self.aoSalvar = aoSalvar
        self.aoApagar = aoApagar
    }

    var body: some View {
        Form {
            Section {
                TextField("Nome", text: $preset.nome)
                    .font(Font.fit7.headline)
                VStack(alignment: .leading, spacing: Spacing.s1) {
                    KPIValue(Formatadores.kcal(preset.total.kcal), unidade: "kcal", tamanho: .medium)
                    Text(PresetsViewModel.macros(preset.total))
                        .font(Font.fit7.caption2)
                        .monospacedDigit()
                        .foregroundStyle(Color.fit7.textSecondary)
                }
            }
            .listRowBackground(Color.fit7.bgSurface)

            Section {
                Picker("Refeição", selection: $preset.refeicaoPadrao) {
                    Text("Pelo horário").tag(Refeicao?.none)
                    ForEach(Refeicao.allCases, id: \.self) { refeicao in
                        Text(refeicao.titulo).tag(Refeicao?.some(refeicao))
                    }
                }
                Toggle("Mostrar no Diário", isOn: $preset.mostrarNoDiario)
            }
            .listRowBackground(Color.fit7.bgSurface)

            Section {
                ForEach($preset.itens) { $item in
                    VStack(alignment: .leading, spacing: Spacing.s2) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.nome)
                                    .font(Font.fit7.callout)
                                    .lineLimit(2)
                                subtitulo(item)
                            }
                            Spacer(minLength: Spacing.s2)
                            Text(Formatadores.kcal(item.nutrientes.kcal))
                                .font(Font.fit7.kpiSmall)
                                .monospacedDigit()
                        }
                        .contentShape(.rect)
                        // Tocar abre a quantidade: gramas ou medida caseira (plano, IBGE).
                        .onTapGesture { abrirQuantidade(item) }
                        .accessibilityAction(named: "Mudar quantidade") { abrirQuantidade(item) }
                        if !item.trocas.isEmpty {
                            SwapChips(item.trocas.map {
                                SwapChips.Troca(nome: $0.nome, gramas: $0.gramas.map { "\(Formatadores.gramas($0)) g" } ?? $0.medida)
                            })
                        }
                    }
                }
                .onDelete { preset.itens.remove(atOffsets: $0) }
                Button("Adicionar alimento", systemImage: "plus") {
                    escolherAlimento.abrir { alimento, quantidade in
                        var item = ItemDoPreset(alimento: alimento, gramas: quantidade.gramas)
                        item.quantidade = quantidade.medida == nil ? nil : quantidade
                        preset.itens.append(item)
                    }
                }
            }
            .listRowBackground(Color.fit7.bgSurface)

            if preset.origem == .manual, !preset.nome.isEmpty {
                Section {
                    Button("Apagar preset", role: .destructive) {
                        aoApagar()
                        dismiss()
                    }
                }
                .listRowBackground(Color.fit7.bgSurface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.fit7.bgBase)
        .navigationTitle(preset.nome.isEmpty ? "Novo preset" : preset.nome)
        .sheet(item: $editando) { edicao in
            if let item = preset.itens.first(where: { $0.id == edicao.id }) {
                FolhaDeQuantidade(
                    titulo: item.nome,
                    detalhe: item.medida == nil ? "Preset" : "Plano da nutri",
                    porCemGramas: item.porCemGramas,
                    opcoes: edicao.opcoes,
                    botao: "Pronto"
                ) { quantidade in
                    mudar(edicao.id, para: quantidade)
                }
                .presentationDetents([.medium, .large])
                .presentationBackground(Color.fit7.bgElevated)
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Salvar") {
                    aoSalvar(preset)
                    dismiss()
                }
                .disabled(preset.nome.trimmingCharacters(in: .whitespaces).isEmpty || preset.itens.isEmpty)
            }
        }
    }

    /// Quantidade do item ("2 Colher(es) de arroz cheia(s) · 90 g") ou o aviso de kcal estimada
    /// (nome do plano que não casou com a TACO).
    @ViewBuilder private func subtitulo(_ item: ItemDoPreset) -> some View {
        if item.estimado {
            Label("Estimado", systemImage: "exclamationmark.circle")
                .font(Font.fit7.caption)
                .foregroundStyle(Color.fit7.warning)
        } else {
            Text(Formatadores.quantidade(
                numero: item.quantidade?.numero ?? item.gramas,
                medida: item.quantidade?.medida?.nome,
                gramas: item.gramas
            ))
            .font(Font.fit7.caption)
            .monospacedDigit()
            .foregroundStyle(Color.fit7.textSecondary)
        }
    }

    private func abrirQuantidade(_ item: ItemDoPreset) {
        Task { editando = await EdicaoDoItem(id: item.id, opcoes: viewModel.opcoes(para: item)) }
    }

    private func mudar(_ id: ItemDoPreset.ID, para quantidade: Quantidade) {
        editando = nil
        guard let indice = preset.itens.firstIndex(where: { $0.id == id }) else { return }
        preset.itens[indice].gramas = quantidade.gramas
        preset.itens[indice].quantidade = quantidade.medida == nil ? nil : quantidade
        let item = preset.itens[indice]
        Task { await viewModel.lembrar(quantidade, de: item) }
    }
}

#if DEBUG
private actor PresetsDeExemplo: PresetRepository {
    var guardados = [
        Preset(nome: "Café Padrão", refeicaoPadrao: .cafeDaManha, itens: [
            ItemDoPreset(
                nome: "Pão francês",
                alimentoID: nil,
                gramas: 50,
                porCemGramas: .init(kcal: 300, proteina: 8, carboidrato: 58, gordura: 3)
            ),
            ItemDoPreset(
                nome: "Ovo mexido",
                alimentoID: nil,
                gramas: 100,
                porCemGramas: .init(kcal: 240, proteina: 15, carboidrato: 1, gordura: 19)
            ),
        ]),
        Preset(nome: "Lanche Whey", refeicaoPadrao: .lanche, itens: [
            ItemDoPreset(
                nome: "Whey protein isolado",
                alimentoID: nil,
                gramas: 30,
                porCemGramas: .init(kcal: 400, proteina: 85, carboidrato: 5, gordura: 3)
            ),
        ]),
    ]

    func todos() async throws -> [Preset] { guardados }
    func salvar(_ preset: Preset) async throws {
        guardados.removeAll { $0.id == preset.id }
        guardados.append(preset)
    }

    func remover(id: Preset.ID) async throws { guardados.removeAll { $0.id == id } }
}

#Preview {
    PreviewTemas {
        NavigationStack {
            PresetsView(
                viewModel: PresetsViewModel(gerenciar: GerenciarPresets(presets: PresetsDeExemplo())),
                escolherAlimento: EscolherAlimento { _ in }
            )
        }
        .frame(height: 420)
    }
}
#endif
