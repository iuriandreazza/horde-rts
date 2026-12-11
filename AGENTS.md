# AGENTS.md — HordeRTS

Regras permanentes para qualquer agente de código que trabalhe neste repositório.
Leia este arquivo inteiro antes de qualquer tarefa. Ele vence hábito, preferência
pessoal e sugestão de estilo. Se algo aqui conflitar com o ticket, pare e pergunte.

Projeto: RTS de sobrevivência com zumbis, pixel art 3D isométrica.
Engine: Godot 4.x, GDScript tipado, renderer Forward+.
Alvo atual: vertical slice jogável em 6 semanas. Nada além disso.

Documentos de referência (não carregue inteiros; consulte a seção citada):
- `docs/GDD-HordeRTS.md` — regras de jogo.
- `docs/ART-BIBLE-HordeRTS.md` — pixel, paleta, orçamento de assets.
- `docs/ARCHITECTURE.md` — camadas e contratos.
- `docs/adr/` — decisões técnicas irreversíveis.

---

## 1. Modelo mental do projeto

Quatro camadas, dependência sempre para baixo. Nenhuma seta para cima.

```
UI             →  lê estado, emite Order
Apresentação   →  nós 3D/2D, shaders, câmera, animação
Orquestração   →  autoloads, spawners, filas de ordem
Simulação      →  src/sim/, puro, determinístico, testável headless
```

- A **Simulação** não importa nem referencia `Node`, `Node3D`, `get_tree()`,
  `Engine`, `Input`, `OS`, `Time`, `randi()` ou `randf()`. Ela recebe `dt` e devolve estado.
- A **Apresentação** lê a Simulação e desenha. Nunca escreve no estado de jogo
  fora de uma `Order`.
- A **UI** nunca chama sistema de simulação direto. Ela empacota uma `Order` e
  entrega à fila. Essa indireção é o que permite o co-op depois.

Todo sistema de simulação é `RefCounted` com esta assinatura:

```gdscript
class_name SimSystem
extends RefCounted

func tick(dt: float) -> void:
	push_error("SimSystem.tick nao implementado")
```

O orquestrador chama os sistemas em ordem fixa, declarada numa lista, dentro de
`_physics_process` a **30 Hz**. Não existe `_process` com regra de jogo.

**Autoloads permitidos, e apenas estes três:**

| Autoload | Papel | Proibido |
|---|---|---|
| `Events` | barramento de sinais | guardar estado |
| `GameState` | IDs e referências da partida | conter regra de jogo |
| `Perf` | contadores e log do harness | alterar gameplay |

Qualquer quarto autoload exige ADR aprovado.

---

## 2. Comandos

Rode sempre nesta ordem ao fechar qualquer tarefa. Cole a saída dos dois primeiros.

```bash
# 1. Compila e importa
godot --headless --path . --quit

# 2. Testes de simulação (o runner extends SceneTree)
godot --headless --path . --script res://tools/ci/run_tests.gd

# 3. Performance (precisa de janela/GPU, rode antes de fechar ticket de sistema)
godot --path . --scene res://tools/perf/perf_800.tscn -- --frames=600 --log=user://perf.log
```

Notas de execução:
- `--script` exige um script que estenda `SceneTree` ou `MainLoop`. Não escreva
  runner de teste que dependa da árvore de cena principal.
- `--headless` não mede render. Use-o para correção e throughput, nunca para FPS.
- Se um comando falhar por ambiente (driver, GPU ausente), diga isso explicitamente
  e não declare o ticket pronto.

---

## 3. Convenções de código

**GDScript 4, tipagem estática em tudo que é público.**

```gdscript
# Bom
func emit_noise(cell: Vector2i, amount: float) -> void:

# Ruim: sem tipos, obriga cast e esconde erro
func emit_noise(cell, amount):
```

- `snake_case` para funções, variáveis e sinais. `PascalCase` para `class_name`.
  `UPPER_CASE` para constantes. Prefixo `_` para privado.
- Toda função retorna tipo explícito, inclusive `-> void`.
- `@export` agrupado com `@export_group`, sempre com tipo declarado.
- Arquivo de script tem no máximo ~250 linhas. Acima disso, divida por
  responsabilidade, não por conveniência.
- Função tem no máximo ~40 linhas. Se passou, extraia.
- Proibido `get_node("../../AlgumaCoisa")`. Use `%NomeUnico`, `@onready` ou
  injeção explícita de dependência na inicialização.
- Proibido `call_deferred` para contornar ordem de inicialização mal desenhada.
- Proibido escutar sinal de nó de cena dentro de `src/sim/`.

**Sinais.** Nome no passado, payload simples, nunca nó de cena:

