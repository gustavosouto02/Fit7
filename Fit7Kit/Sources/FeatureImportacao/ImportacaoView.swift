import DesignSystem
import SwiftUI

/// Recebe o PDF ou a imagem da nutricionista aberto pelo "Abrir com…" do iOS.
public struct ImportacaoView: View {
    private let arquivo: URL
    @Environment(\.dismiss) private var dismiss

    public init(arquivo: URL) {
        self.arquivo = arquivo
    }

    public var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Importação chega na Fase 6",
                systemImage: "doc.text.viewfinder",
                description: Text(arquivo.lastPathComponent)
            )
            .navigationTitle("Importar")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    ImportacaoView(arquivo: URL(filePath: "/tmp/planejamento.pdf"))
        .preferredColorScheme(.dark)
}
