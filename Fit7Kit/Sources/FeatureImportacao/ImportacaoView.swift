import Core
import DesignSystem
import Domain
import SwiftUI

/// PDF ou imagem da nutricionista (Compartilhar › Fit7 ou Ajustes › Nutricionista): lê no aparelho,
/// mostra o que encontrou e só grava depois da confirmação.
public struct ImportacaoView: View {
    @State private var viewModel: ImportacaoViewModel
    private let aoConcluir: () -> Void
    @Environment(\.dismiss) private var dismiss

    public init(viewModel: ImportacaoViewModel, aoConcluir: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: viewModel)
        self.aoConcluir = aoConcluir
    }

    public var body: some View {
        NavigationStack {
            conteudo
                .background(Color.fit7.bgBase)
                .navigationTitle(titulo)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(concluido ? "OK" : "Cancelar") { fechar() }
                    }
                }
        }
        .task { await viewModel.aoAparecer() }
        .sensoryFeedback(.success, trigger: concluido)
    }

    @ViewBuilder private var conteudo: some View {
        switch viewModel.estado {
        case .lendo:
            ScrollView {
                SurfaceCard(variante: .elevado) {
                    ImportSteps([
                        .init(id: "ler", titulo: "Ler o arquivo", estado: .emAndamento),
                        .init(id: "formato", titulo: "Reconhecer o formato", estado: .pendente),
                        .init(id: "estrutura", titulo: "Extrair o conteúdo", estado: .pendente),
                    ])
                }
                .padding(Spacing.s4)
            }
        case let .plano(revisao):
            revisaoDoPlano(revisao)
        case let .avaliacoes(revisao):
            revisaoDasAvaliacoes(revisao)
        case .desconhecido:
            ContentUnavailableView(
                "Formato não reconhecido",
                systemImage: "doc.questionmark",
                description: Text("O Fit7 lê o plano alimentar e a evolução exportados do WebDiet.")
            )
        case .erro:
            ContentUnavailableView("Não deu para ler o arquivo", systemImage: "exclamationmark.triangle")
        case let .salvo(texto):
            ContentUnavailableView(texto, systemImage: "checkmark.circle")
                .foregroundStyle(Color.fit7.textPrimary)
        }
    }

    private func revisaoDoPlano(_ revisao: RevisaoDoPlano) -> some View {
        List {
            Section {
                ImportSteps(revisao.etapas)
                    .padding(.vertical, Spacing.s2)
            }
            .listRowBackground(Color.fit7.bgSurface)

            if let meta = revisao.meta {
                Section {
                    VStack(alignment: .leading, spacing: Spacing.s1) {
                        KPIValue(meta, unidade: "kcal/dia", rotulo: "Meta do plano", tamanho: .medium)
                        if let macros = revisao.macrosDaMeta {
                            Text(macros)
                                .font(Font.fit7.caption)
                                .monospacedDigit()
                                .foregroundStyle(Color.fit7.textSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    Toggle("Usar como meta", isOn: $viewModel.usarMetaDoPlano)
                }
                .listRowBackground(Color.fit7.bgSurface)
            }

            Section("Presets · kcal") {
                ForEach(revisao.presets) { preset in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.nome)
                                .font(Font.fit7.callout)
                            if let estimados = preset.estimados {
                                Label(estimados, systemImage: "exclamationmark.circle")
                                    .font(Font.fit7.caption)
                                    .foregroundStyle(Color.fit7.warning)
                            }
                        }
                        Spacer(minLength: Spacing.s2)
                        Text(preset.kcal)
                            .font(Font.fit7.kpiSmall)
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .listRowBackground(Color.fit7.bgSurface)
        }
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) { confirmar(revisao.botao) }
    }

    private func revisaoDasAvaliacoes(_ revisao: RevisaoDasAvaliacoes) -> some View {
        List {
            Section {
                ImportSteps(revisao.etapas)
                    .padding(.vertical, Spacing.s2)
            }
            .listRowBackground(Color.fit7.bgSurface)

            Section {
                ForEach(revisao.linhas) { linha in
                    HStack {
                        Text(linha.dia)
                            .font(Font.fit7.callout)
                            .monospacedDigit()
                        Spacer(minLength: Spacing.s2)
                        if let gordura = linha.gordura {
                            Text(gordura)
                                .font(Font.fit7.callout)
                                .monospacedDigit()
                                .foregroundStyle(Color.fit7.textSecondary)
                        }
                        if let peso = linha.peso {
                            Text(peso)
                                .font(Font.fit7.kpiSmall)
                                .monospacedDigit()
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .listRowBackground(Color.fit7.bgSurface)
        }
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) { confirmar(revisao.botao) }
    }

    private func confirmar(_ titulo: String) -> some View {
        Button(titulo) {
            Task { await viewModel.tocouConfirmar() }
        }
        .buttonStyle(.fit7Primario)
        .disabled(viewModel.salvando)
        .padding(.horizontal, Spacing.s4)
        .padding(.bottom, Spacing.s2)
        .background(Color.fit7.bgBase)
    }

    private var titulo: String {
        switch viewModel.estado {
        case .plano: "Plano alimentar"
        case .avaliacoes: "Evolução"
        default: "Importar"
        }
    }

    private var concluido: Bool {
        if case .salvo = viewModel.estado { return true }
        return false
    }

    private func fechar() {
        if concluido { aoConcluir() }
        dismiss()
    }
}

#if DEBUG
/// Documento fixo e repositórios que não guardam nada, só para previews.
private struct DocumentoDeExemplo: ImportadorDeDocumento, PresetRepository, MetasRepository, AvaliacaoRepository {
    let documento: DocumentoImportado

    func ler(_: URL) async throws -> DocumentoImportado { documento }
    func todos() async throws -> [Preset] { [] }
    func salvar(_: Preset) async throws {}
    func remover(id _: Preset.ID) async throws {}
    func metas() async throws -> Metas { Metas(metaDiaria: 1850) }
    func salvar(_: Metas) async throws {}
    func todas() async throws -> [Avaliacao] { [] }
    func salvar(_: [Avaliacao]) async throws {}

    @MainActor static func viewModel(_ documento: DocumentoImportado) -> ImportacaoViewModel {
        let exemplo = DocumentoDeExemplo(documento: documento)
        return ImportacaoViewModel(
            arquivo: URL(filePath: "/tmp/planejamento.pdf"),
            importar: ImportarDocumento(importador: exemplo),
            confirmar: ConfirmarImportacao(presets: exemplo, metas: exemplo, avaliacoes: exemplo, saude: nil)
        )
    }
}

private func preset(_ nome: String, kcal: Double, estimados: Int = 0) -> Preset {
    let itens = (0 ..< max(estimados, 1)).map { indice in
        ItemDoPreset(
            nome: "Item \(indice)",
            alimentoID: estimados == 0 ? "taco:1" : nil,
            gramas: 100,
            porCemGramas: Nutrientes(kcal: kcal / Double(max(estimados, 1)), proteina: 0, carboidrato: 0, gordura: 0),
            estimado: estimados > 0
        )
    }
    return Preset(nome: nome, itens: itens, origem: .planoNutri)
}

#Preview("Plano") {
    PreviewTemas {
        ImportacaoView(
            viewModel: DocumentoDeExemplo.viewModel(.plano(PlanoImportado(
                presets: [
                    preset("Café da manhã A", kcal: 402),
                    preset("Café da manhã B", kcal: 318),
                    preset("Almoço", kcal: 512),
                    preset("Lanche/ceia", kcal: 177, estimados: 1),
                    preset("Jantar", kcal: 311),
                ],
                metaSugerida: Nutrientes(kcal: 1402, proteina: 143.5, carboidrato: 134.1, gordura: 34.8),
                totalDeAlimentos: 15,
                alimentosCasados: 13,
                diferencaDoTotal: 0.03
            ), paginas: 4))
        )
        .frame(height: 900)
    }
}

#Preview("Evolução") {
    let dia: Double = 86_400
    let inicio = Date(timeIntervalSince1970: 1_773_100_000)
    PreviewTemas {
        ImportacaoView(
            viewModel: DocumentoDeExemplo.viewModel(.avaliacoes([
                Avaliacao(data: inicio, pesoKg: 78.4, gorduraPercentual: 24.5, massaGordaKg: 19.2, massaMagraKg: 59.2, cinturaCm: 88),
                Avaliacao(
                    data: inicio.addingTimeInterval(63 * dia),
                    pesoKg: 77.1,
                    gorduraPercentual: 23,
                    massaGordaKg: 17.7,
                    massaMagraKg: 59.4,
                    cinturaCm: 86.5
                ),
            ], paginas: 2))
        )
        .frame(height: 700)
    }
}

#Preview("Formato desconhecido") {
    PreviewTemas {
        ImportacaoView(viewModel: DocumentoDeExemplo.viewModel(.desconhecido(paginas: 1)))
            .frame(height: 500)
    }
}
#endif
