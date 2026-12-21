import DesignSystem
import SwiftUI

/// Aba inicial. O + flutuante existe só aqui.
public struct DiarioView: View {
    private let aoAdicionar: () -> Void

    public init(aoAdicionar: @escaping () -> Void) {
        self.aoAdicionar = aoAdicionar
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Fit7Espaco.m) {
                    SurfaceCard {
                        KPIValue("Restam hoje", valor: "—", unidade: "kcal")
                    }
                }
                .padding(Fit7Espaco.m)
            }
            .background(Fit7Cor.fundo)
            .navigationTitle("Diário")
        }
        .overlay(alignment: .bottomTrailing) {
            Button(action: aoAdicionar) {
                Image(systemName: "plus")
                    .font(.title2.weight(.semibold))
                    .frame(width: 56, height: 56)
                    .foregroundStyle(Fit7Cor.fundo)
                    .background(Fit7Cor.textoPrimario, in: .circle)
            }
            .accessibilityLabel("Registrar refeição")
            .padding(Fit7Espaco.m)
        }
    }
}

#Preview {
    DiarioView(aoAdicionar: {})
        .preferredColorScheme(.dark)
}