```gdscript
signal unit_killed(unit_id: int, position: Vector2)
signal mass_fragmented(mass_id: int, fragments: int)
signal noise_emitted(cell: Vector2i, amount: float, source_id: int)
```

**Dados em `Resource`, não em código.** Unidade, arma, zumbi, construção,
material de terreno e mapa são `.tres` em `src/data/`. O código lê, o designer
edita. Nunca introduza número de balanceamento hardcoded em script.

**Randomização.** Toda aleatoriedade da simulação passa por um RNG semeado
guardado no `GameState`. Proibido `randi()`/`randf()` global em `src/sim/`.

**Commits.** `feat(sim|ui|camera|world|zombie|art): ...`, `fix(...)`, `test:`,
`docs(adr):`, `chore:`. Um ticket, um commit ou uma série pequena e coerente.

---

## 4. Regras que não se quebram (pixel e câmera)

Estas definem a identidade visual. Mudar qualquer uma exige ADR.

| Item | Valor travado |
|---|---|
| Resolução interna | 640 × 360 |
| Escala de janela | inteira (`stretch/scale_mode = integer`), 1920×1080 = ×3 |
| Filtro de textura | Nearest, sem mipmap em sprite |
| Anti-aliasing | desligado (MSAA, FXAA, TAA) |
| Câmera | ortográfica, pitch **35,264°**, yaw em **45/135/225/315** |
| Rotação de câmera | 6 quadros discretos de 15°, snap de pixel em cada quadro |
| Grade de tile | losango **52×30 px**, passo **26×15**, sempre inteiro |
| Personagem humano | **51 px** de altura, sprite 32×56, âncora nos pés |
| Tick de física | 30 Hz |

Proibido, em qualquer circunstância:

1. Escalar sprite em fator fracionário.
2. Rotacionar sprite em plano de tela.
3. Ligar anti-aliasing, blur, glow suave ou filtro linear.
4. Usar dithering em unidade ou prop.
5. Desenhar sombra dentro do sprite (sombra é elipse separada).
6. Alterar `project.godot` (resolução, stretch, filtro, física) sem ADR.
7. Animar a 60 fps. Pixel art anima a 8 a 12 fps.

O chão é geometria 3D com textura quadrada repetida. O losango vem da projeção.
**Não autorar chão em losango à mão.**

---

## 5. Orçamento de performance

Números contratuais. O ticket que os viola não fecha.

| Camada | Teto do protótipo |
|---|---|
| Entidades simuladas (agentes + massa) | 800 |
| Agentes individuais renderizados | 250 |
| Entidades de massa simultâneas | 24 |
| Conversões agente↔massa por quadro | 16, com fila |
| Tempo de quadro p95 | ≤ 16,6 ms (60 fps) |
| Custo de simulação por tick | ≤ 5 ms |
| Recálculo de campo de fluxo | a cada 0,5 s por destino, máx. 8 destinos |

Proibições de implementação:

- **Nunca A\* por agente.** Pathing de massa é campo de fluxo (BFS/Dijkstra por
  destino, com cache). Agente tem só evitação local barata.
- **Nunca `_process` por zumbi.** Um sistema central itera o array.
- **Nunca física do engine para 800 corpos.** Colisão e separação são resolvidas
  na simulação, em grid.
- **Nunca otimizar antes de medir.** Antes de qualquer otimização, apresente o
  número do harness (`docs/perf/bench-NN.md`). Sem número, não há otimização.
- Se o orçamento estourar, a ordem de corte é: animação 10 fps → 200 agentes
  renderizados → massa placeholder única. Nunca cortar o determinismo.

---

## 6. Testes

Regra: **toda regra de jogo testável tem teste**, e o teste roda headless.

Obrigatório cobrir:

- Grade: `world_to_cell` / `cell_to_world` ida e volta com erro 0.
- Ruído: decaimento (meia-vida), conservação na difusão, gradiente e desvio por parede.
- Campo de fluxo: rota correta, célula inalcançável, múltiplos destinos.
- Agente: inércia de gradiente, determinismo por seed.
- Massa: agregação, HP somado, dissolução nos 4 casos, não atravessar parede.
- Conversão: janela de 8 s, HP reduzido, proibição de entrar em massa por 10 s.
- Economia: consumo, produção, teto de estoque.
- Combate: ruído por arma, "segurar fogo".

Não obrigatório nesta fase: UI, shader, áudio.

Determinismo é requisito testável: com `--seed=42`, duas execuções produzem o
mesmo estado final. Se o teste de determinismo falhar, é bug de prioridade máxima.

---

## 7. Workflow por ticket

1. Receba **um** ticket. Leia o ticket, depois a seção relevante de
   `ARCHITECTURE.md`. Não carregue o GDD inteiro sem necessidade.
