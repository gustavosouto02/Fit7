# AGENTS.md — Fit7

Instruções para qualquer agente de código (Claude Code, Codex, Cursor) que trabalhe neste repositório. Leia inteiro antes da primeira alteração.

## O produto em uma frase

Fit7 é um app iOS nativo de controle calórico pela **média da semana**: o usuário tem uma meta diária, mas o controle é o orçamento de 7 dias. O app calcula o **déficit real** com o Apple Watch (HealthKit) e **importa o plano da nutricionista** (PDF) como presets.

Referências de design (fonte da verdade visual):
- Telas: https://claude.ai/artifact/4b2S185rkyi8ekxK8WsLte
- Design system: https://claude.ai/artifact/NgGK35jNjmW3HkVkpa6Q73
- Plano de implementação: https://claude.ai/artifact/6Up9ums3goDYnqiJEXGrpH

## Stack

- iOS 17+, Swift 6 (strict concurrency), SwiftUI, SwiftData, Swift Charts, HealthKit, VisionKit, PDFKit, Speech, WidgetKit, StoreKit 2.
- Pacote local `Fit7Kit` (SPM) com um target por módulo. O projeto Xcode tem só o app e o widget.
- Testes: Swift Testing, só os que passam na política abaixo. Sem testes de UI nem snapshots.
- Backend: `fit7-proxy` (repositório à parte, Cloudflare Workers) chama o Gemini com structured output. Só aceita pedidos assinados pelo App Attest e tem limite diário por aparelho. A chave nunca fica no app; o endereço vem do build setting `FIT7_PROXY_URL`.
- PDFs da nutri (WebDiet): lidos no aparelho (`LeitorDeDocumentoClient` com PDFKit/Vision + `WebDietParser`), sem IA e sem rede. A IA fica só para o registro por texto, foto e voz.

## Módulos e regra de dependência

```
Fit7App ──► Feature* ──► Domain ◄── Data ──► Infrastructure
   │            │                     │             │
   │            └──► DesignSystem ──► Core ◄────────┘
   └──► (composição: monta tudo e injeta)
```

| Módulo | Pode importar |
|---|---|
| `Fit7App` | tudo (é a raiz de composição) |
| `FeatureDiario`, `FeatureSemana`, `FeatureRegistro`, `FeatureImportacao`, `FeatureAjustes` | `Domain`, `DesignSystem`, `Core` |
| `Domain` | só `Foundation` |
| `Data` | `Domain`, `Infrastructure`, `Core` |
| `Infrastructure` | `Core` |
| `DesignSystem` | `Core` |
| `Core` | nada |

**Nunca**: Feature importar `Data`/`Infrastructure`; `Domain` importar SwiftUI, SwiftData ou HealthKit; DTO ou `@Model` sair do `Data`.

## Comandos

```bash
swift build --package-path Fit7Kit
swift test --package-path Fit7Kit
xcodebuild -scheme Fit7 -destination 'platform=iOS Simulator,name=iPhone 16' build
swiftformat . --lint && swiftlint --strict
```

Rode `swift test` antes de dizer que terminou.

## Convenções

- Domínio em **português** (`ItemRegistrado`, `Refeicao`, `CalcularResumoSemana`); sufixos técnicos em inglês (`Repository`, `Provider`, `Client`, `DTO`, `Mapper`, `ViewModel`).
- Casos de uso: `struct` com dependências por init e `callAsFunction`.
- ViewModels: `@MainActor @Observable final class`, estado em `enum Estado`.
- Tudo que cruza `async` é `Sendable`. Sem singletons; injeção pelo container do `Fit7App`.
- Números: `Locale(identifier: "pt_BR")`, `.monospacedDigit()` em todo número que muda.
- Nada de `print`: use `Logger` do `Core`.

## Regras de produto que o código não pode quebrar

