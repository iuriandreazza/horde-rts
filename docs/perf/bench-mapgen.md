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
