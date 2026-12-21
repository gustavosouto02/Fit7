import DesignSystem
import SwiftUI

/// Ajustes enxuto: 6 linhas em 2 grupos ("menos é mais").
public struct AjustesView: View {
    public init() {}

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Meta diária", value: "1.850 kcal")
                    LabeledContent("Início da semana", value: "Segunda")
                    LabeledContent("Presets", value: "—")
                }
                Section {
                    LabeledContent("Apple Saúde", value: "—")
                    LabeledContent("Importar do nutricionista", value: "")
                    LabeledContent("Sobre", value: "")
                }
            }
            .navigationTitle("Ajustes")
        }
    }
}

#Preview {
    AjustesView()
        .preferredColorScheme(.dark)
}
