import DesignSystem
import Domain
import FeatureAjustes
import FeatureDiario
import FeatureImportacao
import FeatureRegistro
import FeatureSemana
import SwiftUI

/// Abas na ordem decidida: Diário (inicial) · Semana · Ajustes.
struct RootView: View {
    private enum Aba: Hashable { case diario, semana, ajustes }

    private struct PedidoDeRegistro: Identifiable {
        let id = UUID()
        let dia: Date
        let refeicao: Refeicao
    }

    private struct ArquivoImportado: Identifiable {
        let url: URL
        var id: URL { url }
    }

    @State private var aba: Aba = .diario
    @State private var registro: PedidoDeRegistro?
    @State private var arquivoImportado: ArquivoImportado?
    @State private var diario: DiarioViewModel
    @State private var semana: SemanaViewModel

    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
        _diario = State(initialValue: container.diarioViewModel())
        _semana = State(initialValue: container.semanaViewModel())
    }

    var body: some View {
        TabView(selection: $aba) {
            DiarioView(viewModel: diario) { dia, refeicao in
                registro = PedidoDeRegistro(dia: dia, refeicao: refeicao)
            }
            .tabItem { Label("Diário", systemImage: "list.bullet") }
            .tag(Aba.diario)

            SemanaView(viewModel: semana)
                .tabItem { Label("Semana", systemImage: "chart.bar") }
                .tag(Aba.semana)

            AjustesView()
                .tabItem { Label("Ajustes", systemImage: "gearshape") }
                .tag(Aba.ajustes)
        }
        .sheet(item: $registro, onDismiss: recarregarDiario) { pedido in
            RegistroView(viewModel: container.registroViewModel(dia: pedido.dia, refeicao: pedido.refeicao))
        }
        .task { await container.prepararBase() }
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
