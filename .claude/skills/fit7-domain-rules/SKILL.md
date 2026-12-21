---
name: fit7-domain-rules
description: Regras de negócio e fórmulas do Fit7 — orçamento semanal, média, saldo, meta adaptada, déficit real, gordura estimada, status, comparação com o plano da nutri. Use em qualquer cálculo, teste de domínio ou quando um número da tela parecer errado.
---

# Regras de domínio do Fit7

Tudo aqui vive em `Domain` como funções puras e tem teste com os números de exemplo abaixo.

## Definições

- **Semana**: 7 dias a partir de `Metas.inicioSemana` (padrão: segunda), no fuso do aparelho.
- **Dia fechado**: dia da semana anterior a hoje.
- **Dia sem registro**: dia fechado sem nenhum item. É **neutro**: fica fora da média e do déficit e conta como a meta no orçamento. Status próprio (`.semRegistro`), com toque para preencher depois.
- **Dias restantes**: hoje + dias até o fim da semana.

## Fórmulas

| Grandeza | Fórmula |
|---|---|
| Orçamento semanal `B` | `metaDiaria × 7` |
| Média atual | `Σ consumo(dias fechados com registro) ÷ nº desses dias` (nenhum → nil, mostra o orçamento) |
| Saldo restante | `B − Σ consumo(semana inteira, hoje incluído)`, dia sem registro valendo a meta |
| Média disponível (= meta de hoje) | `(B − Σ consumo(dias fechados)) ÷ dias restantes`, dia sem registro valendo a meta |
| Restam hoje | `metaDeHoje − consumo(hoje)` |
| Gasto do dia | `basal + ativo` (HealthKit); sem Watch → `tmbFallback + 0` |
| Déficit real | `Σ gasto − Σ consumo` dos dias com registro + hoje (dia sem registro fica fora dos dois lados) |
| Gordura estimada (kg) | `déficit ÷ 7.700` |
| Projeção da semana | `(gasto médio dos dias fechados × 7) − B` ÷ 7.700 |

Calorias de treino **nunca** alteram `metaDiaria`, `B` ou a meta de hoje.

## Status

| Escopo | Regra | Cor / rótulo |
|---|---|---|
| Dia | consumo ≤ 100% da meta | neutro / dentro |
| Dia | 100% < consumo ≤ 115% | `warning` / atenção |
| Dia | > 115% | `negative` na barra do dia |
| Semana | saldo < 0 | `negative` / acima do orçamento |
| Semana | média disponível < 90% da meta | `warning` / atenção |
| Semana | caso contrário | `positive` / dentro |

## Exemplo canônico (use como teste)

Meta 1.850 · semana seg 15 → dom 21 · hoje = quinta 18.
Consumo: seg 1.780 · ter 2.090 · qua 1.640 · qui 1.120 (parcial).
Gasto: basal 1.780/dia (quinta até agora 1.038) · ativo seg 780, ter 640, qua 910, qui 420.

| Resultado | Valor |
|---|---|
| Orçamento | 12.950 |
| Média atual | 1.837 (5.510 ÷ 3, arredondado) |
| Saldo restante | 6.320 |
| Média disponível / meta de hoje | 1.860 (7.440 ÷ 4) |
| Restam hoje | 740 |
| Gasto total | 9.128 |
| Déficit real | 2.498 |
| Gordura estimada | 0,32 kg |
| Projeção da semana | 0,64 kg |
| Status ter | atenção (113%) |
| Status da semana | dentro |

## Comparação com o plano da nutri

`CompararComPlano(itens, preset)`:
- Diferença de kcal total e de cada macro (`itens − preset`).
- Itens extras (no registro, fora do preset) e faltantes.
- Mensagem curta: "Mesmas kcal do plano · −16 g de proteína". "Mesmas kcal" quando |Δ| ≤ 5%.

Exemplo real: almoço registrado (arroz 80 g, feijão 70 g, abobrinha 100 g, frango grelhado 100 g, asa frita 70 g) ≈ 540 kcal, P 56 · C 35 · G 18, contra o Almoço do plano de 541 kcal, P 72 · C 51 · G 8 → "Mesmas kcal do plano · −16 g de proteína".

## Arredondamento e formato

- Cálculo em `Double`; exibição arredondada para inteiro (kcal, g) e 2 casas para kg.
- Valores negativos com U+2212. Formato pt_BR (`1.837`, `0,32`).
