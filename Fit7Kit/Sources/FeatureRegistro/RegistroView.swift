import DesignSystem
import SwiftUI

/// Sheet de registro: texto, foto, busca e presets. Todo resultado da IA passa por revisão.
public struct RegistroView: View {
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        NavigationStack {
            ContentUnavailableView("Registro chega na Fase 3", systemImage: "fork.knife")
                .navigationTitle("Registrar")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Fechar") { dismiss() }
                    }
                }
        }
    }
}

#Preview {
    RegistroView()
        .preferredColorScheme(.dark)
}
