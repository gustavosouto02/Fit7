import SwiftUI

/// Etapas da importação de um documento. Cada etapa concluída diz o que encontrou.
public struct ImportSteps: View {
    public enum Estado: Sendable, Equatable {
        case pendente, emAndamento, concluida, erro
    }

    public struct Etapa: Sendable, Identifiable {
        public let id: String
        public let titulo: String
        /// Resultado ("6 refeições · 1.701 kcal") ou o que fazer em caso de erro.
        public let detalhe: String?
        public let estado: Estado

        public init(id: String, titulo: String, detalhe: String? = nil, estado: Estado) {
            self.id = id
            self.titulo = titulo
            self.detalhe = detalhe
            self.estado = estado
        }
    }

    private let etapas: [Etapa]

    public init(_ etapas: [Etapa]) {
        self.etapas = etapas
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s4) {
            ForEach(etapas) { etapa in
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s3) {
                    icone(etapa.estado)
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(etapa.titulo)
                            .font(Font.fit7.callout)
                            .foregroundStyle(etapa.estado == .concluida ? Color.fit7.textPrimary : Color.fit7.textSecondary)
                        if let detalhe = etapa.detalhe {
                            Text(detalhe)
                                .font(Font.fit7.caption)
                                .monospacedDigit()
                                .foregroundStyle(etapa.estado == .erro ? Color.fit7.warning : Color.fit7.textSecondary)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private func icone(_ estado: Estado) -> some View {
        switch estado {
        case .concluida:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.fit7.positive)
        case .erro:
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Color.fit7.warning)
        case .emAndamento:
            ProgressView().controlSize(.small)
        case .pendente:
            Image(systemName: "circle").foregroundStyle(Color.fit7.textTertiary)
        }
    }
}

#if DEBUG
#Preview("ImportSteps") {
    PreviewTemas {
        ImportSteps([
            .init(id: "ler", titulo: "Ler o arquivo", detalhe: "3 páginas", estado: .concluida),
            .init(id: "formato", titulo: "Reconhecer o formato", detalhe: "Plano alimentar · WebDiet", estado: .concluida),
            .init(id: "estrutura", titulo: "Extrair refeições", detalhe: "6 refeições", estado: .concluida),
            .init(id: "taco", titulo: "Casar com a TACO", estado: .emAndamento),
            .init(id: "totais", titulo: "Conferir com os totais", estado: .pendente),
        ])
    }
}
#endif
