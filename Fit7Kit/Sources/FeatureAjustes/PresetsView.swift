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
                    PresetEditorView(preset: preset, escolherAlimento: escolherAlimento) { salvo in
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
                    PresetEditorView(preset: Preset(nome: ""), escolherAlimento: escolherAlimento) { salvo in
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
    public let abrir: @MainActor (@escaping @MainActor (Alimento, Double) -> Void) -> Void

    public init(_ abrir: @escaping @MainActor (@escaping @MainActor (Alimento, Double) -> Void) -> Void) {
        self.abrir = abrir
    }
}

/// Editor de preset: nome, refeição, mostrar no Diário e itens com gramas.
struct PresetEditorView: View {
    @State private var preset: Preset
    private let escolherAlimento: EscolherAlimento
    private let aoSalvar: (Preset) -> Void
    private let aoApagar: () -> Void
    @Environment(\.dismiss) private var dismiss

    init(
        preset: Preset,
        escolherAlimento: EscolherAlimento,
        aoSalvar: @escaping (Preset) -> Void,
        aoApagar: @escaping () -> Void
    ) {
        _preset = State(initialValue: preset)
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
                            Spacer()
                            GramStepper(valor: gramas($item), aoZerar: { remover(item.id) })
                        }
                        if !item.trocas.isEmpty {
                            SwapChips(item.trocas.map {
                                SwapChips.Troca(nome: $0.nome, gramas: $0.gramas.map { "\(Formatadores.gramas($0)) g" } ?? $0.medida)
                            })
                        }
                    }
                }
                .onDelete { preset.itens.remove(atOffsets: $0) }
                Button("Adicionar alimento", systemImage: "plus") {
                    escolherAlimento.abrir { alimento, gramas in
                        preset.itens.append(ItemDoPreset(alimento: alimento, gramas: gramas))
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

    /// Medida da nutri ou o aviso de kcal estimada (nome do plano que não casou com a TACO).
    @ViewBuilder private func subtitulo(_ item: ItemDoPreset) -> some View {
        if item.estimado {
            Label("Estimado", systemImage: "exclamationmark.circle")
                .font(Font.fit7.caption)
                .foregroundStyle(Color.fit7.warning)
        } else if let medida = item.medida {
            Text(medida)
                .font(Font.fit7.caption)
                .foregroundStyle(Color.fit7.textSecondary)
        }
    }

    private func gramas(_ item: Binding<ItemDoPreset>) -> Binding<Int> {
        Binding(
            get: { Int(item.wrappedValue.gramas.rounded()) },
            set: { item.wrappedValue.gramas = Double($0) }
        )
    }

    private func remover(_ id: ItemDoPreset.ID) {
        preset.itens.removeAll { $0.id == id }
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
