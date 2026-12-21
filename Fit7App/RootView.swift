import DesignSystem
import FeatureAjustes
import FeatureDiario
import FeatureImportacao
import FeatureRegistro
import FeatureSemana
import SwiftUI

/// Abas na ordem decidida: Diário (inicial) · Semana · Ajustes.
struct RootView: View {
    private enum Aba: Hashable { case diario, semana, ajustes }

    private struct ArquivoImportado: Identifiable {
        let url: URL
        var id: URL { url }
    }

    @State private var aba: Aba = .diario
    @State private var registrando = false
    @State private var arquivoImportado: ArquivoImportado?
    @State private var diario: DiarioViewModel
    @State private var semana: SemanaViewModel

    init(container: AppContainer) {
        _diario = State(initialValue: container.diarioViewModel())
        _semana = State(initialValue: container.semanaViewModel())
    }

    var body: some View {
        TabView(selection: $aba) {
            DiarioView(viewModel: diario) { _, _ in registrando = true }
                .tabItem { Label("Diário", systemImage: "list.bullet") }
                .tag(Aba.diario)

            SemanaView(viewModel: semana)
                .tabItem { Label("Semana", systemImage: "chart.bar") }
                .tag(Aba.semana)

            AjustesView()
                .tabItem { Label("Ajustes", systemImage: "gearshape") }
                .tag(Aba.ajustes)
        }
        .sheet(isPresented: $registrando, onDismiss: recarregarDiario, content: { RegistroView() })
        .sheet(item: $arquivoImportado) { arquivo in
            ImportacaoView(arquivo: arquivo.url)
        }
        .onOpenURL { url in
            arquivoImportado = ArquivoImportado(url: url)
        }
    }

    private func recarregarDiario() {
        Task { await diario.recarregar() }
    }
}
