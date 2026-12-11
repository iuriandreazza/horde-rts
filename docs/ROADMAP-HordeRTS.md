# HordeRTS — Roadmap de Desenvolvimento

| Campo | Valor |
|---|---|
| Versão | 1.0 |
| Data | 2026-12-11 |
| Engine | Godot 4.x, GDScript tipado, renderer Forward+ |
| Alvo | Vertical slice jogável em 6 semanas |
| Método | Desenvolvimento guiado por IA, um ticket por vez, aceite por teste |
| Documentos base | `GDD-HordeRTS.md` v1.1, `ART-BIBLE-HordeRTS.md` v1.0 |

---

## 0. Como usar este documento

1. Crie o repositório e copie GDD, Art Bible e este roadmap para `docs/`.
2. Cole o **Prompt de Bootstrap** (seção 15) no Code. Ele executa apenas a Fase 0 e para.
3. A partir daí, um ticket por vez: cole o briefing do ticket, receba o diff, rode o gate, aprove, feche.
4. Nunca peça dois tickets no mesmo prompt. Nunca aprove sem rodar o comando de aceite.
5. Ao fim de cada milestone existe um **Gate**. Se o gate falhar, não avance: volta ticket.

**Ordem de leitura que o agente deve receber a cada sessão:** `docs/AGENTS.md`, depois o ticket, depois a seção de arquitetura (seção 3) e só então o arquivo a editar. GDD e Art Bible entram por referência, não inteiros, para não estourar contexto.

---

## 1. Pacote de contexto

| Arquivo | Tamanho alvo | Papel |
|---|---|---|
| `docs/AGENTS.md` | até 80 linhas | Regras do projeto, convenções, proibições. Lido sempre |
| `docs/ARCHITECTURE.md` | até 150 linhas | Camadas, autoloads, contratos entre sistemas |
| `docs/GDD-HordeRTS.md` | completo | Regras de jogo |
| `docs/ART-BIBLE-HordeRTS.md` | completo | Especificação visual e de pixel |
| `docs/tickets/M1-02.md` | 1 ticket por arquivo | Escopo fechado da sessão |
| `docs/adr/NNNN-titulo.md` | 1 página | Decisões técnicas irreversíveis |

Regra de contexto: o agente recebe **um ticket e dois documentos de apoio por sessão**. Se ele começar a "lembrar" de coisas fora disso, é sinal de que o escopo do ticket está vago.

---

## 2. Contrato de trabalho com o agente

**Obrigações do agente, em toda entrega:**

1. Um sistema por PR. Se precisar tocar em dois, para e pede divisão.
2. Todo arquivo novo de lógica vai em `src/sim/` sem dependência de `Node3D`, `get_tree()`, `_process` ou singleton. Recebe `tick(delta: float)` e devolve estado.
3. GDScript com tipagem estática em toda assinatura pública. Sem `Variant` implícito.
4. Toda regra de jogo testável tem teste em `tests/`. Nenhuma lógica de jogo dentro de `_process` de nó visual.
5. Não inventar API do Godot. Se não tem certeza de uma classe ou método, ele para e pergunta, ou consulta a documentação oficial antes de escrever.
6. Não adicionar dependência, plugin ou asset externo sem ADR aprovado.
7. Não otimizar antes de medir. Antes de otimizar, ele apresenta o número do harness de performance.
8. Diff máximo de ~400 linhas por entrega. Acima disso, divide.
9. Ao terminar, ele reporta: arquivos tocados, comando de aceite executado, saída colada, e o que ficou fora.

**Proibições explícitas:**

- Escalar sprite em fator fracionário, rotacionar sprite, ligar anti-aliasing.
- Colocar regra de jogo em `_process` de nó de cena.
- Usar `get_node("../../X")` como comunicação entre sistemas.
- Criar estado global mutável fora de `GameState` e dos `sim/`.
- Escrever `TODO` e declarar o ticket pronto.
- Trocar a arquitetura de câmera, de grade ou de camada de horda por conta própria.

---

