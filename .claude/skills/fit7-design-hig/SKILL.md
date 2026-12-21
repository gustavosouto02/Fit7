---
name: fit7-design-hig
description: Regras visuais e de interação do Fit7 (Apple HIG, só tema escuro, menos é mais). Use ao criar ou alterar qualquer tela, componente, cor, tipografia, espaçamento, animação ou texto de interface.
---

# Design do Fit7 — Apple HIG + "menos é mais"

Fonte da verdade: design system https://claude.ai/artifact/NgGK35jNjmW3HkVkpa6Q73 e canvas https://claude.ai/artifact/4b2S185rkyi8ekxK8WsLte. Se o código e o canvas divergirem, o canvas vence; se o canvas contradisser uma regra abaixo, pergunte.

## Princípios (em ordem de prioridade)

1. **Os números são a interface.** Sem ilustração, mascote, confete ou streak.
2. **Menos é mais.**
   - Um número principal por card. Uma pergunta por card.
   - Detalhe mora um toque adiante (card → tela de detalhe; linha → detalhe do item).
   - Sem rodapé explicativo. Educação vai para onboarding e estados vazios.
   - Linha de lista = 1 linha de texto + valor. Subtítulo só quando diferencia (medida da nutri, item estimado).
   - Rótulo só se o número for ambíguo. Unidade aparece uma vez por grupo (ex.: "kcal" no cabeçalho da refeição, não em cada linha).
   - Badge só para atenção (laranja) ou status da semana.
   - Criar/editar/importar fica em Ajustes. Diário e Semana só registram e mostram.
   - Ícone em linha só quando a linha leva a outra área.
3. **Uma mão, menos de 5 segundos para registrar.** Ações frequentes nos 40% inferiores da tela.
4. **Nativo primeiro**: `TabView`, `.sheet` + `presentationDetents`, `List` + `swipeActions`, `Picker(.segmented)`, `Toggle`, `Stepper`, `Menu`. Custom só onde o sistema não tem peça (WeekChart, MacroBar, PresetChip).

Antes de adicionar qualquer elemento, pergunte: "se eu tirar isto, o usuário perde informação para decidir algo agora?" Se não, não adicione.

## Navegação

- `TabView` com 3 abas: **Diário** (inicial, `fork.knife`) · **Semana** (`chart.bar.fill`) · **Ajustes** (`gearshape.fill`).
- Botão **+** flutuante (56 pt, `inverse-bg`, única sombra do app) só no Diário, canto inferior direito, 16 pt acima da tab bar. Some ao rolar para baixo.
- Registro abre em `.sheet` com `presentationDetents([.medium, .large])`; o título do sheet é a refeição de destino ("Almoço ▾").
- Ajustes: grupo de metas + linhas que fazem push para Presets, Nutricionista, Apple Saúde.

## Cores (tokens — nunca hex no código de tela)

O app é **sempre escuro** (`UIUserInterfaceStyle = Dark`). O `tokens.json` ainda guarda valores claros, mas o código ignora; não crie nada para tema claro.

| Token | Cor | Uso |
|---|---|---|
| `bgBase` | #000000 | fundo |
| `bgSurface` | #161618 | cards, com borda `borderHairline` 1 pt |
| `bgElevated` | #1C1C1E | sheets |
| `bgFill` | #2C2C2E | controles, chips, trilhos |
| `textPrimary` | #FFFFFF | números, títulos |
| `textSecondary` | #8E8E93 | rótulos e unidades (não usar sobre `bgFill`) |
| `textTertiary` | #636366 | só ícone inativo/desabilitado, nunca informação |
| `positive` | #30D158 | dentro da meta, déficit, sync |
| `warning` | #FF9F0A | atenção, item estimado |
| `negative` | #FF453A | orçamento semanal estourado, destrutivo |
| `macroProtein` / `macroCarb` / `macroFat` | #64D2FF / #FFD426 / #DA8FFF | P / C / G, sempre com a letra |
| `inverseBg` | #FFFFFF | CTA primário e segmento ativo |

- Vermelho é só para o **orçamento semanal** estourado. Um dia acima da meta é laranja na barra daquele dia, nunca vermelho no app.
- Status nunca depende só de cor: sempre palavra ou SF Symbol junto.
- Texto ≥ 4.5:1 sobre o fundo escuro.

## Tipografia

- KPIs: `.system(size:, weight: .bold, design: .rounded).monospacedDigit()` — hero 56, large 34, medium 22, small 15.
- UI: estilos do Dynamic Type (`.largeTitle`, `.title2`, `.headline`, `.body`, `.subheadline`, `.footnote`, `.caption`), nunca tamanho fixo fora dos KPIs.
- `.monospacedDigit()` em todo número que muda. Unidade menor e `textSecondary` ao lado do número.
- Formatação pt_BR: `1.837`, `−0,32 kg` (sinal de menos U+2212).

## Espaço e forma

- Grid de 8 pt; margem lateral 16; padding de card 16 (hero 20); 24 entre seções; 12 entre cards.
- Raios `.continuous`: card 16, hero 20, campo 12, chip/botão pill.
- Alvo de toque ≥ 44×44 pt (chips de 36 pt com `contentShape` maior).
- Sem sombra, exceto o + flutuante.

## Movimento e háptica

- Números: `.contentTransition(.numericText())` + `withAnimation(.snappy)`.
- Registro concluído: `.sensoryFeedback(.success)`; stepper: `.selection`; apagar: `.impact(weight: .medium)` + toast Desfazer 4 s.
- IA carregando: esqueleto com a forma do resultado (`.redacted(reason: .placeholder)` + shimmer), nunca spinner de tela cheia.
- `@Environment(\.accessibilityReduceMotion)`: sem shimmer, sem barras crescendo.

## Acessibilidade (obrigatório em toda tela)

- `accessibilityLabel` em frase para KPIs ("Média da semana: 1.837 quilocalorias por dia, dentro da meta").
- Gráficos com `AXChartDescriptorRepresentable`.
- Dynamic Type até AX3: cards empilham com `ViewThatFits`.
- Dynamic Type vai até `xxxLarge` (`DynamicTypeSize.fit7Maximo`, aplicado na raiz com `.limiteDeTextoFit7()`). Preview com `PreviewTemas` (normal e no máximo).

## Voz do texto

Curta, numérica, sem julgamento, sem exclamação, sem emoji. "Restam 740", não "Você ainda pode comer 740 kcal!".

## Checklist antes de entregar uma tela

- [ ] Só tokens e componentes do `DesignSystem`
- [ ] Nenhum elemento sobrando (passou no teste do "se eu tirar")
- [ ] Previews: normal, texto no máximo (xxxLarge), estado vazio, carregando, erro
- [ ] VoiceOver lê cada número com contexto
- [ ] Alvos ≥ 44 pt
