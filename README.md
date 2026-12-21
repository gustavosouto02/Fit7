# Fit7

App iOS de controle calórico pela **média da semana**. Você tem uma meta diária, mas o que importa é o orçamento de 7 dias: um dia acima é compensado nos outros. O **déficit real** vem do Apple Watch (HealthKit) e o **plano da nutricionista** (PDF) vira presets de refeição.

## Ideia em números

Meta de 1.850 kcal → orçamento de 12.950 kcal na semana. Se até quarta você comeu 5.510, a meta de hoje se adapta para 1.860 (o que sobrou ÷ dias restantes). Calorias de treino entram no déficit, nunca aumentam a meta.

## Stack

- iOS 17+, Swift 6, SwiftUI, SwiftData, Swift Charts, HealthKit
- Clean Architecture em um pacote SPM local (`Fit7Kit`), um módulo por camada e por feature
- IA (Gemini) só por um proxy próprio; kcal e macros sempre da TACO / Open Food Facts

## Estrutura

```
Fit7/
├── Fit7.xcodeproj      # só o app (widget e UI tests entram nas próximas fases)
├── Fit7App/            # @main, AppContainer (composição), abas, Info.plist
└── Fit7Kit/            # pacote SPM
    ├── Sources/
    │   ├── Core/ Domain/ DesignSystem/ Data/ Infrastructure/
    │   └── FeatureDiario/ FeatureSemana/ FeatureRegistro/ FeatureImportacao/ FeatureAjustes/
    └── Tests/DomainTests/
```

As dependências apontam para o `Domain`, que só importa `Foundation`. Features nunca importam `Data` nem `Infrastructure`. A tabela completa está no [AGENTS.md](AGENTS.md).

## Rodar

```bash
open Fit7.xcodeproj                      # rode o esquema Fit7 no simulador
swift test --package-path Fit7Kit        # testes de domínio no terminal
```

## Status

**Fase 0 — fundação.** Projeto, módulos, design tokens, as três abas e as regras da semana com testes (exemplo canônico). O resto segue as fases do plano.

## Documentação

- [Plano de implementação](https://claude.ai/artifact/6Up9ums3goDYnqiJEXGrpH)
- [Telas](https://claude.ai/artifact/4b2S185rkyi8ekxK8WsLte)
- [Design system](https://claude.ai/artifact/NgGK35jNjmW3HkVkpa6Q73)
- [AGENTS.md](AGENTS.md) e `.claude/skills/` para agentes de código (Claude Code, Codex, Cursor)