## 3. Arquitetura de referência

**Quatro camadas, dependência sempre para baixo:**

```
UI  →  Apresentação (nós 3D/2D, shaders, câmera)
    →  Orquestração (autoloads, spawners, ordens)
    →  Simulação (src/sim/, puro, determinístico, testável headless)
```

**Regra dura:** a Simulação não conhece a Apresentação. A Apresentação lê o estado da Simulação. Nenhuma seta para cima.

**Estrutura de pastas.**

```
res://
  docs/
  src/
    sim/            # puro: noise_field, flow_field, horde_mass, economy, conversion_queue
    world/          # grid, ground_builder, building_kit
    units/          # unit, unit_orders, civil_task
    zombie/         # zombie_agent, zombie_spawner
    camera/         # iso_camera
    ui/             # hud, noise_overlay, selection
    autoload/       # events, game_state, settings
    data/           # Resources .tres: units, weapons, zombies, buildings
  art/  audio/  tests/  tools/  scenes/
```

**Autoloads permitidos, e somente estes três:**

| Autoload | Papel |
|---|---|
| `Events` | Barramento de sinais. Nenhum estado |
| `GameState` | Referências e estado de partida. Nenhuma regra |
| `Perf` | Contadores de frame, orçamentos, log do harness |

**Dados em `Resource`, não em código.** Unidade, arma, zumbi e construção são `.tres`. A IA edita dados; o código lê. Isso reduz a chance de ela quebrar lógica para "ajustar balanceamento".

**Contrato de simulação.**

```gdscript
class_name SimSystem
extends RefCounted

func tick(dt: float) -> void:
    push_error("implementar")
```

Todo `sim/` é `RefCounted` com `tick`. O orquestrador chama em ordem fixa, num `_physics_process` a 30 Hz.

---

## 4. Project settings travados (Fase 0, não mudar depois)

```ini
[application]
config/name="HordeRTS"

[display]
window/size/viewport_width=640
window/size/viewport_height=360
window/size/window_width_override=1920
window/size/window_height_override=1080
window/stretch/mode="viewport"
window/stretch/scale_mode="integer"

[physics]
common/physics_ticks_per_second=30

[rendering]
textures/canvas_textures/default_texture_filter=0
anti_aliasing/quality/msaa_3d=0
anti_aliasing/quality/screen_space_aa=0
anti_aliasing/quality/use_debanding=false
```

Qualquer mudança aqui exige ADR. Esses valores definem o orçamento de pixel de toda a arte.

---

## 5. Pipeline de verificação

**Três comandos, e o agente precisa colar a saída dos três ao fechar ticket:**

```bash
# 1. Tudo compila e importa
godot --headless --path . --quit

# 2. Testes de simulação
godot --headless --path . --script res://tools/ci/run_tests.gd

# 3. Harness de performance (precisa de janela, mede render + sim)
godot --path . --scene res://tools/perf/perf_800.tscn -- --frames=600 --log=user://perf.log
```

O harness imprime p50, p95 e p99 de tempo de quadro, contagem de draw calls e total de entidades. Headless não serve para medir render, serve para medir throughput de simulação.

**CI mínimo (GitHub Actions):** roda os comandos 1 e 2 em cada push. O comando 3 roda manualmente porque depende de GPU.

```yaml
name: ci
on: [push, pull_request]
jobs:
  test:
    runs-on: ubuntu-latest
    container: barichello/godot-ci:4.3
    steps:
      - uses: actions/checkout@v4
      - run: godot --headless --path . --quit
      - run: godot --headless --path . --script res://tools/ci/run_tests.gd
```

Testes de simulação cobrem: grade de ruído, campo de fluxo, conversão, economia, seccionamento. Nada de teste de UI nestes 6 semanas.

---

## 6. Fase 0 — Bootstrap (Dia 1 e 2)

