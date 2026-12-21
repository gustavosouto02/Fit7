import DesignSystem
import Domain
import SwiftUI

/// Aba inicial. O + flutuante existe só aqui.
public struct DiarioView: View {
    @State private var viewModel: DiarioViewModel
    private let aoAdicionar: (Date, Refeicao) -> Void

    public init(viewModel: DiarioViewModel, aoAdicionar: @escaping (Date, Refeicao) -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.aoAdicionar = aoAdicionar
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                conteudo
                    .padding(.horizontal, Spacing.s4)
                    .padding(.bottom, Metrics.fabSize + Spacing.s8)
            }
            .background(Color.fit7.bgBase)
            .navigationTitle("Diário")
        }
        .overlay(alignment: .bottomTrailing) { botaoAdicionar }
        .task { await viewModel.aoAparecer() }
    }

    @ViewBuilder private var conteudo: some View {
        switch viewModel.estado {
        case .carregando:
            ProgressView().frame(maxWidth: .infinity, minHeight: 240)
        case .erro:
            ContentUnavailableView("Não deu para abrir o diário", systemImage: "exclamationmark.triangle")
        case let .pronto(tela):
            VStack(alignment: .leading, spacing: Spacing.s4) {
                DaySelector(tela.dias, selecionado: Binding(
                    get: { viewModel.diaSelecionado },
                    set: { dia in Task { await viewModel.selecionou(dia) } }
                ))
                resumo(tela)
                ForEach(tela.secoes) { secao in
                    MealCard(secao.titulo, subtotal: secao.subtotal, aberto: aberta(secao.refeicao)) {
                        ForEach(secao.linhas) { linha in
                            FoodRow(linha.nome, gramas: linha.gramas, kcal: linha.kcal, estimado: linha.estimado)
                        }
                    }
                }
            }
        }
    }

    private func resumo(_ tela: DiarioTela) -> some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: Spacing.s2) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s2) {
                    KPIValue(
                        tela.restam,
                        unidade: tela.rotuloRestam,
                        tamanho: .large,
                        cor: tela.passou ? Color.fit7.warning : Color.fit7.textPrimary
                    )
                    Spacer()
                    Text(tela.consumoDaMeta)
                        .font(Font.fit7.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.fit7.textSecondary)
                }
                Text(tela.macros)
                    .font(Font.fit7.caption2)
                    .monospacedDigit()
                    .foregroundStyle(Color.fit7.textSecondary)
            }
        }
    }

    private func aberta(_ refeicao: Refeicao) -> Binding<Bool> {
        Binding(
            get: { viewModel.abertas.contains(refeicao) },
            set: { aberta in
                if aberta { viewModel.abertas.insert(refeicao) } else { viewModel.abertas.remove(refeicao) }
            }
        )
    }

    private var botaoAdicionar: some View {
        Button {
            aoAdicionar(viewModel.diaSelecionado, viewModel.refeicaoSugerida)
        } label: {
            Image(systemName: "plus")
                .font(Font.fit7.title3)
                .frame(width: Metrics.fabSize, height: Metrics.fabSize)
                .foregroundStyle(Color.fit7.textOnInverse)
                .background(Color.fit7.inverseBg, in: .circle)
                .shadow(color: .black.opacity(0.6), radius: 12, y: 8)
        }
        .accessibilityLabel("Registrar refeição")
        .padding(.trailing, Spacing.s4)
        .padding(.bottom, Spacing.s4)
    }
}

#if DEBUG
/// Semana do canvas (hoje = quinta, almoço registrado), só para o preview.
private actor DiarioDeExemplo: RegistroRepository, MetasRepository {
    func metas() async throws -> Metas { Metas(metaDiaria: 1850) }
    func salvar(_: Metas) async throws {}
    func salvar(_: [ItemRegistrado]) async throws {}
    func remover(id _: ItemRegistrado.ID) async throws {}

    func itens(de inicio: Date, ate _: Date) async throws -> [ItemRegistrado] {
        func dia(_ deslocamento: Int, hora: Int = 12) -> Date {
            let base = Calendar.current.date(byAdding: .day, value: deslocamento, to: inicio) ?? inicio
            return Calendar.current.date(bySettingHour: hora, minute: 0, second: 0, of: base) ?? base
        }
        func item(_ nome: String, _ gramas: Double, _ kcal: Double, _ refeicao: Refeicao, em data: Date) -> ItemRegistrado {
            ItemRegistrado(
                data: data,
                refeicao: refeicao,
                nome: nome,
                alimentoID: nil,
                gramas: gramas,
                nutrientes: Nutrientes(kcal: kcal, proteina: kcal * 0.08, carboidrato: kcal * 0.1, gordura: kcal * 0.03)
            )
        }
        return [
            item("Dia inteiro", 0, 1780, .almoco, em: dia(0)),
            item("Dia inteiro", 0, 2090, .almoco, em: dia(1)),
            item("Dia inteiro", 0, 1640, .almoco, em: dia(2)),
            item("Pão francês com ovo", 120, 412, .cafeDaManha, em: dia(3, hora: 8)),
            item("Arroz branco cozido", 95, 122, .almoco, em: dia(3)),
            item("Feijão preto cozido", 75, 58, .almoco, em: dia(3)),
            item("Frango à milanesa", 170, 408, .almoco, em: dia(3)),
            item("Whey protein isolado", 30, 120, .lanche, em: dia(3, hora: 16)),
        ]
    }
}

private struct QuintaAsTreze: Relogio {
    var agora: Date {
        let semana = Semana.intervalo(contendo: Date(), inicioSemana: 2)
        return Calendar.current.date(byAdding: .hour, value: 3 * 24 + 13, to: semana.start) ?? Date()
    }
}

#Preview {
    let exemplo = DiarioDeExemplo()
    let relogio = QuintaAsTreze()
    PreviewTemas {
        DiarioView(
            viewModel: DiarioViewModel(
                obterDiario: ObterDiario(registros: exemplo, metas: exemplo, relogio: relogio),
                relogio: relogio
            ),
            aoAdicionar: { _, _ in }
        )
        .frame(height: 900)
    }
}
#endif
