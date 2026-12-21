---
name: swiftui-components
description: Como criar e usar componentes SwiftUI no módulo DesignSystem do Fit7 e compor telas com eles. Use ao criar um componente reutilizável, montar uma tela, ou quando houver código de UI repetido.
---

# Componentização em SwiftUI (módulo `DesignSystem`)

## Quando algo vira componente

- Aparece em 2+ telas, **ou** tem regra visual própria (estados, acessibilidade), **ou** existe no design system (lista abaixo).
- Composição de tela (layout de uma feature) **não** é componente: fica na feature.

## Catálogo do Fit7 (nomes fixos)

`SurfaceCard`, `KPIValue`, `WeekChart`, `MacroBar`, `StatusBadge`, `DaySelector`, `PresetChip`, `MealCard`, `FoodRow`, `GramStepper`, `SegmentedPills`, `PrimaryButton`, `AISkeleton`, `SwapChips`, `ImportSteps`, `EvolutionChart`, `TabBarFAB`, `SettingsRow`.

Guia de cada um (anatomia, estados, SwiftUI de referência): https://claude.ai/artifact/NgGK35jNjmW3HkVkpa6Q73 → Components.

## Regras de API

1. **Componente não conhece o domínio.** Recebe valores prontos (`String`, `Int`, `Double`, enums do próprio DesignSystem), nunca `ItemRegistrado` ou `ResumoSemana`. A feature converte entidade → valores.
2. **Dados entram por init, ações saem por closure** (`onTap: () -> Void`, `onChange: (Int) -> Void`). Estado de UI efêmero (expandido, pressionado) é `@State` interno; estado de negócio é `@Binding` ou vem do ViewModel.
3. **Estilos para variações**: prefira `ButtonStyle`, `GroupBoxStyle`, `ProgressViewStyle`, `LabelStyle` a flags booleanas. Use enum `Variant` quando houver 2–4 variações fixas.
4. **Tokens só por extensão**: `Color.fit7.bgSurface`, `Font.fit7.kpiHero`, `Spacing.s4`, `Radius.lg`. Nada de literal de cor ou de tamanho dentro do componente (exceto 0/1).
5. `public` só no que a feature usa. Inits com valores padrão razoáveis.
6. Acessibilidade embutida: o componente define `accessibilityElement(children: .combine)` e o label padrão; a feature pode sobrescrever.

## Esqueleto

```swift
public struct KPIValue: View {
    public enum Size { case hero, large, medium, small }

    let label: String?
    let value: Int
    let unit: String
    let size: Size
    let tint: Color

    public init(_ value: Int, unit: String, label: String? = nil, size: Size = .large, tint: Color = .fit7.textPrimary) {
        self.value = value; self.unit = unit; self.label = label; self.size = size; self.tint = tint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let label { Text(label).font(.footnote).foregroundStyle(Color.fit7.textSecondary) }
            HStack(alignment: .firstTextBaseline, spacing: Spacing.s1) {
                Text(value, format: .number.locale(.ptBR))
                    .font(size.font).monospacedDigit().foregroundStyle(tint)
                    .contentTransition(.numericText(value: Double(value)))
                Text(unit).font(.subheadline.weight(.medium)).foregroundStyle(Color.fit7.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("KPIValue") {
    VStack(alignment: .leading, spacing: 24) {
        KPIValue(1837, unit: "kcal/dia", label: "Média diária", size: .hero)
        KPIValue(2498, unit: "kcal", size: .large, tint: .fit7.positive)
    }
    .padding().background(Color.fit7.bgBase)
}
```

## Composição de tela

- Uma tela = `struct XView: View` na feature, que recebe o ViewModel e só arranja componentes.
- Quebre `body` em `private var` ou subviews `private struct` quando passar de ~60 linhas.
- Listas: `List` com `.listStyle(.insetGrouped)` e `.scrollContentBackground(.hidden)` quando o design pedir grupos; `LazyVStack` para dashboards (Semana).
- Sem lógica de negócio na View: formatação de número e cor de status vêm prontas do ViewModel (ex.: `statusSemana: StatusBadge.Kind`).

## Previews (sem testes de UI)

- Todo componente: `#Preview` com os estados principais dentro de `PreviewTemas` (tamanho normal e o máximo do app, `xxxLarge`). Não existe tema claro.
- Componentes não têm teste de snapshot nem de UI (política de testes do AGENTS.md). A lógica que vale testar mora no `Domain` ou no ViewModel.