| ID | Ticket | Estimativa |
|---|---|---|
| B-01 | Repositório, pastas e project settings | 2h |
| B-02 | `AGENTS.md`, `ARCHITECTURE.md`, 5 ADRs iniciais | 3h |
| B-03 | Runner de testes em `tools/ci/run_tests.gd` | 3h |
| B-04 | Harness de performance com placeholders | 4h |
| B-05 | `Events` e `GameState` mínimos | 2h |
| B-06 | Importação de textura nearest e `Sprite3D` de teste | 2h |

### B-01 — Repositório e settings

**Cria:** árvore de pastas da seção 3, `project.godot` com a seção 4.
**Aceite:**
- [ ] `godot --headless --path . --quit` sai com código 0.
- [ ] O projeto abre em 640×360 esticado para 1920×1080 sem borrar.
- [ ] `.gitignore` cobre `.godot/` e `*.import` gerados.

**Briefing:** "Crie a estrutura de pastas e configure `project.godot` exatamente com os valores da seção 4. Não crie cenas ainda."

### B-02 — Documentação e ADRs

**Cria:** `docs/AGENTS.md`, `docs/ARCHITECTURE.md`, `docs/adr/0001` a `0005`.
**ADRs iniciais obrigatórios:**
1. Separação simulação/apresentação.
2. Grade de tile 52×30 com passo 26×15.
3. Câmera ortográfica com pitch 35,264° e rotação em quadros discretos.
4. Biblioteca de sprite: `Sprite3D` por agente até 250, MultiMesh só se o harness exigir.
5. Nenhuma dependência externa nesta fase.

**Aceite:**
- [ ] `AGENTS.md` tem menos de 80 linhas e cabe as proibições da seção 2.
- [ ] Cada ADR tem contexto, decisão e consequência.

### B-03 — Runner de testes

**Cria:** `tools/ci/run_tests.gd`, `tests/_fixtures.gd`.
**Aceite:**
- [ ] `run_tests.gd` varre `tests/**/test_*.gd`, instancia, roda `run()` e conta asserts.
- [ ] Sai com código 1 em falha, 0 em sucesso.
- [ ] Existe um teste de exemplo que falha e um que passa, para provar o runner.

### B-04 — Harness de performance

**Cria:** `tools/perf/perf_800.tscn`, `tools/perf/perf_runner.gd`, autoload `Perf`.
**Aceite:**
- [ ] Aceita `--frames=N` e `--log=path`.
- [ ] Cria `N` placeholders visuais com os sprites de teste da B-06.
- [ ] Escreve no log p50, p95, p99, draw calls e memória a cada 60 quadros.
- [ ] Roda com `--headless` também, só com a medição de simulação.

### B-05 — Barramento de eventos

**Cria:** `src/autoload/events.gd`, `src/autoload/game_state.gd`.
**Sinais mínimos:** `unit_spawned`, `unit_killed`, `zombie_converted`, `noise_emitted`, `mass_fragmented`, `objective_completed`, `evac_window_opened`, `run_ended`.
**Aceite:**
- [ ] Nenhum sinal carrega nó de cena, só IDs e dados simples.
- [ ] `GameState` não contém regra de jogo.

### B-06 — Pixel pipeline

**Cria:** `scenes/test/sprite_test.tscn` com `Sprite3D` de teste, textura 32×56 gerada em bloco.
**Aceite:**
- [ ] O sprite aparece nítido em 1920×1080, sem blur, sem pixel de tamanho irregular.
- [ ] Registra em ADR qual técnica de billboard foi validada.

---

## 7. M1 — Núcleo técnico (Semana 1)

Objetivo do milestone: provar que 800 entidades e a câmera isométrica verdadeira cabem no orçamento, **antes de existir jogo**.

| ID | Ticket | Dep | Est |
|---|---|---|---|
| M1-01 | Câmera isométrica com 4 vistas e rotação discreta | B-01 | 6h |
| M1-02 | Grid lógico 52×30 / passo 26×15 e conversão mundo↔célula | B-03 | 5h |
| M1-03 | Harness de 800 com dados realistas | B-04 | 8h |
| M1-04 | Loop de simulação a 30 Hz com orçamento de ticks | B-05 | 4h |
| M1-05 | Decisão de bilboard registrada e validada por número | M1-03 | 6h |

