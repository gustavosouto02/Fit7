import DesignSystem
import SwiftUI

/// Ajustes enxuto: metas, presets e integrações ("menos é mais").
public struct AjustesView: View {
    private let presets: PresetsViewModel
    private let escolherAlimento: EscolherAlimento

    public init(presets: PresetsViewModel, escolherAlimento: EscolherAlimento) {
        self.presets = presets
        self.escolherAlimento = escolherAlimento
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
                    LabeledContent("Apple Saúde", value: "—")
                }
                .listRowBackground(Color.fit7.bgSurface)
            }
            .scrollContentBackground(.hidden)
            .background(Color.fit7.bgBase)
            .navigationTitle("Ajustes")
        }
    }
}
