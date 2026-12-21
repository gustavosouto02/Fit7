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
                VStack(spacing: Spacing.s4) {
                    SurfaceCard {
                        KPIValue("—", unidade: "kcal", rotulo: "Restam hoje")
                    }
                }
                .padding(Spacing.s4)
            }
            .background(Color.fit7.bgBase)
            .navigationTitle("Diário")
        }
        .overlay(alignment: .bottomTrailing) {
            Button(action: aoAdicionar) {
                Image(systemName: "plus")
                    .font(.title2.weight(.semibold))
                    .frame(width: Metrics.fabSize, height: Metrics.fabSize)
                    .foregroundStyle(Color.fit7.textOnInverse)
                    .background(Color.fit7.inverseBg, in: .circle)
            }
            .accessibilityLabel("Registrar refeição")
            .padding(Spacing.s4)
        }
    }
}

#Preview {
    DiarioView(aoAdicionar: {})
        .preferredColorScheme(.dark)
}