### M1-01 — Câmera

**Cria:** `src/camera/iso_camera.gd`, `scenes/core/camera.tscn`.
**Especificação:** `Camera3D`, `projection = PROJECTION_ORTHOGONAL`, `rotation = (-35.264°, yaw, 0)` com ordem YXZ, yaw em `[45, 135, 225, 315]`, `size ≈ 12.0` (calibrar contra a grade). Rotação animada em 6 quadros discretos de 90°/6 = 15°, 300 ms total, com `snap` de posição no fim de cada quadro. Pan por teclado, zoom por troca de resolução interna, nunca por escala fracionária.
**Aceite:**
- [ ] Nas 4 vistas, um cubo 1×1 do grid encaixa na grade sem desvio de meio pixel.
- [ ] A rotação passa por 6 passos e nunca interpola ângulo contínuo.
- [ ] Teste headless valida a tabela de yaw e o snap.

### M1-02 — Grid

**Cria:** `src/world/grid.gd`, `tests/test_grid.gd`.
**Especificação:** 128×128 células de 1 m. `world_to_cell`, `cell_to_world`, `cell_center`, `neighbors4`, `neighbors8`. Coordenadas inteiras, sem float acumulado.
**Aceite:**
- [ ] Ida e volta `world → cell → world` retorna o mesmo centro com erro 0.
- [ ] Um tile projetado mede exatamente 52×30 px na resolução interna.

### M1-03 — Harness de 800

**Cria:** `tools/perf/perf_800.gd` completo.
**Especificação:** 800 entidades com posição no grid, 250 delas renderizadas com sprite animado a 10 fps, 24 malhas de "massa" placeholder, ruído sintético, câmera em pan contínuo.
**Aceite:**
- [ ] Roda e escreve log com os três percentis.
- [ ] O ticket só fecha com um número registrado em `docs/perf/bench-01.md`.
- [ ] Se p95 passar de 16,6 ms, o ticket fica aberto e vira ADR de otimização.

### M1-04 — Loop de simulação

**Cria:** `src/sim/sim_clock.gd`, registro ordenado de sistemas.
**Aceite:**
- [ ] Sistemas rodam em ordem determinística, declarada em lista.
- [ ] Um `--seed=42` reproduz o mesmo estado em duas execuções.
- [ ] O harness reporta o custo de simulação separado do de render.

### M1-05 — Decisão de billboard

**Aceite:**
- [ ] Tabela comparando `Sprite3D` por agente e `MultiMesh` com quad: draw calls, p95, custo de CPU.
- [ ] ADR 0004 atualizada com a escolha e o número que a justifica.

### Gate M1

- [ ] 800 entidades, p95 ≤ 16,6 ms na máquina alvo, log arquivado.
- [ ] Câmera válida nas 4 vistas com teste automatizado.
- [ ] CI verde.
- [ ] Se o gate falhar, a ordem de corte é: animação a 10 fps → 200 agentes renderizados → massa placeholder única.

---

## 8. M2 — Mundo, ruído e horda básica (Semana 2)

| ID | Ticket | Dep | Est |
|---|---|---|---|
| M2-01 | Carregador de quarteirão por dados | M1-02 | 8h |
| M2-02 | Grade de ruído com difusão, decaimento e reflexão por célula | M1-04 | 10h |
| M2-03 | Campo de fluxo por destino, recálculo a 2 Hz | M1-02 | 10h |
| M2-04 | Agente zumbi: estados, inércia de gradiente, colisão local | M2-02 | 12h |
| M2-05 | Spawner de horda e orçamento de entidades | M2-04 | 6h |
| M2-06 | Sobreposição de ruído (debug visual) | M2-02 | 5h |

### M2-01 — Mapa

