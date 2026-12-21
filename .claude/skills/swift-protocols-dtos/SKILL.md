---
name: swift-protocols-dtos
description: Protocolos (portas), DTOs e mapeadores no Fit7 — contratos entre camadas, integração com API do proxy, Open Food Facts, HealthKit, SwiftData e PDF. Use ao criar um protocolo, um DTO, um mapeador, ou integrar qualquer fonte externa de dados.
---

# Protocolos, DTOs e mapeadores

## Os três contratos

| Contrato | Onde | Forma | Exemplo |
|---|---|---|---|
| Porta | `Domain` | `protocol` `Sendable`, métodos `async throws`, tipos do domínio | `RegistroRepository`, `AnalisadorDeRefeicao`, `GastoEnergeticoProvider` |
| DTO | `Data` (ou `Infrastructure` para respostas cruas) | `struct` `Codable`/`Sendable`, espelho **exato** da fonte (nomes, opcionais) | `ItemAnalisadoDTO`, `OpenFoodFactsProductDTO`, `PlanoImportadoDTO` |
| Mapeador | `Data` | `enum XMapper` com `static func`, puro, testado | `ItemAnalisadoMapper.toDomain(_:base:)` |

Entidade de domínio **nunca** é `Codable` por conveniência de API. Se a API mudar, muda o DTO e o mapeador, nunca a entidade.

## Nomes

- Protocolos pelo papel: `…Repository` (persistência), `…Provider` (fonte de dados do sistema), `…Client` (rede/SDK), `…Service` só se nenhum serve.
- Implementações pelo meio: `SwiftDataRegistroRepository`, `HealthKitGastoProvider`, `ProxyAnalisadorDeRefeicao`, `InMemoryRegistroRepository` (testes/preview).
- DTO: sufixo `DTO`. Mapeador: sufixo `Mapper`.

## Protocolos

```swift
public protocol PresetRepository: Sendable {
    func todos() async throws -> [Preset]
    func preset(id: Preset.ID) async throws -> Preset
    func salvar(_ preset: Preset) async throws
    func remover(id: Preset.ID) async throws
}
```

- Pequenos e focados (Interface Segregation). Se uma tela só lê, crie `PresetLeitura` separado.
- Sem tipos de framework na assinatura (`HKQuantitySample`, `PersistentModel`, `URLRequest` ficam fora).
- Erros: `enum` de erro do domínio (`ErroDeRegistro.semConexao`, `.alimentoNaoEncontrado`), mapeado na implementação.

## DTOs

```swift
// Resposta do proxy: POST /v1/importar/plano
struct PlanoImportadoDTO: Decodable, Sendable {
    struct ItemDTO: Decodable, Sendable {
        let alimento: String
        let medidaCaseira: String?
        let gramas: Double
        let trocas: [ItemDTO]?
    }
    struct RefeicaoDTO: Decodable, Sendable {
        let nome: String
        let horario: String?          // "17:00" ou nil
        let itens: [ItemDTO]
    }
    struct TotaisDTO: Decodable, Sendable {
        let kcal: Double, proteina: Double, carboidrato: Double, gordura: Double
    }
    let refeicoes: [RefeicaoDTO]
    let totais: TotaisDTO?
}
```

- Decoder único com `keyDecodingStrategy` explícito e datas ISO 8601.
- Campos que a fonte pode omitir são opcionais no DTO; o mapeador decide o padrão.
- JSON de exemplo real em `Tests/DataTests/Fixtures/` para cada DTO.

## Mapeadores

```swift
enum PlanoImportadoMapper {
    static func toDomain(_ dto: PlanoImportadoDTO, base: FoodDatabase) -> PlanoImportado {
        let presets = dto.refeicoes.enumerated().map { indice, refeicao in
            Preset(
                nome: nomeUnico(refeicao.nome, indice: indice, em: dto.refeicoes),   // "Café da manhã A/B/C"
                refeicaoPadrao: Refeicao(nomeDoPlano: refeicao.nome),
                itens: refeicao.itens.map { item(from: $0, base: base) },
                origem: .planoNutri
            )
        }
        return PlanoImportado(presets: presets, metaSugerida: dto.totais.map(MetaMapper.toDomain))
    }
}
```

- Puros: sem rede, sem banco, sem relógio. Recebem o que precisam (ex.: `FoodDatabase` para casar com a TACO).
- **Kcal e macros sempre da TACO/Open Food Facts**, nunca do DTO da IA. Totais do PDF só para conferência (>5% de diferença = aviso).
- Item sem correspondência ou com `confianca < 0.6` → `estimado = true`.

## SwiftData

- `@Model` vive em `Data/Persistence/`, nome com sufixo `Record` (`ItemRegistradoRecord`).
- Mapeador `Record ↔ Entidade` como qualquer DTO. Views e ViewModels nunca veem `@Model`.
- `ModelActor` para escrita fora da main thread.

## HealthKit

- `HealthKitGastoProvider: GastoEnergeticoProvider` usa `HKStatisticsCollectionQuery` diário para `basalEnergyBurned` e `activeEnergyBurned`.
- Dia sem amostra de basal → `GastoDiario(fonte: .tmb, basal: metas.tmbFallback, ativo: 0)`.
- Escrita (avaliações): `bodyMass`, `bodyFatPercentage`, `leanBodyMass`, `waistCircumference`, com a data da avaliação.

## Testes (só os que valem, ver AGENTS.md)

- Mapeador de fonte externa (IA, Open Food Facts, PDF): fixture JSON real → entidade esperada. É onde a API muda sem aviso.
- Repositório SwiftData: só o que pode perder ou duplicar dado, com `ModelConfiguration(isStoredInMemoryOnly: true)`.
- Cliente HTTP: só o tratamento de erro e o parse, com `URLProtocol` stub; nada de rede na CI.
- Não teste mapeador trivial campo a campo nem CRUD que só chama o SwiftData.
