# GDD — Horda (título provisório)

| Campo | Valor |
|---|---|
| Versão | 1.0 |
| Data | 2026-12-11 |
| Gênero | RTS de sobrevivência com zumbis |
| Visual | Pixel art 3D com câmera isométrica ortográfica verdadeira |
| Modos | PvE solo, co-op 2 a 4 (pós-prototipo) |
| Facção do protótipo | Comuna (civis organizados) |
| Escopo atual | Protótipo jogável (vertical slice, 6 semanas) |
| Status | Base fechada; 5 itens pendentes de confirmação |
| Título de trabalho | HordeRTS |

## Índice

1. Visão
2. Pilares
3. Modos
4. Facções
5. Loop de jogo
6. Câmera e apresentação
7. Sistema de ruído
8. Horda em duas camadas
9. Conversão de mortos
10. Economia
11. Comuna: conteúdo mínimo
12. Combate
13. Estrutura da partida e condições de fim
14. Interface
15. Áudio
16. Orçamento de performance
17. Plano técnico do protótipo
18. Riscos abertos
19. Decisões pendentes
20. Log de decisões

---

## 1. Visão

**Pitch de uma linha.** HordeRTS é um RTS de zumbis em pixel 3D isométrico onde você constrói um refúgio, manda esquadrões vasculharem a cidade e tenta evacuar antes que a horda chegue.

Você não comanda um exército. Comanda gente comum presa num quarteirão, administrando sucata, munição, barulho e tempo. O objetivo não é vencer a horda: é **sair antes dela**, cumprindo objetivos e evacuando civis enquanto uma massa de zumbis se forma a partir do barulho que você mesmo fez.

**Fantasia central.** Escassez, espaço e tempo. Cada saída para saquear é uma aposta: quanto mais longe do refúgio, melhor o butim e maior a chance de não voltar.

**Momento âncora.** A evacuação sob pressão. A base que segurou o bairro inteiro vira descartável para salvar os sobreviventes. A defesa improvisada que aguenta até o último segundo é o que faz esse momento doer: você só consegue sair porque ela segurou.

**Pitch de uma linha.** Um RTS de zumbis em pixel 3D isométrico onde você constrói um refúgio, manda esquadrões vasculharem a cidade e tenta evacuar antes que a horda chegue.

## 2. Pilares

1. **Risco geográfico.** O recurso bom está longe e barulhento. O mapa é um gradiente de perigo e recompensa.
2. **Defesa improvisada.** Geometria vale mais que DPS. Barricadas, becos e corredores cortam a horda em pedaços. Construir é remendar, não projetar.
3. **Barulho é o custo real.** Toda solução cria o próximo problema.
4. **Perda alimenta o inimigo.** Cada morto vira zumbi. A derrota tem peso narrativo.

**Não-objetivos.** Sem árvore tecnológica longa, sem micro de combate intenso, sem gestão de fome por unidade individual.

## 3. Modos

| Modo | Duração | Descrição |
|---|---|---|
| Skirmish | 20 a 30 min | Protótipo. Um mapa, um refúgio, um objetivo de evacuação, horda escalando por ruído |
| Campanha | 1 a 2 h | 3 a 5 "dias" no mesmo mapa com estado persistente. A horda cresce entre os dias |
| Co-op | herdado | Mesma facção, recursos e visão compartilhados, funções divididas entre 2 e 4 jogadores |

**Co-op.** Todos jogam a mesma facção. A divisão natural é por função: um administra o refúgio, outro comanda a saída de saque, outro protege a evacuação. Sem comandantes concorrentes nem base separada.

**Arquitetura.** O protótipo nasce solo, mas o fluxo input → intenção → simulação é separado desde o dia 1, para não reescrever o controle quando o co-op entrar.

## 4. Facções

Todas compartilham o mesmo esqueleto de papéis: **defender, saquear, evacuar**. Muda o recurso que dói, o truque e a fraqueza.