**Cria:** `src/world/block_loader.gd`, `data/maps/block_01.tres`.
**Especificação:** o quarteirão denso define, em dados: células caminháveis, células de parede, tipo de superfície (asfalto, calçada, interior, beco) e pontos de interesse. O loader instancia apenas placeholders cinza nesta fase.
**Aceite:**
- [ ] Mapa carrega em menos de 200 ms.
- [ ] Cada célula tem `surface_type` consultável em O(1).

### M2-02 — Ruído

**Cria:** `src/sim/noise_field.gd`, `tests/test_noise_field.gd`.
**Especificação:** grade paralela de `float`. `emit(cell, amount)`, `tick(dt)` aplica difusão (kernel 4 vizinhos, fator configurável) e decaimento exponencial (meia-vida configurável, padrão 6 s). Multiplicador por superfície: beco ×1,5, interior ×1,3, aberto ×1,0. Gradiente consultável por célula.
**Aceite:**
- [ ] Uma emissão isolada decai a 50% em 6 s, com tolerância de 1%.
- [ ] Difusão conserva energia com tolerância de 1% antes do decaimento.
- [ ] O gradiente aponta para a fonte em mapa aberto e é desviado por parede em beco.
- [ ] Custo de um `tick` com 128×128 é medido e registrado.

### M2-03 — Campo de fluxo

**Cria:** `src/sim/flow_field.gd`, `tests/test_flow_field.gd`.
**Especificação:** BFS/Dijkstra a partir do destino, custo por célula (parede = infinito, beco = 1,2, aberto = 1,0). Cache por destino com contagem de destinos ativos limitada a 8. Recálculo a cada 0,5 s ou quando a topologia muda.
**Aceite:**
- [ ] Rota de 100 células calculada em menos de 2 ms.
- [ ] Três destinos ativos coexistem sem recálculo por agente.
- [ ] Zumbi parado em célula inalcançável entra em estado `idle` em vez de travar.

### M2-04 — Agente

**Cria:** `src/sim/zombie_agent.gd`, `src/zombie/zombie_agent_view.gd`.
**Especificação:** estados `idle`, `attracted`, `attacking`, `mass`, `recently_turned`. Segue o gradiente de ruído com inércia de 3 s (mantém direção antes de corrigir). Colisão local por separação simples, sem física do engine. A view lê o estado; o agente nunca toca em nó.
**Aceite:**
- [ ] 250 agentes a 30 Hz cabe no orçamento medido no harness.
- [ ] Agente com inércia não oscila entre dois picos de ruído simétricos.
- [ ] Teste determinístico com `--seed` reproduz trajetória idêntica.

### M2-05 — Spawner

**Cria:** `src/zombie/zombie_spawner.gd`.
**Aceite:**
- [ ] Respeita orçamento de 800 entidades e 250 renderizadas.
- [ ] Spawna fora do campo de visão e em célula caminhável.
- [ ] Emite `zombie_spawned` só com ID.

### M2-06 — Sobreposição de ruído

**Cria:** `src/ui/noise_overlay.gd`.
**Aceite:**
- [ ] Tecla alterna mapa de calor em 4 tons de `#C9D7DE`.
- [ ] Anel pulsante aparece em cada fonte emissora ativa.
- [ ] Custo de atualização não passa de 1 ms por quadro.

### Gate M2

- [ ] Uma horda de 200 zumbis persegue uma fonte de ruído e converge, sem atravessar parede.
- [ ] O jogador consegue ver por que a horda veio, só pela sobreposição.
- [ ] Simulação determinística com `--seed`.

---

## 9. M3 — Economia, civis e construção (Semana 3)

| ID | Ticket | Dep | Est |
|---|---|---|---|
| M3-01 | Economia: sucata, munição, mão de obra | M2-01 | 8h |
| M3-02 | Civil com tarefas e despacho por ID | M3-01 | 10h |
| M3-03 | Construção: barricada 3 níveis, portão, isca sonora | M3-02 | 12h |
| M3-04 | Seleção, grupos e fila de ordens | M3-02 | 10h |
| M3-05 | Armas e emissão de ruído por arma | M3-01 | 6h |

### M3-01 — Economia