2. Antes de codar, apresente um plano em no máximo 10 linhas.
3. Implemente só o escopo do ticket.
4. Rode os comandos da seção 2 e cole a saída.
5. Preencha o checklist do ticket, item por item, com evidência.
6. Liste arquivos tocados e o que ficou fora.
7. Pare. Não comece o próximo ticket sem aprovação.

Limites:

- **Diff máximo de ~400 linhas por entrega.** Passou, divida o ticket e diga por quê.
- **Um sistema por PR.** Se precisar tocar em dois, pare e peça divisão.
- Se o ticket exigir mudar um contrato entre camadas, um autoload, um `project.godot`
  ou adicionar dependência: **pare e proponha um ADR** antes de escrever código.

### Definition of Done

- [ ] `godot --headless --path . --quit` sai com código 0, sem novo warning.
- [ ] Testes passam; testes novos cobrem a regra do ticket.
- [ ] Nenhuma regra de jogo em nó de cena; nenhum nó de cena em `src/sim/`.
- [ ] Nenhum `TODO`, nenhum stub silencioso, nenhuma função que "retorna sucesso" sem fazer nada.
- [ ] Determinismo preservado (se o ticket toca simulação).
- [ ] Números de performance registrados (se o ticket toca horda, ruído ou render).
- [ ] Checklist do ticket preenchido com saída de comando, não com afirmação.
- [ ] Documentação atualizada se o contrato mudou.

---

## 8. Protocolo de parada

Pare e pergunte, em vez de improvisar, quando:

1. Não tiver certeza de uma API do Godot 4.x. **Não invente classe ou método.**
   Consulte a documentação oficial da versão do projeto ou pergunte.
   Classes que "parecem existir" e não existem são o erro mais caro aqui.
2. O ticket for ambíguo em qualquer ponto que mude comportamento de jogo.
3. Precisar de dependência, addon, plugin ou asset externo.
4. Precisar alterar `project.godot`, camada, grade, câmera ou orçamento.
5. Precisar quebrar um teste para a feature funcionar.
6. Falhar duas vezes seguidas no mesmo erro.
7. Descobrir que o ticket conflita com o GDD ou com um ADR.

Formato de parada:

```
PARADO: <motivo em uma linha>
Contexto: <o que eu estava fazendo>
Opções: <2 ou 3 caminhos concretos, com custo>
Recomendação: <uma, com justificativa de uma frase>
```

---

## 9. Proibições explícitas

- Não declarar ticket pronto sem os comandos da seção 2 executados e colados.
- Não escrever `TODO`, `pass` com intenção futura, ou comentário que promete trabalho.
- Não criar stub que retorna sucesso sem executar a operação. Persistência,
  entrega e notificação que não existem precisam ser nomeados como inexistentes.
- Não adicionar sistema, facção, modo, tela ou mecânica fora do ticket, mesmo que
  "seja rápido" ou "faça sentido".
- Não refatorar arquivo que o ticket não pediu.
- Não trocar arquitetura por preferência: a camada de simulação e o modelo híbrido
  agente/massa são decisões fechadas.
- Não mexer em arte, paleta ou escala de pixel sem ticket de arte.
- Não gerar binário, build ou export neste repositório sem pedido explícito.
- Não commitar `.godot/`, `*.import` gerado ou cache.
- Não silenciar erro com `catch`/`if` vazio. Erro engolido é bug de gameplay depois.

---

## 10. Escopo congelado

Fora do protótipo até segunda ordem. Se o ticket pedir, o ticket está errado:

outras três facções · campanha · progressão persistente · co-op em rede ·
save/load · tutorial · localização · áudio final · corredor e brutamontes além do
mínimo · ciclo dia/noite · editor de mapa dentro do jogo · leaderboard.

Se durante a implementação surgir a tentação de tocar em qualquer item desta
lista, registre em `docs/backlog.md`. Não implemente.

---

## 11. Contexto mínimo por sessão

Um ticket, `AGENTS.md`, `ARCHITECTURE.md` e **a seção do GDD citada no ticket**.
GDD e Art Bible completos só quando o ticket pedir explicitamente.

Fatos que você nunca deve redescobrir lendo código:

- Simulação pura em `src/sim/`, `tick(dt)`, 30 Hz, determinística por seed.
- Apresentação lê simulação; nunca o inverso.
- 640×360, ortográfica, pitch 35,264°, grade 52×30 com passo 26×15.
- 800 entidades, 250 renderizadas, 24 massas, 16 conversões por quadro.
- Chão é 3D; unidade é billboard de 8 direções; massa é shader.
- Concentração de 30 agentes por célula de 4×4 tiles vira massa.
- Corpo fica 8 s e pode ser silenciado; recém-virado tem metade do HP e não entra em massa por 10 s.
