import SwiftUI

/// Seletor de modo em pílulas (Texto · Foto · Busca · Presets). Só texto, sem ícones.
public struct SegmentedPills<Valor: Hashable>: View {
    private let opcoes: [(valor: Valor, titulo: String)]
    @Binding private var selecao: Valor
    @Namespace private var trilho

    public init(_ opcoes: [(valor: Valor, titulo: String)], selecao: Binding<Valor>) {
        self.opcoes = opcoes
        _selecao = selecao
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(opcoes, id: \.valor) { opcao in
                let ativo = opcao.valor == selecao
                Button {
                    withAnimation(.snappy(duration: 0.25)) { selecao = opcao.valor }
                } label: {
                    Text(opcao.titulo)
                        .font(Font.fit7.subheadline.weight(ativo ? .semibold : .regular))
                        .foregroundStyle(ativo ? Color.fit7.textOnInverse : Color.fit7.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if ativo {
                                RoundedRectangle(cornerRadius: Radius.md - 3, style: .continuous)
                                    .fill(Color.fit7.inverseBg)
                                    .matchedGeometryEffect(id: "ativo", in: trilho)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(ativo ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.fit7.bgFill, in: .rect(cornerRadius: Radius.md, style: .continuous))
        .sensoryFeedback(.selection, trigger: selecao)
    }
}

#if DEBUG
private struct SegmentedPillsDemo: View {
    @State private var modo = "texto"
    var body: some View {
        SegmentedPills([("texto", "Texto"), ("foto", "Foto"), ("busca", "Busca"), ("presets", "Presets")], selecao: $modo)
    }
}

#Preview("SegmentedPills") {
    PreviewTemas { SegmentedPillsDemo() }
}
#endif
