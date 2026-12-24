import DesignSystem
import Domain
import SwiftUI

/// Aba inicial. O + flutuante existe só aqui.
public struct DiarioView: View {
    @State private var viewModel: DiarioViewModel
    /// Fora do `@Observable` de propósito: as posições mudam a cada quadro da rolagem e não devem redesenhar a tela.
    @State private var zonasSemTroca = ZonasSemTrocaDeDia()
    /// Quanto o conteúdo do dia está arrastado para o lado (pt). 0 = parado no dia escolhido.
    @State private var arrasto: CGFloat = 0
    /// `nil` até o arrasto mostrar a direção; `true` quando é troca de dia, `false` quando é rolagem ou swipe da linha.
    @State private var rastreando: Bool?
    @State private var trocando = false
    @State private var largura: CGFloat = 0
    /// Item sem gramas tocado: pergunta se apaga.
    @State private var apagando: DiarioTela.Linha?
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
        .confirmationDialog(
            apagando.map { "Apagar \($0.nome)?" } ?? "",
            isPresented: Binding(get: { apagando != nil }, set: { if !$0 { apagando = nil } }),
            titleVisibility: .visible,
            presenting: apagando
        ) { linha in
            Button("Apagar", role: .destructive) { Task { await viewModel.apagou(linha.id) } }
        }
        .sheet(item: $viewModel.editando) { edicao in
            FolhaDeQuantidade(
                titulo: edicao.nome,
                detalhe: "Quantidade",
                porCemGramas: edicao.porCemGramas,
                opcoes: edicao.opcoes,
                botao: "Salvar",
                aoApagar: {
                    viewModel.editando = nil
                    Task { await viewModel.apagou(edicao.id) }
                },
                aoConfirmar: { quantidade in
                    Task { await viewModel.mudouQuantidade(edicao.id, para: quantidade) }
                }
            )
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
            VStack(spacing: 0) {
                DaySelector(
                    tela.dias,
                    selecionado: Binding(
                        get: { viewModel.diaSelecionado },
                        set: { dia in Task { await viewModel.selecionou(dia) } }
                    ),
                    posicao: posicaoDaCapsula(tela)
                )
                // Toque num dia: a página nova chega e a cápsula desliza até ela. No fim do deslize a página
                // também muda, mas a posição (página + arrasto) é a mesma antes e depois, e nada se move.
                .animation(.snappy(duration: 0.3), value: tela.dia)
                .padding(.horizontal, Spacing.s4)
                .padding(.bottom, Spacing.s2)
                pager(tela)
            }
            // Arrastar para o lado em qualquer ponto troca de dia, com o vizinho entrando junto com o dedo.
            // Exceto nos chips, que rolam de lado.
            .simultaneousGesture(arrastoEntreDias)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { largura = $0 }
        }
    }

    /// `List` nativa para ter swipe de apagar e editar; cada refeição é uma seção com cara de card.
    private func lista(_ tela: DiarioTela, interativa: Bool) -> some View {
        List {
            Group {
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
                // Página vizinha abre como o dia vai abrir ao chegar: refeições com itens e a do horário, se for hoje.
                let aberta = interativa
                    ? viewModel.abertas.contains(secao.refeicao)
                    : !secao.linhas.isEmpty || (tela.ehHoje && secao.refeicao == viewModel.refeicaoSugerida)
                Section { secaoDeRefeicao(secao, aberta: aberta) }
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        .listSectionSpacing(Spacing.s3)
        #endif
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, Metrics.fabSize + Spacing.s8, for: .scrollContent)
        // Margem lateral fixa. A do insetGrouped vem do iOS conforme a posição da lista na tela, e a página
        // vizinha, montada fora da tela, chegava com o card 8 pt deslocado e mais largo.
        .contentMargins(.horizontal, Spacing.s4, for: .scrollContent)
    }

    @ViewBuilder private func secaoDeRefeicao(_ secao: DiarioTela.Secao, aberta: Bool) -> some View {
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
    /// A linha inteira é um botão: toque edita (com Apagar na folha); segurar abre Editar e Apagar.
    /// Sem swipe na linha, o arrasto lateral troca de dia em qualquer ponto da tela.
    private func linhaDoItem(_ linha: DiarioTela.Linha) -> some View {
        Button {
            tocou(linha)
        } label: {
            FoodRow(linha.nome, gramas: linha.gramas, kcal: linha.kcal, detalhe: linha.medida, estimado: linha.estimado)
                .contentShape(.rect)
        }
        .listRowBackground(Color.fit7.bgSurface)
        .accessibilityHint(linha.editavel ? "Toque para editar ou apagar" : "Toque para apagar")
        .contextMenu {
            if linha.editavel {
                Button("Editar", systemImage: "pencil") { tocou(linha) }
            }
            Button("Apagar", systemImage: "trash", role: .destructive) {
                Task { await viewModel.apagou(linha.id) }
            }
        }
    }

    private func tocou(_ linha: DiarioTela.Linha) {
        if linha.editavel {
            Task { await viewModel.tocouQuantidade(linha.id) }
        } else {
            apagando = linha
        }
    }

    /// Dia anterior, dia escolhido e dia seguinte lado a lado; só o do meio recebe toques.
    private func pager(_ tela: DiarioTela) -> some View {
        let paginas = [viewModel.vizinhos[-1], tela, viewModel.vizinhos[1]].compactMap(\.self)
        let atual = viewModel.vizinhos[-1] == nil ? 0 : 1
        return GeometryReader { geometria in
            HStack(spacing: 0) {
                ForEach(paginas, id: \.dia) { pagina in
                    let interativa = pagina.dia == tela.dia
                    lista(pagina, interativa: interativa)
                        .frame(width: geometria.size.width)
                        .allowsHitTesting(interativa)
                        .accessibilityHidden(!interativa)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .offset(x: -CGFloat(atual) * geometria.size.width + arrasto)
        }
        .clipped()
    }

    private var arrastoEntreDias: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .onChanged { valor in
                guard !trocando else { return }
                if rastreando == nil {
                    let horizontal = abs(valor.translation.width)
                    let vertical = abs(valor.translation.height)
                    guard max(horizontal, vertical) > 12 else { return }
                    rastreando = horizontal > vertical * 1.2 && !zonasSemTroca.contem(valor.startLocation)
                }
                guard rastreando == true else { return }
                let deslocado = valor.translation.width
                // Sem vizinho carregado, resiste como a borda de uma lista do iOS.
                let livre = viewModel.vizinhos[deslocado < 0 ? 1 : -1] == nil ? deslocado * 0.25 : deslocado
                // Nunca passa do dia vizinho: além dele não há página para mostrar.
                arrasto = min(max(livre, -largura), largura)
            }
            .onEnded { valor in
                defer { rastreando = nil }
                guard rastreando == true, !trocando, largura > 0 else { return }
                let deslocado = valor.translation.width
                let previsto = valor.predictedEndTranslation.width
                let direcao = deslocado < 0 ? 1 : -1
                let longe = abs(deslocado) > largura * 0.35 || abs(previsto) > largura * 0.6
                let mesmoSentido = (previsto < 0) == (deslocado < 0)
                guard longe, mesmoSentido, viewModel.vizinhos[direcao] != nil else {
                    withAnimation(Self.curvaDaPagina(duracao: 0.3)) { arrasto = 0 }
                    return
                }
                let alvo = -CGFloat(direcao) * largura
                trocando = true
                // Sem mola: uma mola com a velocidade do dedo passava do dia e voltava. A curva para
                // exatamente no dia, então a troca roda assim que ela termina (o .removed esperava mais
                // ~0,2 s parado antes de trocar).
                withAnimation(
                    Self.curvaDaPagina(duracao: Self.duracao(restante: abs(alvo - arrasto), velocidade: abs(valor.velocity.width)))
                ) {
                    arrasto = alvo
                } completion: {
                    viewModel.mostrouVizinho(direcao)
                    arrasto = 0
                    trocando = false
                }
            }
    }

    /// Dia da página mostrada mais o arrasto, em dias. Vem dos mesmos dados que desenham a página e o
    /// deslocamento dela: a cápsula não tem como estar num dia diferente da página.
    private func posicaoDaCapsula(_ tela: DiarioTela) -> CGFloat? {
        guard let indice = DaySelector.indice(de: tela.dia, em: tela.dias) else { return nil }
        return CGFloat(indice) - (largura > 0 ? arrasto / largura : 0)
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
