import DesignSystem
import Domain
import SwiftUI

/// Ajustes enxuto: metas, presets e integrações ("menos é mais").
public struct AjustesView: View {
    private let presets: PresetsViewModel
    private let escolherAlimento: EscolherAlimento
    private let conectarSaude: ConectarSaude
    @State private var saudeConectada = false

    public init(presets: PresetsViewModel, escolherAlimento: EscolherAlimento, conectarSaude: ConectarSaude) {
        self.presets = presets
        self.escolherAlimento = escolherAlimento
        self.conectarSaude = conectarSaude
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
                    LabeledContent("Nutricionista", value: "—")
                    linhaDoSaude
                }
                .listRowBackground(Color.fit7.bgSurface)
            }
            .scrollContentBackground(.hidden)
            .background(Color.fit7.bgBase)
            .navigationTitle("Ajustes")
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
