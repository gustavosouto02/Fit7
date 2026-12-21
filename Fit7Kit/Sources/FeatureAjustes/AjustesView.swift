import DesignSystem
import Domain
import SwiftUI
import UniformTypeIdentifiers

/// Ajustes enxuto: metas, presets e integrações ("menos é mais").
public struct AjustesView: View {
    private let presets: PresetsViewModel
    private let escolherAlimento: EscolherAlimento
    private let conectarSaude: ConectarSaude
    private let importarDaNutri: (URL) -> Void
    @State private var saudeConectada = false
    @State private var escolhendoArquivo = false

    /// - Parameter importarDaNutri: recebe o PDF ou a foto escolhida em Nutricionista; o app abre a importação.
    public init(
        presets: PresetsViewModel,
        escolherAlimento: EscolherAlimento,
        conectarSaude: ConectarSaude,
        importarDaNutri: @escaping (URL) -> Void = { _ in }
    ) {
        self.presets = presets
        self.escolherAlimento = escolherAlimento
        self.conectarSaude = conectarSaude
        self.importarDaNutri = importarDaNutri
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Meta diária", value: "1.850 kcal")
                    LabeledContent("Semana começa", value: "Segunda")
                    NavigationLink("Presets") {
                        PresetsView(viewModel: presets, escolherAlimento: escolherAlimento)
                    }
                }
                .listRowBackground(Color.fit7.bgSurface)
                Section {
                    LabeledContent("Nutricionista") {
                        Button("Importar PDF") { escolhendoArquivo = true }
                    }
                    linhaDoSaude
                }
                .listRowBackground(Color.fit7.bgSurface)
            }
            .scrollContentBackground(.hidden)
            .background(Color.fit7.bgBase)
            .navigationTitle("Ajustes")
            .fileImporter(isPresented: $escolhendoArquivo, allowedContentTypes: [.pdf, .image]) { resultado in
                if case let .success(url) = resultado { importarDaNutri(url) }
            }
        }
    }

    /// O iOS não diz se a leitura foi permitida; depois do pedido, o app mostra "Pedido feito" e a Semana
    /// usa a TMB enquanto não houver dados.
    @ViewBuilder private var linhaDoSaude: some View {
        if conectarSaude.disponivel {
            LabeledContent("Apple Saúde") {
                Button(saudeConectada ? "Pedido feito" : "Conectar") {
                    Task {
                        try? await conectarSaude()
                        saudeConectada = true
                    }
                }
                .disabled(saudeConectada)
            }
        } else {
            LabeledContent("Apple Saúde", value: "Indisponível")
        }
    }
}
