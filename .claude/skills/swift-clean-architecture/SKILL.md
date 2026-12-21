---
name: swift-clean-architecture
description: Clean Architecture do Fit7 em Swift — camadas, casos de uso, repositórios, ViewModels e injeção de dependência. Use ao criar ou alterar um caso de uso, repositório, ViewModel, fluxo de dados ou ao decidir onde um código deve morar.
---

# Clean Architecture no Fit7

## Camadas (de dentro para fora)

| Camada | Módulo | Contém | Não pode |
|---|---|---|---|
| Domínio | `Domain` | entidades (struct), regras puras, casos de uso, **protocolos** (portas) | importar SwiftUI, SwiftData, HealthKit, URLSession |
| Dados | `Data` | implementações dos protocolos, `@Model`, DTOs, mapeadores | expor `@Model`/DTO para fora |
| Plataforma | `Infrastructure` | clientes de HealthKit, HTTP, TACO, PDF/OCR, Speech, VisionKit | conhecer entidades do domínio (fala em tipos próprios/DTOs) |
| Apresentação | `Feature*` | Views + ViewModels | importar `Data` ou `Infrastructure` |
| Composição | `Fit7App` | container, rotas, ciclo de vida | conter regra de negócio |

Regra: **dependências apontam para dentro**. O domínio define o que precisa (protocolo); as camadas de fora implementam.

## Onde cada coisa mora

- Uma conta (média, saldo, déficit, status)? → função pura no `Domain` + teste. Veja a skill `fit7-domain-rules`.
- Buscar/salvar algo? → protocolo `XRepository` no `Domain`, implementação `SwiftDataXRepository` no `Data`.
- Falar com sistema/rede? → protocolo `XProvider`/`XClient` no `Domain` (se o domínio precisa) ou no `Infrastructure` (se só o `Data` precisa).
- Formatar para a tela (string, cor de status)? → ViewModel.
- Decidir navegação? → feature expõe intenção (`onAbrirRegistro`); o `Fit7App` resolve.

## Caso de uso

```swift
public struct RegistrarPreset: Sendable {
    let presets: PresetRepository
    let registros: RegistroRepository
    let relogio: Relogio                      // protocolo para "agora", testável

    public init(presets: PresetRepository, registros: RegistroRepository, relogio: Relogio) { … }

    public func callAsFunction(_ id: Preset.ID, em refeicao: Refeicao? = nil) async throws -> [ItemRegistrado] {
        let preset = try await presets.preset(id: id)
        let destino = refeicao ?? preset.refeicaoPadrao ?? Refeicao.sugerida(para: relogio.agora)
        let itens = preset.itens.map { ItemRegistrado(alimento: $0.alimento, gramas: $0.gramas, refeicao: destino, data: relogio.agora, origem: .preset) }
        try await registros.salvar(itens)
        return itens
    }
}
```

- Um caso de uso = uma intenção do usuário. Nome no imperativo em português.
- `struct`, `Sendable`, dependências por init, `callAsFunction`.
- Sem estado mutável. Sem acesso a `Date()` direto: use `Relogio`.
- Casos de uso da IA (`AnalisarTexto`, `AnalisarFoto`) **devolvem sugestões e nunca gravam**; quem grava é `RegistrarItens` depois da revisão.

## ViewModel

```swift
@MainActor @Observable
public final class DiarioViewModel {
    public private(set) var estado: Estado = .carregando
    private let carregarDia: CarregarDia
    private let registrarPreset: RegistrarPreset

    public init(carregarDia: CarregarDia, registrarPreset: RegistrarPreset) { … }

    public func aoAparecer(dia: Date) async { … }
    public func tocouPreset(_ id: Preset.ID) async { … }      // nomes de evento, não de implementação

    public enum Estado: Equatable { case carregando, vazio, pronto(DiarioTela), erro(String) }
}
```

- Recebe casos de uso, nunca repositórios.
- Expõe **um** estado de tela já formatado (`DiarioTela` com strings/números prontos para componentes).
- Métodos nomeados por evento de UI (`tocouPreset`, `aoAparecer`).
- Erros viram estado; nunca `fatalError` nem `try!`.

## Injeção de dependência

- `Fit7App/AppContainer.swift` cria clientes → repositórios → casos de uso → factories de ViewModel.
- Previews e testes usam `AppContainer.preview` / dublês (`InMemoryRegistroRepository`, `FixedRelogio`).
- Sem singletons, sem `@Environment` para serviços de domínio (só para coisas de UI).

## Checklist

- [ ] A dependência aponta para dentro?
- [ ] A regra nova tem teste no `Domain`?
- [ ] Se o ViewModel tem lógica própria (não só repassa estado), ela tem teste?
- [ ] Nenhum DTO/`@Model` atravessou a fronteira do `Data`?
