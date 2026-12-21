import Core
import DesignSystem
import Domain
import SwiftUI

public struct SemanaView: View {
    @State private var viewModel: SemanaViewModel

    public init(viewModel: SemanaViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                conteudo
                    .padding(.horizontal, Spacing.s4)
                    .padding(.bottom, Spacing.s8)
            }
            .background(Color.fit7.bgBase)
            .navigationTitle("Semana")
            .refreshable { await viewModel.carregar() }
        }
        .task { await viewModel.carregar() }
    }

    @ViewBuilder private var conteudo: some View {
        switch viewModel.estado {
        case .carregando:
            ProgressView().frame(maxWidth: .infinity, minHeight: 240)
        case .erro:
            ContentUnavailableView("Não deu para carregar a semana", systemImage: "exclamationmark.triangle")
        case let .pronto(tela):
            VStack(alignment: .leading, spacing: Spacing.s4) {
                Text(tela.periodo)
                    .font(Font.fit7.subheadline)
                    .foregroundStyle(Color.fit7.textSecondary)
                hero(tela)
                if !tela.semanaNova { restam(tela) }
                deficit(tela)
                if let macros = tela.macros {
                    SurfaceCard("Macros · média por dia") { MacroBar(macros) }
                }
                if let evolucao = viewModel.evolucao { self.evolucao(evolucao) }
            }
        }
    }

    private func hero(_ tela: SemanaTela) -> some View {
        SurfaceCard(tela.rotuloPrincipal, variante: .hero) {
            if !tela.semanaNova {
                StatusBadge(tela.textoDoStatus, tipo: tela.status)
            }
        } conteudo: {
            VStack(alignment: .leading, spacing: Spacing.s3) {
                HStack(alignment: .firstTextBaseline) {
                    KPIValue(tela.principal, unidade: tela.unidadePrincipal, tamanho: .hero)
                    Spacer(minLength: Spacing.s2)
                    Text(tela.meta)
                        .font(Font.fit7.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Color.fit7.textSecondary)
                }
                WeekChart(
                    tela.grafico,
                    meta: tela.metaDiaria,
                    media: tela.media,
                    disponivel: tela.disponivel,
                    status: tela.statusDoGrafico,
                    rotuloMeta: tela.meta,
                    rotuloMedia: tela.media.map { "Média \(Formatadores.kcal($0))" }
                )
            }
        }
    }

    private func restam(_ tela: SemanaTela) -> some View {
        SurfaceCard {
            HStack(alignment: .top) {
                KPIValue(tela.restamNaSemana, unidade: "kcal", rotulo: "Restam na semana", tamanho: .large)
                Spacer(minLength: Spacing.s2)
                KPIValue(tela.porDia, unidade: "kcal", rotulo: "Por dia, até domingo", tamanho: .medium)
            }
        }
    }

    private func deficit(_ tela: SemanaTela) -> some View {
        NavigationLink {
            DeficitDetalheView(linhas: tela.detalheDoDeficit, estimado: tela.gastoEstimado)
        } label: {
            SurfaceCard("Déficit real") {
                if tela.gastoEstimado {
                    StatusBadge("Estimado", icone: "function", tipo: .atencao)
                } else {
                    StatusBadge("Apple Saúde", icone: "applewatch", tipo: .positivo)
                }
            } conteudo: {
                VStack(alignment: .leading, spacing: Spacing.s2) {
                    KPIValue(
                        tela.deficit,
                        unidade: "kcal",
                        tamanho: .large,
                        cor: tela.deficitPositivo ? Color.fit7.positive : Color.fit7.textPrimary
                    )
                    Text(tela.gastoEstimado ? "Sem dados do Watch. Usando a TMB." : tela.gordura)
                        .font(Font.fit7.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Color.fit7.textSecondary)
                    if tela.gastoEstimado, viewModel.podeConectarSaude {
                        Button("Conectar Apple Saúde") {
                            Task { await viewModel.tocouConectarSaude() }
                        }
                        .buttonStyle(.fit7Secundario)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private extension SemanaView {
    func evolucao(_ tela: EvolucaoTela) -> some View {
        NavigationLink {
            EvolucaoView(tela: tela)
        } label: {
            SurfaceCard("Evolução") {
                KPIValue(tela.resumo, rotulo: tela.rotuloDoResumo, tamanho: .large)
            }
        }
        .buttonStyle(.plain)
    }
}

/// Um toque adiante: o déficit de cada dia (gasto − consumo).
struct DeficitDetalheView: View {
    let linhas: [SemanaTela.LinhaDoDeficit]
    let estimado: Bool

    var body: some View {
        List {
            Section {
                ForEach(linhas) { linha in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(linha.dia.capitalized)
                                .font(Font.fit7.callout)
                            Text("Gasto \(linha.gasto) · Comido \(linha.consumo)")
                                .font(Font.fit7.caption)
                                .monospacedDigit()
                                .foregroundStyle(Color.fit7.textSecondary)
                        }
                        Spacer()
                        Text(linha.deficit)
                            .font(Font.fit7.kpiSmall)
                            .monospacedDigit()
                            .foregroundStyle(linha.positivo ? Color.fit7.positive : Color.fit7.textPrimary)
                    }
                    .accessibilityElement(children: .combine)
                }
            } footer: {
                if estimado {
                    Text("Dias sem dados do Watch usam a TMB definida em Ajustes.")
                }
            }
            .listRowBackground(Color.fit7.bgSurface)
        }
        .scrollContentBackground(.hidden)
        .background(Color.fit7.bgBase)
        .navigationTitle("Déficit real")
    }
}

#if DEBUG
/// Semana do canvas (hoje = quinta), só para previews.
private struct RegistroDeExemplo: RegistroRepository, MetasRepository {
    let vazia: Bool

    func metas() async throws -> Metas { Metas(metaDiaria: 1850) }
    func salvar(_: Metas) async throws {}
    func salvar(_: [ItemRegistrado]) async throws {}
    func remover(id _: ItemRegistrado.ID) async throws {}

    func itens(de inicio: Date, ate _: Date) async throws -> [ItemRegistrado] {
        guard !vazia else { return [] }
        let consumos: [Double] = [1780, 2090, 1640, 1120]
        return consumos.enumerated().compactMap { indice, kcal in
            Calendar.current.date(byAdding: .hour, value: indice * 24 + 12, to: inicio).map {
                ItemRegistrado(
                    data: $0,
                    refeicao: .almoco,
                    nome: "Dia \(indice + 1)",
                    alimentoID: nil,
                    gramas: 0,
                    nutrientes: Nutrientes(kcal: kcal, proteina: kcal * 0.075, carboidrato: kcal * 0.11, gordura: kcal * 0.03)
                )
            }
        }
    }
}

private struct GastoDeExemplo: GastoEnergeticoProvider {
    func gasto(de inicio: Date, ate _: Date) async throws -> [GastoDiario] {
        [(1780.0, 780.0), (1780, 640), (1780, 910), (1038, 420)].enumerated().compactMap { indice, valores in
            Calendar.current.date(byAdding: .day, value: indice, to: inicio).map {
                GastoDiario(data: $0, basal: valores.0, ativo: valores.1)
            }
        }
    }
}

private struct QuintaAsTreze: Relogio {
    var agora: Date {
        let semana = Semana.intervalo(contendo: Date(), inicioSemana: 2)
        return Calendar.current.date(byAdding: .hour, value: 3 * 24 + 13, to: semana.start) ?? Date()
    }
}

#Preview("Semana") {
    let exemplo = RegistroDeExemplo(vazia: false)
    PreviewTemas {
        SemanaView(viewModel: SemanaViewModel(obterResumo: ObterResumoSemana(
            registros: exemplo,
            metas: exemplo,
            gasto: GastoDeExemplo(),
            relogio: QuintaAsTreze()
        )))
        .frame(height: 1100)
    }
}

#Preview("Semana nova, sem Watch") {
    let exemplo = RegistroDeExemplo(vazia: true)
    PreviewTemas {
        SemanaView(viewModel: SemanaViewModel(obterResumo: ObterResumoSemana(
            registros: exemplo,
            metas: exemplo,
            relogio: RelogioDoSistema()
        )))
        .frame(height: 700)
    }
}
#endif