| Facção | Estilo | Recurso crítico | Truque | Fraqueza |
|---|---|---|---|---|
| **Comuna** | Muitos, fracos, criativos | Mão de obra | Construção em massa, armas improvisadas silenciosas | Pânico coletivo quando o refúgio é invadido |
| Remanescentes | Poucos, caros, coordenados | Munição | Postura de combate e fogo de área | Cada baixa é permanente |
| Carcaças | Rápidos, frágeis, gananciosos | Butim | Saquear longe, desmontar prédios | Moral baixa, desertam |
| Véu | Manipulação | Tempo e preparação | Redirecionar a horda com iscas e sangue | Combate direto ruim |

**Papéis de unidade (esqueleto comum):** Batedor, Coletor, Combatente básico, Especialista de alcance, Engenheiro/Barricador, Médico, Transporte, Civis (não combatem, são a carga a evacuar).

## 5. Loop de jogo

Reconhecer o mapa → instalar refúgio → primeiras saídas curtas → atrair atenção da horda → fortificar → decidir entre expandir e evacuar → corrida final até o ponto de extração.

## 6. Câmera e apresentação

**Projeção ortográfica verdadeira.**

- Pitch: **35,264°** abaixo da horizontal (= arcsin(1/√3)).
- Yaw: **45°, 135°, 225°, 315°**.
- Consequências geométricas: os três eixos projetam a 120° entre si; cada unidade encurta para √(2/3) ≈ 0,8165; um tile de lado 1 vira um losango de proporção √3:1 ≈ 1,732:1; os eixos do mapa sobem na tela a 30° exatos.

**Rotação.** Em **quadros discretos** (6 a 8 quadros de 11,25° a 15°, duração total ~300 ms), com snap de pixel em cada quadro. Sem interpolação contínua, que gera shimmer.

**Pipeline de arte (obrigatório por causa do pitch irracional).**

- Renderizar em `SubViewport` de resolução interna baixa e upscale nearest.
- Texturas de chão autoradas já no losango √3:1, nunca em 2:1.
- Linhas de grade horizontais desenhadas por script com offset inteiro por linha de tile.
- Sprites de unidade são billboards verticais, não sofrem shear.

**Oclusão.** Autoral: cada uma das 4 vistas tem uma lista fixa de paredes que ficam semitransparentes. Regra previsível, nunca automática.

**Grid.** Um único grid alinhado ao mundo, válido nas 4 vistas.

## 7. Sistema de ruído

**Modelo.** Grade paralela à de construção. Toda ação deposita ruído em células; o ruído difunde e decai por segundo. Zumbis não sabem onde você está: seguem o **gradiente** de ruído mais forte, com inércia de alguns segundos antes de corrigir a direção.

| Fonte | Ruído | Observação |
|---|---|---|
| Andar / correr | baixo / médio | Correr chega antes e entrega o dobro |
| Construir, demolir, reparar | médio | A Comuna constrói rápido e faz barulho rápido |
| Pé de cabra, facão | quase nulo | |
| Besta | baixo | |
| Pistola | alto | |
| Fuzil, espingarda | altíssimo | |
| Fogo | médio + fumaça | Fumaça bloqueia visão |
| Veículo | alto contínuo | Rápido, mas é um sino |
| Gritador | altíssimo | Convoca em raio grande |
| A própria horda | médio por agente | Retroalimentação: massa grande faz barulho grande |

**Multiplicador por célula** (em vez de reflexão real, que é caro): beco ×1,5, interior ×1,3, aberto ×1,0.

**A espiral.** Matar 5 zumbis com tiro resolve o problema imediato e cria o próximo. Matar os mesmos 5 em silêncio leva o triplo do tempo, e tempo é o recurso que a evacuação cobra. Toda decisão de combate é uma decisão de quanto barulho pagar.

**Leitura obrigatória de UI.** Anel pulsante nas fontes de ruído + sobreposição de mapa de calor. Sem isso, o sistema é punição invisível.

## 8. Horda em duas camadas

Mecânica central, não truque de performance (embora também seja).

**Camada A, agentes.** Até 250 renderizados. Posição, colisão, pathing local barato, destino no gradiente de ruído. Estados: vagar, atraído, em massa, atacando, recém-virado.

