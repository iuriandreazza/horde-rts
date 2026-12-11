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

Sem otimização aplicada — número registrado como baseline
(AGENTS.md 5: não otimizar antes de medir).