**Cria:** `src/sim/economy.gd`, `tests/test_economy.gd`.
**Aceite:**
- [ ] Sucata e munição com teto por tipo de estoque.
- [ ] Mão de obra = civis vivos disponíveis, sem barra na UI.
- [ ] Oficina produz munição a taxa baixa e emite ruído proporcional.
- [ ] Todo consumo e produção passa por `Events`, com valor e fonte.

### M3-02 — Civil

**Cria:** `src/sim/civil_task.gd`, `src/units/civil.gd`.
**Especificação:** tarefas `collect`, `build`, `repair`, `watch`, `idle`, `flee`. Civil em perigo emite `civil_in_danger`; resgate é ordem explícita de outro civil ou unidade.
**Aceite:**
- [ ] Civil em tarefa gera ruído, civil em `idle` não.
- [ ] Civil fugindo não entra em tarefa nova sem ordem.
- [ ] Taxa de construção escala com número de civis na tarefa.

### M3-03 — Construção

**Cria:** `src/world/building.gd`, `src/world/barricade.gd`.
**Especificação:** barricada em 3 níveis, cada nível com HP e silhueta distinta. Portão abre e fecha por ordem. Isca sonora emite ruído alto por tempo limitado e depois quebra.
**Aceite:**
- [ ] Barricada bloqueia o pathing e muda o campo de fluxo no recálculo seguinte.
- [ ] Construir e reparar emitem ruído médio.
- [ ] Isca sonora desloca o centro de massa da horda em teste automatizado.

### M3-04 — Controle

**Cria:** `src/ui/selection.gd`, `src/units/unit_orders.gd`.
**Especificação:** o input nunca chama simulação direto. Produz `Order` com tipo, alvo e posição; a simulação consome a fila. Essa indireção é o que prepara o co-op.
**Aceite:**
- [ ] Caixa de seleção, Ctrl+1 a 9, fila com Shift.
- [ ] Ordem inválida é descartada com feedback e não vira estado inconsistente.
- [ ] Nenhuma chamada de input a partir de nó de unidade.

### M3-05 — Armas

**Cria:** `data/weapons/*.tres`, `src/sim/combat.gd`.
**Aceite:**
- [ ] Pé de cabra, besta, pistola e fuzil com dano, ruído, munição e alcance em dados.
- [ ] Ordem "segurar fogo" existe e é padrão de RTS, sem sistema novo.
- [ ] Matar com arma silenciosa não altera a grade de ruído acima do limiar de detecção.

### Gate M3

- [ ] Ciclo completo: coletar sucata longe, voltar, construir barricada, ser atacado, reparar.
- [ ] Ruído do refúgio visível no HUD e coerente com a sobreposição.
- [ ] Nenhum estado de jogo em nó de cena.

---

## 10. M4 — Massa e conversão (Semana 4)

O milestone de maior risco. Nada de arte nova: só o sistema e o feedback mínimo.

| ID | Ticket | Dep | Est |
|---|---|---|---|
| M4-01 | Agregação: agente → massa por densidade | M2-04 | 12h |
| M4-02 | Massa: movimento por fluxo, ímpeto e esmagamento | M4-01 | 12h |
| M4-03 | Dissolução em 4 casos, com fila de 16 conversões por quadro | M4-02 | 14h |
| M4-04 | Conversão de mortos: janela de 8 s e silenciar corpo | M3-01 | 10h |
| M4-05 | Feedback de massa e fragmentação | M4-03 | 8h |

### M4-01 — Agregação

**Cria:** `src/sim/horde_mass.gd`, `tests/test_mass_aggregation.gd`.
**Especificação:** limiar de 30 agentes por célula de 4×4 tiles. Ao cruzar, os agentes viram uma entidade de massa com posição (média ponderada), volume, ímpeto (soma de velocidades) e HP somado. A transição precisa consumir o mesmo número de frames em qualquer direção.
**Aceite:**
- [ ] 40 agentes na mesma célula viram 1 massa com HP igual à soma.
- [ ] A transição não altera a contagem total de entidades vista pelo jogador.
- [ ] Teste prova ida e volta: agente → massa → agente com perda de estado declarada e documentada.