**Camada B, massa.** Até 24 entidades simultâneas, teto de 800 entidades simuladas. Quando a densidade local passa do limiar (referência: 30 agentes numa célula de 4 tiles), o grupo vira entidade única com posição, volume, ímpeto e HP somado. Move por **campo de fluxo**, não por A*. Esmaga barricadas por peso, não por ataque individual.

**Dissolução** em quatro casos:

1. **Seccionamento** pelo jogador: barricada, muro, veículo, fileira de unidades, fogo.
2. Queda abaixo do limiar (derrama agentes).
3. Dano concentrado de área reduzindo o HP somado abaixo do limiar.
4. Gargalo físico (porta, beco).

**Por que funciona como design.** Vira jogo de geometria, não de dano. A pergunta deixa de ser "tenho DPS suficiente?" e passa a ser "consigo cortar a horda em pedaços pequenos o bastante para matar?". O jogador vence desenhando o mapa com o que construiu.

**Feedback visual.** Massa aglomerada é mancha escura amorfa, sem silhuetas individuais. Ao fragmentar, as silhuetas pixeladas reaparecem. Resolve leitura de estado, identidade visual e custo de animação de uma vez.

**Tipos mínimos do protótipo.**

- **Caminhante:** massa lenta, empurra barricadas.
- **Corredor:** responde rápido a ruído, flanqueia.
- **Gritador:** convoca em raio grande.
- **Brutamontes:** quebra construção.

## 9. Conversão de mortos

Todo morto vira zumbi: civil ou combatente.

- O corpo fica **8 segundos** no chão, pulsando, como recém-virado.
- Nessa janela o jogador pode **silenciar o corpo**: golpe corpo a corpo, sem gastar munição e sem fazer barulho, ao custo de 2 segundos de um trabalhador exposto em campo aberto.
- **Recém-virado:** metade do HP e proibido de entrar em massa por 10 segundos.
- Métrica visível no painel: "perdas convertidas / contidas".

Objetivo: criar textura de decisão (limpar o campo agora ou pagar em barulho depois) sem virar reflexo puro.

## 10. Economia

| Recurso | Origem | Uso | Natureza |
|---|---|---|---|
| **Sucata** | Demolição no mapa (carros, móveis, prédios) | Construção, reparo, barricadas | Toda fora do refúgio, em zona de risco |
| **Munição** | Saqueada no mapa (volume principal) + produção mínima da oficina **[CONFIRMAR]** | Armas de fogo | Escassa, cara, barulhenta |
| **Mão de obra** | Civis vivos | Taxa de construção, coleta e reparo | Recurso implícito, sem barra na tela |
| **Tempo** | Janela de evacuação | Contábil | Cada minuto parado custa |

**Síntese proposta para munição [CONFIRMAR].** A oficina existe, produz devagar e faz barulho, mas cobre apenas um piso mínimo de sobrevivência. O volume real vem do mapa. Assim o pilar de risco geográfico continua mandando e o jogador nunca fica travado por RNG.

**Sem árvore tecnológica.** Melhorias vêm de oficinas improvisadas ligadas a prédios, uma por vez, cada uma aumentando o ruído do refúgio. Progresso é proporcional a quanto você se expõe.

**Ciclo da Comuna.** Civil → tarefa (coletar, construir, reparar, vigiar) → risco de ataque → resgate → mais capacidade. O jogador troca segurança por velocidade o tempo todo.

## 11. Comuna: conteúdo mínimo

**Unidades.**

| Unidade | Papel |
|---|---|
| Civil | Trabalhador, não combate, enviado a tarefas e resgatável |
| Miliciano | Pé de cabra, silencioso, barato |
| Besteiro | Alcance silencioso, lento |
| Vigia | Pistola, alto ruído |
| Engenheiro | Barricada e reparo acelerados |
| Portador | Carrega sucata e civis feridos |
| Batedor | Revela mapa e detecta |
| Civis nomeados | A carga a evacuar |

**Construções.**