1. Orçamento semanal = meta diária × 7. Média atual usa só dias fechados com registro; dia esquecido é neutro (vale a meta no orçamento).
2. Calorias de treino entram no déficit real; **nunca** aumentam a meta.
3. Kcal e macros vêm da TACO (ou Open Food Facts). A IA só sugere alimento e gramas.
4. Todo resultado de leitura automática (IA por texto, foto e voz; leitor do PDF) passa por revisão antes de gravar.
5. Navegação: abas Diário (inicial) · Semana · Ajustes. O + flutuante existe só no Diário.
6. O app é **sempre escuro**. Não existe tema claro: nada de código, preview ou ajuste para ele.
7. "Menos é mais": um número principal por card, detalhe um toque adiante, sem rodapé explicativo.
8. Nenhum dado do usuário sai do aparelho, exceto o texto/imagem enviado ao proxy para análise (que não guarda nada).

As fórmulas completas estão na skill `fit7-domain-rules`.

## Skills (em `.claude/skills/`)

| Skill | Use quando |
|---|---|
| `fit7-design-hig` | criar ou mudar qualquer tela ou componente visual |
| `swiftui-components` | criar componente do `DesignSystem` ou compor uma tela |
| `swift-clean-architecture` | criar caso de uso, repositório, ViewModel ou mexer em camadas |
| `swift-modularization` | criar módulo, mover arquivo entre módulos, mexer no `Package.swift` |
| `swift-protocols-dtos` | criar protocolo, DTO, mapeador ou integrar API/HealthKit/SwiftData |
| `fit7-domain-rules` | qualquer conta: média, saldo, déficit, status, comparação com plano |
| `gardener` | só quando o dono digitar `/gardener`: acha erros repetidos, apaga a cópia e cria uma checagem |

## Fluxo de trabalho do agente

1. Leia a skill da área antes de escrever código.
2. Mudança de regra de produto ou de arquitetura: pare e pergunte.
3. Regra de produto nova ou alterada: escreva o teste junto, com os números do design.
4. Toda tela nova: preview com dados falsos (`PreviewTemas`: tamanho normal e o máximo do app). O Dynamic Type vai até `xxxLarge` (`.limiteDeTextoFit7()` na raiz); tamanhos de acessibilidade não passam disso.
5. Commits em Conventional Commits, em português: `feat(diario): repetir refeição de ontem`.

## Política de testes

Poucos testes, todos com valor. Antes de escrever um, responda: **que bug real ele pega que o compilador, o tipo e o preview não pegam?** Se a resposta for fraca, não escreva.

**Teste:**
- Regras de produto e contas do domínio (média, saldo, meta de hoje, déficit, dia sem registro), com os números do design.
- Fronteiras com o mundo de fora: mapeadores de resposta da IA, do Open Food Facts e do PDF, com fixture real.
- Persistência onde dá para perder ou duplicar dado (atualizar sem duplicar, migração).
- Critérios de "pronto quando" do plano (ex.: busca da TACO em menos de 50 ms).
- Todo bug corrigido ganha um teste de regressão que falhava antes.

**Não teste:**
- Init, getter, soma, `switch` que só devolve um valor, código que repete a implementação.
- UI: nada de XCUITest nem snapshot de componente. Tela se valida no preview (tamanho normal e o máximo do app).
- ViewModel que só repassa estado, comportamento do SwiftUI/SwiftData/Foundation.

Prefira um teste com o caso real a vários casos sintéticos. Teste que ninguém consegue explicar o motivo é apagado.

## Gardener no Fit7

A skill `gardener` (de terceiros, só roda com `/gardener`) sobe cada erro repetido para a checagem mais forte possível. No Fit7, cada degrau é:

1. **Estrutura**: fronteira de módulo SPM e `internal`/`package`. Ex.: Feature que importa `Data` não compila.
2. **Tipos**: `enum` no lugar de `String`/`Bool`, valores não opcionais, `Kcal` e `Gramas` como tipos próprios.
3. **Lint**: `custom_rules` no `.swiftlint.yml`, com mensagem que diz o que usar. Ex.: `Use Formatadores.kcal do Core`.
4. **Teste**: Swift Testing no módulo afetado, só se passar na política de testes.
5. **Linha neste arquivo**: por último, só para decisão de julgamento.

Um PR pequeno por erro, no padrão de commits acima. Nunca faça merge sem o dono aprovar.
