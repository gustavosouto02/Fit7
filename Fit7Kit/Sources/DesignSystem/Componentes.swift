import SwiftUI

/// Card base: fundo de superfície, raio 20, padding 16.
public struct SurfaceCard<Conteudo: View>: View {
    private let conteudo: Conteudo

    public init(@ViewBuilder conteudo: () -> Conteudo) {
        self.conteudo = conteudo()
    }

    public var body: some View {
        conteudo
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Fit7Espaco.m)
            .background(Fit7Cor.superficie, in: .rect(cornerRadius: Fit7Raio.card))
    }
}

/// Número principal de um card. Um por card ("menos é mais").
public struct KPIValue: View {
    private let rotulo: String
    private let valor: String
    private let unidade: String?
    private let cor: Color

    public init(_ rotulo: String, valor: String, unidade: String? = nil, cor: Color = Fit7Cor.textoPrimario) {
        self.rotulo = rotulo
        self.valor = valor
        self.unidade = unidade
        self.cor = cor
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Fit7Espaco.xs) {
            Text(rotulo)
                .font(.subheadline)
                .foregroundStyle(Fit7Cor.textoSecundario)
            HStack(alignment: .firstTextBaseline, spacing: Fit7Espaco.xs) {
                Text(valor)
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(cor)
                    .contentTransition(.numericText())
                if let unidade {
                    Text(unidade)
                        .font(.headline)
                        .foregroundStyle(Fit7Cor.textoSecundario)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    SurfaceCard {
        KPIValue("Restam hoje", valor: "740", unidade: "kcal")
    }
    .padding()
    .background(Fit7Cor.fundo)
}