| Construção | Função |
|---|---|
| Abrigo | Núcleo do refúgio |
| Barricada | Secciona e atrasa |
| Portão | Gargalo controlável |
| Carro-barricada | Barreira pesada |
| Oficina | Munição mínima + upgrades |
| Torre de vigia improvisada | Alcance e alerta |
| Isca sonora | Sino ou rádio: puxa a horda para longe por tempo limitado |
| Fogueira | Luz, calor e ruído |
| Rádio de evacuação | Objetivo de fim de partida |

A **isca sonora** é o item que ensina o jogo inteiro: usa o sistema de ruído contra ele mesmo, é barata e tem prazo.

## 12. Combate

Sem postura de "modo silencioso" separada. O ruído é função da arma, da cadência e da duração do confronto. "Segurar fogo" existe como ordem padrão de RTS.

A decisão de silêncio é **econômica e tomada antes do combate**: com o que você equipou aquela gente.

| Arma | Dano | Ruído | Munição | Papel |
|---|---|---|---|---|
| Pé de cabra / facão | baixo | quase nulo | não usa | Matar fragmento pequeno em silêncio |
| Besta / arco improvisado | médio | baixo | usa (flechas) | Alcance silencioso, lento |
| Pistola | médio | alto | usa | Emergência |
| Fuzil / espingarda | alto | altíssimo | usa | Quebrar massa, convocar o bairro |
| Coquetel / fogo | área | médio + fumaça | usa | Única resposta real a massa grande |

## 13. Estrutura da partida e condições de fim

| Fase | Tempo (skirmish) | Pressão | Foco |
|---|---|---|---|
| Instalação | 0 a 4 min | Quase nula | Aprender que ruído atrai, primeiro abrigo |
| Primeiras saídas | 4 a 10 min | Baixa | Gradiente de risco, valor da sucata |
| Atenção | 10 a 18 min | Média | A horda começa a responder ao que você faz |
| Assédio | 18 a 25 min | Alta | Seccionamento, munição racionada |
| Evacuação | 25 a 30 min | Máxima | Abandonar a base, escoltar civis |

**Fim de partida, modelo combinado [CONFIRMAR].**

1. **Objetivos abrem a extração** (evento): rádio consertado, energia ligada, rota liberada. Dá a urgência de concluir.
2. **A janela de extração é finita** (relógio): abre e fecha. Dá a urgência de sair.
3. **A horda da evacuação escala com o ruído acumulado** da partida, não com o tempo. Paga o estilo de jogo da facção e recompensa silêncio.

**Vitória:** evacuar com civis acima do mínimo (vitória) ou com todos (vitória plena).
**Derrota:** todos os civis mortos, o último combatente cai, ou a janela de extração fecha com a base ainda ocupada.

## 14. Interface

- Seleção por caixa, grupos numerados, fila de ordens.
- Painel de refúgio: civis por tarefa, sucata, munição, ruído atual do refúgio.
- Sobreposição de ruído (tecla) e sobreposição de perigo (mapa de calor de atenção).
- Alerta de horda com **direção e massa estimada**, nunca contagem exata. Incerteza é tensão.
- Barra de evacuação: tempo restante e civis embarcados.
- Contador de conversão: perdas convertidas / contidas.

## 15. Áudio

Ruído diegético é mecânica, então o áudio é informação.

- Passos audíveis por distância.
- Tiro com cauda de eco longa em beco e curta em área aberta.
- Zumbido de massa como camada contínua que cresce com a densidade.
- Mixagem com prioridade explícita para sons de alerta.

## 16. Orçamento de performance

| Camada | Protótipo |
|---|---|
| Entidades simuladas (agentes + massa) | 800 |
| Agentes individuais renderizados | 250 |
| Entidades de massa simultâneas | 24 |
| Conversões por quadro | 16 (com fila) |

**Técnicas.** `MultiMesh` para instâncias, animação billboard a 8 a 12 fps (padrão de pixel art), LOD de animação por distância, campo de fluxo recalculado a cada ~0,5 s por destino, evitação local barata para agentes. **Nunca A* por agente.**

## 17. Plano técnico do protótipo

**Engine: Godot 4.x.** Ortográfica nativa, `SubViewport` com resolução interna baixa, `MultiMeshInstance3D`, GDScript para iterar rápido.

