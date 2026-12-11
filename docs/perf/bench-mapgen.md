# Bench — Geração de mapa (mapgen)

Método: script descartável em `tools/ci/` — 100 esqueletos com seeds 1000..1099,
`Time.get_ticks_msec()` por geração, Godot 4.3-stable headless (macOS).
O número mede só o estágio 1 (esqueleto); WFC e validador ainda não existem.

## M2-01a — Esqueleto (2026-12-11)

| Métrica | Valor |
|---|---|
| n | 100 |
| média | 37.73 ms |
| p50 | 37 ms |
| p95 | 40 ms |
| max | 41 ms |

Orçamento (prompt §7): mapa inteiro média ≤ 1,5 s, p95 ≤ 2,5 s.
O esqueleto consome ~2,5% do orçamento de média; sobra ~1,4 s para WFC + validador.

### Re-medição após refactor (split em grid/streets/anchors, 2026-12-11)

`Time.get_ticks_usec()`, mesmas seeds 1000..1099.

| Métrica | Valor |
|---|---|
| média | 35.79 ms |
| p50 | 34.91 ms |
| p95 | 39.45 ms |
| max | 65.59 ms |

### Re-medição após correções do review ciclo 1 (2026-12-11)

| Métrica | Valor |
|---|---|
| média | 32.80 ms |
| p50 | 32.17 ms |
| p95 | 35.98 ms |
| max | 40.70 ms |

### Medição final após o review ciclo 4 (2026-12-11)

| Métrica | Valor |
|---|---|
| média | 36.50 ms |
| p50 | 36.22 ms |
| p95 | 38.90 ms |
| max | 41.70 ms |

Sem otimização aplicada — número registrado como baseline
(AGENTS.md 5: não otimizar antes de medir).

## M2-01b — Tabela de adjacência (2026-12-11)

13 módulos → 44 variantes (rotações idênticas descartadas). Carregar os `.tres` + montar
a tabela: **13.88 ms** (1 execução, headless). Orçamento: ≤ 200 ms por carregamento.

## M2-01b — Solver WFC (2026-12-11)

Perfil antes de otimizar (seed 42, 49 quadras, instrumentação temporária): total 2193 ms,
**busca de menor entropia 1641 ms (75%)**, propagação 325 ms, sorteio + snapshot 30 ms.
Causa: popcount de toda célula a cada decisão. Correção: contador de opções por
célula mantido a cada mudança de máscara → seed 42 caiu para 1003 ms.

Medição após a correção:

| Métrica | Valor | Orçamento |
|---|---|---|
| Quadra isolada 12×12 (n=50) | avg 13.0 ms, p95 13.9 ms, max 14.6 ms | ≤ 120 ms |
| Mapa inteiro, só WFC (n=20, seeds 1000..1019) | avg 1183.7 ms, p50 1130.0 ms, p95 2190.7 ms | mapa inteiro: avg ≤ 1,5 s, p95 ≤ 2,5 s |
| Falhas / tentativas / backtracks (mesmas 20 seeds) | 0 / máx 1 / máx 0 | — |

Risco para o M2-01c: somando esqueleto (~36 ms) e WFC, sobram ~0,3 s na média e ~0,3 s
no p95 para validador e regenerações com seed+1. Uma regeneração do mapa inteiro estoura
o orçamento. Medir no harness de 200 seeds antes de otimizar.

## M2-01b2 — Lotes (2026-12-11)

Mesmas seeds do M2-01b (1000..1019), headless, medido no estado final da branch (após os ciclos de
revisão). Os lotes restringem o domínio de cada célula (sala única + pátio de variante única), então
quase não há propagação nem backtracking.

| Métrica | Valor | Antes (M2-01b) |
|---|---|---|
| Só WFC, mapa inteiro (n=20) | avg 286 ms, p50 268 ms, p95 355 ms, max 425 ms | avg 1184 ms, p95 2191 ms |
| Esqueleto + lotes + máscaras + WFC (n=20) | avg 349 ms, p50 333 ms, p95 416 ms, max 540 ms | — |
| Máscaras de lote (n=20) | avg 11.4 ms, p95 13.7 ms | — |
| Falhas | 0 | 0 |

Folga para o M2-01c: ~1,15 s na média e ~2,1 s no p95 dentro do orçamento do mapa inteiro
(avg ≤ 1,5 s, p95 ≤ 2,5 s). Cabem cerca de 3 regenerações completas na média.
