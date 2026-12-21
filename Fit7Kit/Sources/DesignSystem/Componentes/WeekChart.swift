import Charts
import SwiftUI

/// Gráfico da semana: 7 barras, meta tracejada e média contínua. Eixo Y oculto: os números estão nas etiquetas.
public struct WeekChart: View {
    public enum EstadoDoDia: Sendable {
        case dentro, atencao, acima, hoje, futuro, semRegistro
    }

    public enum StatusDaSemana: Sendable {
        case dentro, atencao, acima
    }

    public struct Dia: Sendable, Identifiable {
        public var id: Date { data }
        public let data: Date
        public let kcal: Double
        public let estado: EstadoDoDia
        /// Texto do balão ao tocar: "1.120 kcal · P 56 · C 35 · G 18".
        public let detalhe: String

        public init(data: Date, kcal: Double, estado: EstadoDoDia, detalhe: String) {
            self.data = data
            self.kcal = kcal
            self.estado = estado
            self.detalhe = detalhe
        }
    }

    private let dias: [Dia]
    private let meta: Double
    private let media: Double?
    /// Média disponível: altura do contorno dos dias futuros.
    private let disponivel: Double
    private let status: StatusDaSemana
    private let rotuloMeta: String
    private let rotuloMedia: String?
    @State private var diaSelecionado: Date?

    public init(
        _ dias: [Dia],
        meta: Double,
        media: Double?,
        disponivel: Double,
        status: StatusDaSemana,
        rotuloMeta: String,
        rotuloMedia: String?
    ) {
        self.dias = dias
        self.meta = meta
        self.media = media
        self.disponivel = disponivel
        self.status = status
        self.rotuloMeta = rotuloMeta
        self.rotuloMedia = rotuloMedia
    }