**Separação visual.** Geometria 3D real com texturas pixeladas e filtro nearest para prédios e terreno; billboards de sprite para unidades e zumbis. Caminho mais barato para "pixel 3D" que sustenta 800 zumbis.

| Semana | Entrega |
|---|---|
| S1 | Estresse de 800 instâncias + câmera isométrica 4 vistas com snap. Sem jogo ainda |
| S2 | Grade de ruído, atração, campo de fluxo, caminhantes |
| S3 | Sucata e munição, civis com tarefas, construção básica |
| S4 | Massa em duas camadas, seccionamento, dissolução, conversão |
| S5 | Objetivos, janela de evacuação, UI e sobreposição de ruído |
| S6 | Balanceamento, polimento, 5 playtests |

**Fora do protótipo.** As outras três facções, campanha, progressão, co-op, corredor e brutamontes além do mínimo, tutorial, salvamento, áudio final, localização.

## 18. Riscos abertos

1. **Espiral de morte.** A conversão de todo morto pode decidir a partida aos 5 minutos. Mitigações atuais: janela de 8 s, recém-virado enfraquecido, isca sonora. Precisa de teste real.
2. **Isometria verdadeira + pixel art.** Shimmer em todas as linhas que não são múltiplas de pixel. Exige pipeline autoral, não automático.
3. **Transição massa/agente visível.** Falha aqui derruba a fantasia central.
4. **Ruído ilegível.** Se o jogador não entender por que a horda veio, o sistema é injusto em vez de tenso.
5. **Pico de frame na dissolução.** Orçamento de 16 conversões por quadro com fila.
6. **Colisão da massa.** Massa atravessando parede por falta de autoridade de colisão explícita.

## 19. Decisões pendentes

| # | Pergunta | Opções | Impacto |
|---|---|---|---|
| 1 | Munição: síntese oficina mínima + saque no mapa? | Confirmar ou alterar | Economia e ritmo |
| 2 | Fim de partida: objetivos + janela finita + escala por ruído? | Confirmar ou alterar | Ritmo de toda a partida |
| 3 | Resolução interna | 640×360 (leitura grossa) ou 960×540 (mais detalhe, mais custo de arte) | Todo o pipeline de sprites |
| 4 | Tom e classificação | Gore explícito ou sugestão (silhuetas, manchas) | Paleta e público |
| 5 | Nome "Horda" provisório ou definir agora? | Definir ou manter | Tom de arte e logo |
| 6 | Ciclo dia/noite no protótipo? | Dentro (~1 semana) ou fora | Valor da luz, do ruído e do risco |

## 20. Log de decisões

| Data | Decisão |
|---|---|
| 2026-12-11 | Gênero: RTS de sobrevivência com zumbis, pixel 3D ortográfico |
| 2026-12-11 | Jogador comanda grupo de sobreviventes com facções distintas por partida |
| 2026-12-11 | Foco de gameplay: construir base, resistir a ondas e comandar esquadrões de saque |
| 2026-12-11 | Modos: PvE solo e co-op 2 a 4 |
| 2026-12-11 | Durações: skirmish 20 a 30 min; campanha 1 a 2 h |
| 2026-12-11 | Facções: militares, saqueadores, cultistas, civis organizados |
| 2026-12-11 | Escopo: protótipo jogável primeiro |
| 2026-12-11 | Facção do protótipo: Comuna |
| 2026-12-11 | Dois recursos: sucata + munição |
| 2026-12-11 | Zumbis em modelo híbrido agente/massa, com seccionamento |
| 2026-12-11 | Ruído como sistema central, com retroalimentação da própria horda |
| 2026-12-11 | Civis enviados a tarefas e resgatáveis |
| 2026-12-11 | Câmera isométrica verdadeira, pitch 35,264°, yaw 45° + 90°, rotação em quadros discretos |
| 2026-12-11 | Escala: teto de 800 entidades, 250 agentes renderizados, resto em massa |
| 2026-12-11 | Conversão de mortos com janela de 8 s e ação de silenciar corpo |
| 2026-12-11 | Co-op depois; protótipo solo com arquitetura preparada |