### M4-02 — Massa

**Aceite:**
- [ ] Massa segue campo de fluxo, não A*.
- [ ] Massa esmaga barricada reduzindo HP por ímpeto por segundo, não por ataque.
- [ ] Massa não atravessa parede em teste de 2 minutos com 24 massas simultâneas.

### M4-03 — Dissolução

**Aceite:**
- [ ] Os 4 casos funcionam: seccionamento, limiar, dano de área, gargalo.
- [ ] Fila de conversão respeita teto de 16 por quadro e não acumula atraso acima de 0,5 s.
- [ ] p95 do quadro não piora mais de 20% em relação ao gate M1.

### M4-04 — Conversão

**Cria:** `src/sim/conversion_queue.gd`.
**Aceite:**
- [ ] Corpo fica 8 s e vira `recently_turned`.
- [ ] `recently_turned` tem metade do HP e não entra em massa por 10 s.
- [ ] Silenciar corpo custa 2 s de um trabalhador e não emite ruído nem gasta munição.
- [ ] HUD mostra convertidos e contidos.

### M4-05 — Feedback

**Aceite:**
- [ ] Massa é mancha escura sem silhueta; fragmento volta a mostrar silhuetas.
- [ ] Cicatriz de seccionamento visível por 2 s.
- [ ] Transição sem pop visual: comparar quadros antes e depois, no mínimo 3 massas diferentes.

### Gate M4

- [ ] Cena de 800 entidades com 6 massas ativas a 60 fps.
- [ ] Jogador consegue seccionar uma massa com barricada e reduzir o problema.
- [ ] Nenhum caso de massa atravessando parede em 10 minutos de execução automatizada.

---

## 11. M5 — Objetivos, evacuação e UI (Semana 5)

| ID | Ticket | Dep | Est |
|---|---|---|---|
| M5-01 | Objetivos encadeados (rádio, energia, rota) | M3-03 | 8h |
| M5-02 | Janela de evacuação com prazo e embarque | M5-01 | 8h |
| M5-03 | Escalonamento da horda por ruído acumulado | M5-02 | 6h |
| M5-04 | HUD completa e alerta de horda com incerteza | M5-02 | 10h |
| M5-05 | Condições de fim, resultado e reinício | M5-02 | 6h |

**Aceite consolidado do milestone:**
- [ ] Três objetivos concluíveis em sequência com feedback claro.
- [ ] Janela abre e fecha com prazo visível; embarque conta civis.
- [ ] Horda de evacuação escala com ruído acumulado, verificado em teste com duas partidas de ruído diferente.
- [ ] Alerta mostra direção e ícone de massa, nunca contagem exata.
- [ ] Vitória plena, vitória, derrota por civis, derrota por combatentes, derrota por janela fechada.

---

## 12. M6 — Balanceamento e polimento (Semana 6)

| ID | Ticket | Est |
|---|---|---|
| M6-01 | Curva de ruído e decaimento calibrada por playtest | 8h |
| M6-02 | Ritmo das 5 fases da partida | 8h |
| M6-03 | Contramedidas da espiral de morte | 6h |
| M6-04 | Build de playtest, telemetria local e captura | 6h |

**Aceite:**
- [ ] 5 playtests registrados com duração, civis evacuados e causa de derrota.
- [ ] Tempo médio de partida entre 20 e 30 min.
- [ ] Nenhuma partida decidida antes dos 5 minutos em 5 de 5 testes.
- [ ] Build exportada roda em máquina limpa sem o editor.

---

## 13. Trilha paralela de arte

| Semana | Entrega | Depende de |
|---|---|---|
| S1 | Paleta travada em `.gpl`, bloco de teste de sprite | ADR de câmera |
| S2 | Chão, kit de prédio com 1 material, 6 props | M2-01 |
| S3 | 4 unidades da Comuna, 2 zumbis, barricadas | M3-02 |
| S4 | Shader de massa, corpo em conversão, VFX de fogo e sangue | M4-01 |
| S5 | UI, ícones, fonte bitmap | M5-04 |
| S6 | Correções de legibilidade em 480×270 e captura | Todos |