    public var body: some View {
        Chart {
            ForEach(dias) { dia in
                barra(dia)
            }
            RuleMark(y: .value("Meta", meta))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(Color.fit7.chartGoal)
                .annotation(position: .top, alignment: .trailing) {
                    etiqueta(rotuloMeta, cor: Color.fit7.textSecondary)
                }
            if let media, let rotuloMedia {
                RuleMark(y: .value("Média", media))
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .foregroundStyle(corDaMedia)
                    .annotation(position: .top, alignment: .leading) {
                        etiqueta(rotuloMedia, cor: corDaMedia)
                    }
            }
            if let selecionado = diaEmFoco {
                RuleMark(x: .value("Dia", selecionado.data, unit: .day))
                    .foregroundStyle(.clear)
                    .annotation(position: .top, overflowResolution: .init(x: .fit, y: .disabled)) {
                        Text(selecionado.detalhe)
                            .font(Font.fit7.caption2)
                            .monospacedDigit()
                            .foregroundStyle(Color.fit7.textPrimary)
                            .padding(.horizontal, Spacing.s2)
                            .padding(.vertical, Spacing.s1)
                            .background(Color.fit7.bgElevated, in: .rect(cornerRadius: Radius.sm, style: .continuous))
                    }
            }
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                    .font(Font.fit7.caption)
            }
        }
        .chartYScale(domain: 0 ... tetoY)
        .chartXScale(domain: dominioX)
        .chartXSelection(value: $diaSelecionado)
        .chartOverlay { proxy in
            GeometryReader { geo in
                contornosFuturos(proxy, geo)
            }
            .allowsHitTesting(false)
        }
        .frame(height: 148)
        .environment(\.locale, Locale(identifier: "pt_BR"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Gráfico da semana")
        .accessibilityValue(dias.map(\.detalhe).joined(separator: "; "))
    }

    /// Dias passados e hoje viram barra; dias futuros são desenhados por cima, como contorno tracejado.
    @ChartContentBuilder
    private func barra(_ dia: Dia) -> some ChartContent {
        if dia.estado != .futuro {
            BarMark(
                x: .value("Dia", dia.data, unit: .day),
                y: .value("kcal", dia.kcal),
                width: .ratio(0.6)
            )
            .foregroundStyle(cor(de: dia.estado))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: Radius.sm, topTrailingRadius: Radius.sm, style: .continuous))
        }
    }

    /// Contorno tracejado na altura da média disponível, sem número: mostra o espaço que ainda existe.
    private func contornosFuturos(_ proxy: ChartProxy, _ geo: GeometryProxy) -> some View {
        ZStack(alignment: .topLeading) {
            if let area = proxy.plotFrame {
                let plot = geo[area]
                ForEach(dias.filter { $0.estado == .futuro }) { dia in
                    if let retangulo = retanguloFuturo(dia, proxy) {
                        UnevenRoundedRectangle(topLeadingRadius: Radius.sm, topTrailingRadius: Radius.sm, style: .continuous)
                            .strokeBorder(Color.fit7.bgFillPressed, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            .frame(width: retangulo.width, height: retangulo.height)
                            .offset(x: plot.minX + retangulo.minX, y: plot.minY + retangulo.minY)
                    }
                }
            }
        }
    }

    /// Mesmo lugar e largura que a barra do dia teria (60% da faixa do dia), da base até a média disponível.
    private func retanguloFuturo(_ dia: Dia, _ proxy: ChartProxy) -> CGRect? {
        let calendario = Calendar.current
        let inicioDoDia = calendario.startOfDay(for: dia.data)
        guard let proximo = calendario.date(byAdding: .day, value: 1, to: inicioDoDia),
              let inicio = proxy.position(forX: inicioDoDia),
              let fim = proxy.position(forX: proximo),
              let topo = proxy.position(forY: disponivel),
              let base = proxy.position(forY: 0.0)
        else { return nil }
        let largura = (fim - inicio) * 0.6
        return CGRect(x: (inicio + fim) / 2 - largura / 2, y: topo, width: largura, height: max(base - topo, 0))
    }

    private var diaEmFoco: Dia? {
        guard let diaSelecionado else { return nil }
        return dias.first { Calendar.current.isDate($0.data, inSameDayAs: diaSelecionado) && $0.estado != .futuro }
    }

    /// A semana inteira no eixo X, mesmo sem barra nos dias futuros.
    private var dominioX: ClosedRange<Date> {
        let calendario = Calendar.current
        let inicio = calendario.startOfDay(for: dias.first?.data ?? Date())
        let ultimo = calendario.startOfDay(for: dias.last?.data ?? inicio)
        let fim = calendario.date(byAdding: .day, value: 1, to: ultimo) ?? ultimo
        return inicio ... fim
    }

    /// Escala fixa para a semana não "pular" quando um dia cresce.
    private var tetoY: Double {
        max(2400, (dias.map(\.kcal).max() ?? 0) * 1.1, meta * 1.2)
    }

    private var corDaMedia: Color {
        switch status {
        case .dentro: Color.fit7.chartAverage
        case .atencao: Color.fit7.warning
        case .acima: Color.fit7.negative
        }
    }

    private func cor(de estado: EstadoDoDia) -> Color {
        switch estado {
        case .dentro, .semRegistro, .futuro: Color.fit7.chartBar
        case .atencao: Color.fit7.warning
        case .acima: Color.fit7.negative
        case .hoje: Color.fit7.chartBarToday
        }
    }

    private func etiqueta(_ texto: String, cor: Color) -> some View {
        Text(texto)
            .font(Font.fit7.caption2)
            .monospacedDigit()
            .foregroundStyle(cor)
    }
}

#if DEBUG
#Preview("WeekChart") {
    let segunda = Date(timeIntervalSince1970: 1_766_016_000)
    let consumos: [(Double, WeekChart.EstadoDoDia)] = [
        (1780, .dentro), (2090, .atencao), (1640, .dentro), (1120, .hoje), (0, .futuro), (0, .futuro), (0, .futuro),
    ]
    let dias = consumos.enumerated().map { indice, par in
        WeekChart.Dia(
            data: segunda.addingTimeInterval(Double(indice) * 86_400),
            kcal: par.0,
            estado: par.1,
            detalhe: "\(Int(par.0)) kcal"
        )
    }
    PreviewTemas {
        WeekChart(
            dias,
            meta: 1850,
            media: 1837,
            disponivel: 1860,
            status: .dentro,
            rotuloMeta: "Meta 1.850",
            rotuloMedia: "Média 1.837"
        )
    }
}
#endif
