import DesignSystem
import Domain
import SwiftUI

/// Aba inicial. O + flutuante existe só aqui.
public struct DiarioView: View {
    @State private var viewModel: DiarioViewModel
    /// Fora do `@Observable` de propósito: as posições mudam a cada quadro da rolagem e não devem redesenhar a tela.
    @State private var zonasSemTroca = ZonasSemTrocaDeDia()
    private let aoAdicionar: (Date, Refeicao) -> Void

    public init(viewModel: DiarioViewModel, aoAdicionar: @escaping (Date, Refeicao) -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.aoAdicionar = aoAdicionar
    }

    public var body: some View {
        NavigationStack {
            conteudo
                .background(Color.fit7.bgBase)
                .navigationTitle("Diário")
                .toolbar {
                    if case let .pronto(tela) = viewModel.estado, !tela.ehHoje {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Hoje") { Task { await viewModel.voltouParaHoje() } }
                        }
                    }
                }
        }
        .overlay(alignment: .bottomTrailing) { botaoAdicionar }
        .overlay(alignment: .bottom) { faixaDesfazer }
        .task { await viewModel.aoAparecer() }
        .sheet(item: $viewModel.editando) { edicao in
            FolhaDeQuantidade(
                titulo: edicao.nome,
                detalhe: "Quantidade",
                porCemGramas: edicao.porCemGramas,
                opcoes: edicao.opcoes,
                botao: "Salvar"
            ) { quantidade in
                Task { await viewModel.mudouQuantidade(edicao.id, para: quantidade) }
            }
            .presentationDetents([.medium, .large])
            .presentationBackground(Color.fit7.bgElevated)
        }
    }

    @ViewBuilder private var conteudo: some View {
        switch viewModel.estado {
        case .carregando:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .erro:
            ContentUnavailableView("Não deu para abrir o diário", systemImage: "exclamationmark.triangle")
        case let .pronto(tela):
            lista(tela)
        }
    }

    /// `List` nativa para ter swipe de apagar e editar; cada refeição é uma seção com cara de card.
    private func lista(_ tela: DiarioTela) -> some View {
        List {
            Group {
                DaySelector(tela.dias, selecionado: Binding(
                    get: { viewModel.diaSelecionado },
                    set: { dia in Task { await viewModel.selecionou(dia) } }
                ))
                resumo(tela)
                if !viewModel.chips.isEmpty {
                    chips.zonaSemTrocaDeDia("chips", em: zonasSemTroca)
                }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            // A célula da List já tem o recuo da seção; sem recuo extra, o card alinha com os cards das refeições.
            .listRowInsets(EdgeInsets(top: Spacing.s2, leading: 0, bottom: Spacing.s2, trailing: 0))

            ForEach(tela.secoes) { secao in
                Section { secaoDeRefeicao(secao) }
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        .listSectionSpacing(Spacing.s3)
        #endif
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, Metrics.fabSize + Spacing.s8, for: .scrollContent)
        // Arrastar para o lado em qualquer ponto troca de dia, como no Calendário e no MyFitnessPal.
        // Exceto nas linhas de alimento (o arrasto delas é o swipe de Editar/Apagar) e nos chips, que rolam de lado.
        .simultaneousGesture(trocaDeDia)
    }

    @ViewBuilder private func secaoDeRefeicao(_ secao: DiarioTela.Secao) -> some View {
        let aberta = viewModel.abertas.contains(secao.refeicao)
        HStack(spacing: 0) {
            cabecalho(secao, aberta: aberta)
            Button {
                aoAdicionar(viewModel.diaSelecionado, secao.refeicao)
            } label: {
                Image(systemName: "plus")
                    .font(Font.fit7.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fit7.textSecondary)
                    .frame(width: Metrics.touchMin, height: Metrics.touchMin)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .padding(.trailing, -Spacing.s3)
            .accessibilityLabel("Adicionar ao \(secao.titulo)")
        }
        .listRowBackground(Color.fit7.bgSurface)
        .contextMenu {
            Button("Repetir de ontem", systemImage: "arrow.counterclockwise") {
                Task { await viewModel.repetirDeOntem(secao.refeicao) }
            }
        }

        if aberta {
            ForEach(secao.linhas) { linha in linhaDoItem(linha) }
        }
    }

    /// Título e subtotal; toque abre ou fecha a refeição.
    private func cabecalho(_ secao: DiarioTela.Secao, aberta: Bool) -> some View {
        Button {
            withAnimation(.snappy) {
                if aberta { viewModel.abertas.remove(secao.refeicao) } else { viewModel.abertas.insert(secao.refeicao) }
            }
        } label: {
            HStack(spacing: Spacing.s2) {
                Text(secao.titulo)
                    .font(Font.fit7.headline)
                    .foregroundStyle(secao.subtotal == nil ? Color.fit7.textSecondary : Color.fit7.textPrimary)
                Spacer()
                // Refeição vazia fica só com o +: um traço ao lado dele parecia um botão de menos.
                if let subtotal = secao.subtotal {
                    Text(subtotal)
                        .font(Font.fit7.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.fit7.textSecondary)
                    Image(systemName: "chevron.right")
                        .font(Font.fit7.footnote.weight(.semibold))
                        .foregroundStyle(Color.fit7.textTertiary)
                        .rotationEffect(.degrees(aberta ? 90 : 0))
                }
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityValue(aberta ? "aberta" : "fechada")
        .accessibilityHint("Toque e segure para repetir a refeição de ontem.")
    }

    private func linhaDoItem(_ linha: DiarioTela.Linha) -> some View {
        FoodRow(
            linha.nome,
            gramas: linha.gramas,
            kcal: linha.kcal,
            detalhe: linha.medida,
            estimado: linha.estimado,
            aoTocarGramas: { Task { await viewModel.tocouQuantidade(linha.id) } }
        )
        .listRowBackground(Color.fit7.bgSurface)
        .zonaSemTrocaDeDia(linha.id.uuidString, em: zonasSemTroca)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button("Apagar", systemImage: "trash", role: .destructive) {
                Task { await viewModel.apagou(linha.id) }
            }
            Button("Editar", systemImage: "pencil") {
                Task { await viewModel.tocouQuantidade(linha.id) }
            }
            .tint(Color.fit7.bgFillPressed)
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.s2) {
                ForEach(viewModel.chips) { preset in
                    PresetChip(preset.nome) {
                        Task { await viewModel.tocouPreset(preset) }
                    }
                }
            }
        }
        .scrollClipDisabled()
    }

    @ViewBuilder private var faixaDesfazer: some View {
        if let desfazer = viewModel.desfazer {
            HStack(spacing: Spacing.s3) {
                Text(desfazer.texto)
                    .font(Font.fit7.subheadline)
                    .foregroundStyle(Color.fit7.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: Spacing.s2)
                if !desfazer.criados.isEmpty || !desfazer.apagados.isEmpty {
                    Button("Desfazer") { Task { await viewModel.desfez() } }
                        .font(Font.fit7.subheadline.weight(.semibold))
                        .foregroundStyle(Color.fit7.positive)
                }
            }
            .padding(.horizontal, Spacing.s4)
            .frame(minHeight: Metrics.touchMin)
            .background(Color.fit7.bgElevated, in: .capsule)
            .overlay(Capsule().strokeBorder(Color.fit7.borderStrong, lineWidth: Metrics.hairline))
            .padding(.leading, Spacing.s4)
            .padding(.trailing, Metrics.fabSize + Spacing.s6)
            .padding(.bottom, Spacing.s4 + 6)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: desfazer.id) {
                try? await Task.sleep(for: .seconds(4))
                withAnimation { viewModel.fechouDesfazer(desfazer.id) }
            }
            .sensoryFeedback(.success, trigger: desfazer.id)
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
                barraDeProgresso(tela)
                Text(tela.macros)
                    .font(Font.fit7.caption2)
                    .monospacedDigit()
                    .foregroundStyle(Color.fit7.textSecondary)
            }
        }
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

extension DiarioView {
    private var trocaDeDia: some Gesture {
        DragGesture(minimumDistance: 24, coordinateSpace: .global)
            .onEnded { arrasto in
                let horizontal = arrasto.translation.width
                guard abs(horizontal) > 60, abs(horizontal) > abs(arrasto.translation.height) * 1.5,
                      !zonasSemTroca.contem(arrasto.startLocation) else { return }
                Task { await viewModel.deslizou(horizontal < 0 ? 1 : -1) }
            }
    }

    private func barraDeProgresso(_ tela: DiarioTela) -> some View {
        Capsule()
            .fill(Color.fit7.bgFill)
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { geometria in
                    Capsule()
                        .fill(tela.passou ? Color.fit7.warning : Color.fit7.textPrimary)
                        .frame(width: geometria.size.width * tela.progresso)
                }
            }
            .clipShape(.capsule)
            .animation(.snappy, value: tela.progresso)
            .accessibilityHidden(true)
    }
}

/// Retângulos (coordenadas globais) onde um arrasto lateral é de outra coisa: swipe da linha ou rolagem dos chips.
@MainActor final class ZonasSemTrocaDeDia {
    private var retangulos: [String: CGRect] = [:]

    func guardar(_ retangulo: CGRect?, chave: String) {
        retangulos[chave] = retangulo
    }

    /// A linha ocupa a largura toda da célula, além do conteúdo: folga de 24 pt de cada lado.
    func contem(_ ponto: CGPoint) -> Bool {
        retangulos.values.contains { $0.insetBy(dx: -24, dy: 0).contains(ponto) }
    }
}

private extension View {
    /// Arrastar começando nesta view não troca de dia.
    func zonaSemTrocaDeDia(_ chave: String, em zonas: ZonasSemTrocaDeDia) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { zonas.guardar($0, chave: chave) }
            .onDisappear { zonas.guardar(nil, chave: chave) }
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

private struct PresetsDeExemplo: PresetRepository {
    func todos() async throws -> [Preset] {
        [Preset(nome: "Jantar Leve"), Preset(nome: "Café Padrão"), Preset(nome: "Almoço Nutri")]
    }

    func salvar(_: Preset) async throws {}
    func remover(id _: Preset.ID) async throws {}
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
                presets: GerenciarPresets(presets: PresetsDeExemplo()),
                registrarPreset: RegistrarPreset(registros: exemplo, relogio: relogio),
                editar: EditarDiario(registros: exemplo, relogio: relogio),
                relogio: relogio
            ),
            aoAdicionar: { _, _ in }
        )
        .frame(height: 900)
    }
}
#endif
