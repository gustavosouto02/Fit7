---
name: swift-modularization
description: Modularização do Fit7 com Swift Package Manager — targets, Package.swift, visibilidade e regras de import. Use ao criar um módulo ou target, mover código entre módulos, adicionar dependência externa ou mexer no Package.swift.
---

# Modularização com SPM (`Fit7Kit`)

## Estrutura

```
Fit7/
├── Fit7.xcodeproj            # só: app, widget, UI tests
├── Fit7App/                  # @main, AppContainer, rotas, Info.plist (CFBundleDocumentTypes)
├── Fit7Widget/
└── Fit7Kit/
    ├── Package.swift
    ├── Sources/
    │   ├── Core/
    │   ├── DesignSystem/      # + Resources/tokens.json
    │   ├── Domain/
    │   ├── Data/              # + Resources/taco.json
    │   ├── Infrastructure/
    │   ├── FeatureDiario/
    │   ├── FeatureSemana/
    │   ├── FeatureRegistro/
    │   ├── FeatureImportacao/
    │   └── FeatureAjustes/
    └── Tests/
        ├── DomainTests/  DataTests/  InfrastructureTests/
        ├── DesignSystemTests/   (snapshots)
        └── Feature*Tests/
```

## Package.swift (forma de referência)

```swift
// swift-tools-version: 6.0
import PackageDescription

let swiftSettings: [SwiftSetting] = [.enableUpcomingFeature("ExistentialAny")]

let package = Package(
    name: "Fit7Kit",
    defaultLocalization: "pt-BR",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "Fit7Kit", targets: ["FeatureDiario", "FeatureSemana", "FeatureRegistro", "FeatureImportacao", "FeatureAjustes", "Data", "Infrastructure"]),
    ],
    dependencies: [
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.17.0"),
    ],
    targets: [
        .target(name: "Core", swiftSettings: swiftSettings),
        .target(name: "Domain", swiftSettings: swiftSettings),
        .target(name: "DesignSystem", dependencies: ["Core"], resources: [.process("Resources")], swiftSettings: swiftSettings),
        .target(name: "Infrastructure", dependencies: ["Core"], swiftSettings: swiftSettings),
        .target(name: "Data", dependencies: ["Domain", "Infrastructure", "Core"], resources: [.process("Resources")], swiftSettings: swiftSettings),
        .target(name: "FeatureDiario", dependencies: ["Domain", "DesignSystem", "Core"], swiftSettings: swiftSettings),
        // … demais features com as mesmas dependências
        .testTarget(name: "DomainTests", dependencies: ["Domain"]),
        .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystem", .product(name: "SnapshotTesting", package: "swift-snapshot-testing")]),
    ]
)
```

A matriz de dependências do AGENTS.md é a lei. Se um import novo quebrar a matriz, a resposta é mover o código ou criar um protocolo, nunca adicionar a dependência.

## Visibilidade

- Padrão `internal`. Marque `public` só o que outro módulo usa: entidades e protocolos do `Domain`, componentes do `DesignSystem`, a `View` raiz e o ViewModel de cada feature, os construtores do `Data` que o `AppContainer` chama.
- `package` (Swift 5.9+) para o que só testes e módulos do mesmo pacote precisam.
- Evite `@testable import` fora de `DataTests`/`InfrastructureTests`; teste pela API pública.

## Criar um módulo novo

1. Só se ele tiver uma responsabilidade que não cabe nos existentes (ex.: `FeatureEvolucao` se Semana crescer demais).
2. Pasta em `Sources/`, target no `Package.swift` com dependências da matriz, target de teste.
3. Atualize a tabela de módulos do AGENTS.md e do plano.
4. Rode `swift build` e confira que nenhuma feature passou a importar `Data`.

## Dependências externas

- Mínimas. Hoje: só `swift-snapshot-testing` (testes).
- Antes de adicionar: existe API da Apple que resolve? (Charts, SwiftData, Observation, Swift Testing, Speech, VisionKit…)
- Nunca em `Domain`.

## Recursos

- `tokens.json` no `DesignSystem`, `taco.json` no `Data`, acessados por `Bundle.module`.
- O widget e o app compartilham dados pelo App Group `group.<bundle>.fit7`; o `ModelContainer` aponta para o container do grupo.