**Referência visual disponível:** as duas imagens geradas (`image-1` e `image-2`) servem como alvo de **composição e clima**, não de densidade. A segunda tem detalhe acima do orçamento de 640×360; ela indica como a cena deve ser lida (rua estreita, barricada improvisada, fogo como única fonte quente, horda como mancha), não quantos pixels usar.

---

## 14. Resumo de estimativas

| Fase | Semanas | Tickets | Risco |
|---|---|---|---|
| Fase 0 | 0,5 | 6 | Baixo |
| M1 Núcleo | 1 | 5 | **Alto** (decide tudo) |
| M2 Mundo e ruído | 1 | 6 | Médio |
| M3 Economia e civis | 1 | 5 | Médio |
| M4 Massa | 1 | 5 | **Alto** |
| M5 Evacuação e UI | 1 | 5 | Médio |
| M6 Polimento | 1 | 4 | Baixo |

Total: **36 tickets**, ~270 horas de desenvolvimento, 6 semanas com um dev e um artista em paralelo.

---

## 15. Prompt de Bootstrap (colar no Code)

```
Você vai trabalhar no projeto HordeRTS, um RTS de zumbis em Godot 4.x.

Leia nesta ordem, e somente isso:
1. docs/AGENTS.md
2. docs/ARCHITECTURE.md
3. docs/tickets/B-01.md

Contexto permanente, para não precisar reler: a simulação fica em src/sim/, é pura
GDScript sem nó de cena, roda a 30 Hz por tick(delta), e é determinística por seed.
A apresentação lê a simulação, nunca o contrário. A resolução interna é 640x360,
a câmera é ortográfica com pitch 35,264 graus e a grade é 52x30 com passo 26x15.

Sua tarefa agora é executar APENAS a Fase 0 (tickets B-01 a B-06), um por vez,
na ordem. Para cada um:
- apresente o plano em no máximo 10 linhas antes de escrever código;
- implemente;
- rode: godot --headless --path . --quit
- rode: godot --headless --path . --script res://tools/ci/run_tests.gd
- cole a saída dos dois comandos;
- liste os arquivos tocados.

Não avance para o próximo ticket sem eu aprovar. Não instale dependências.
Não invente classes ou métodos do Godot: se não tiver certeza, pare e pergunte.
Não escreva TODO e não declare nada pronto sem os comandos acima executados.
```

---

## 16. Onde a IA tende a errar neste projeto

| Risco | Sintoma | Contramedida no ticket |
|---|---|---|
| Inventar API do Godot | Uso de método que não existe, ou de versão antiga | Exigir doc oficial e "pare e pergunte" |
| Misturar sim e view | Lógica dentro de `_process` de nó | Teste headless da regra pura |
| Otimizar cedo | MultiMesh antes de medir | Aceite exige número do harness |
| Quebrar o pixel | Escala fracionária, blur, MSAA | Proibição em `AGENTS.md` e revisão visual |
| Pathing ingênuo | A* por agente em 800 unidades | Ticket proíbe; campo de fluxo obrigatório |
| Escopo inflado | PR de 900 linhas | Limite de 400 linhas por entrega |
| Perder determinismo | `randf()` sem seed | Simulação só usa RNG semeado |
| Massa atravessando parede | Zumbi atravessando construção | Teste de 10 min automatizado no gate M4 |

---

## 17. Critério final da vertical slice

A slice está pronta quando uma pessoa que nunca viu o jogo, sem explicação, em até 5 minutos:

1. entende que o barulho atrai a horda;
2. constrói uma barricada que muda o comportamento dela;
3. vê uma massa se formar e se fragmentar;
4. completa um objetivo e evacua sob pressão;
5. consegue dizer por que ganhou ou perdeu.
