#if DEBUG
import SwiftUI

/// Todos os componentes numa tela só, para revisar o design system de uma vez no canvas do Xcode.
struct Catalogo: View {
    @State private var modo = "texto"
    @State private var gramas = 80
    @State private var almocoAberto = true
    @State private var dia = Date(timeIntervalSince1970: 1_766_275_200)

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s6) {
            SurfaceCard("Visão semanal", variante: .hero) {
                StatusBadge("Dentro", tipo: .positivo)
            } conteudo: {
                KPIValue("1.837", unidade: "kcal/dia", rotulo: "Média diária", tamanho: .hero)
            }
            MacroBar([
                .init(.proteina, gramas: 138, meta: 190),
                .init(.carboidrato, gramas: 160, meta: 177),
                .init(.gordura, gramas: 41, meta: 30),
            ])
            SegmentedPills([("texto", "Texto"), ("foto", "Foto"), ("busca", "Busca"), ("presets", "Presets")], selecao: $modo)
            HStack {
                PresetChip("Almoço A") {}
                PresetChip("Todos", icone: nil) {}
            }
            MealCard("Almoço", subtotal: "540 kcal", aberto: $almocoAberto) {
                FoodRow("Arroz, tipo 1, cozido", gramas: "80 g", kcal: "102")
                FoodRow("Asinha de frango frita", gramas: "70 g", kcal: "204", estimado: true)
            }
            GramStepper(valor: $gramas)
            SwapChips([.init(nome: "Purê de abóbora", gramas: "240 g"), .init(nome: "Mandioca", gramas: "100 g")])
            ImportSteps([
                .init(id: "ler", titulo: "Ler o arquivo", detalhe: "3 páginas", estado: .concluida),
                .init(id: "taco", titulo: "Casar com a TACO", estado: .emAndamento),
            ])
            Button("Adicionar ao Almoço · 588 kcal") {}
                .buttonStyle(.fit7Primario)
        }
    }
}

#Preview("Catálogo") {
    PreviewTemas { Catalogo() }
}
#endif
