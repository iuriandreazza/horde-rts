# HordeRTS — Documento de Arte e Pipeline de Assets

| Campo | Valor |
|---|---|
| Versão | 1.0 |
| Data | 2026-12-11 |
| Depende de | GDD v1.1 (HordeRTS) |
| Escopo | Direção de arte, especificação técnica de pixel, orçamento de assets, pipeline e plano de produção |
| Status | Base fechada; 4 pendências na seção 17 |

## Índice

1. Três regras que resolvem quase tudo
2. Especificação técnica de pixel
3. O que é 3D e o que é sprite
4. A grade isométrica verdadeira
5. Paleta mestra
6. Cor como informação
7. Unidades da Comuna
8. Zumbis e a massa
9. Terreno, prédios e props
10. Efeitos, luz e sombra
11. Interface e ícones
12. Áudio (orçamento)
13. Orçamento total de assets
14. Pipeline e ferramentas
15. Regras de mão (proibições)
16. Produção nas 6 semanas
17. Pendências
18. Correções ao GDD v1.1

---

## 1. Três regras que resolvem quase tudo

1. **Silhueta antes de detalhe.** A 640×360 um sobrevivente tem 51 px de altura e um zumbi em massa não tem silhueta nenhuma. Se o jogador não distingue "civil", "miliciano" e "zumbi" por contorno puro, o detalhe não salva.
2. **O pixel é a unidade de verdade.** Nada de escala fracionária, rotação de sprite ou filtro bilinear. Toda decisão de arte é subordinada a "isso cai em pixel inteiro?".
3. **Cor é interface.** O jogador lê o mapa por cor (facção, recurso, ruído, perigo) antes de ler por forma. A paleta é ferramenta de gameplay, não decoração.

## 2. Especificação técnica de pixel

| Item | Valor |
|---|---|
| Resolução interna padrão | 640 × 360 |
| Escada de zoom (múltiplos exatos de 1080p) | 480×270 (×4), 640×360 (×3), 960×540 (×2) |
| Filtro de textura | `Nearest`, sem mipmap em sprite, mipmap controlado em chão |
| Anti-aliasing | Desligado em tudo |
| Dithering | Proibido em unidades e props; permitido em terreno e fachadas grandes |
| Densidade | 36,8 px por metro (PPU), horizontal e vertical projetados |
| 1 metro na tela | ~37 px na horizontal, ~30 px na vertical |
| Altura de um humano (1,70 m) | 51 px de sprite |
| Área visível em 640×360 | ~12 × 12 tiles |

**Por que a escada de zoom é essa.** Para o pixel art não tremer, o upscale até 1080p precisa ser inteiro. 480×270×4, 640×360×3 e 960×540×2 fecham exatamente em 1920×1080. Qualquer outro par gera pixel de tamanho irregular. O zoom, portanto, não é escala de câmera: é troca de resolução interna do `SubViewport`.

**Consequência de UI.** HUD desenhada na mesma resolução interna, com fonte de 8 px e painéis mínimos. Em 640×360 cabem 80 caracteres por linha, e isso é um limite de design: pouco texto por tela, ícone em vez de rótulo.

## 3. O que é 3D e o que é sprite

| Camada | Técnica | Motivo |
|---|---|---|
| Chão, calçadas, ruas | Geometria 3D plana com textura pixelada repetida | O losango isométrico sai da projeção, não da mão do artista |
| Prédios e muros | Malha 3D low-poly, texturas 32 px/m | 4 vistas sem redesenho, oclusão por material |
| Props grandes (carros, contêiner, ônibus) | Malha 3D | Rotação de câmera de graça |
| Props pequenos (lixo, cadeira, entulho) | Sprite billboard | Mais barato que modelar |
| Unidades e zumbis | Sprite billboard vertical, 8 direções | Animação 2D, custo baixíssimo em massa |
| Massa da horda | Malha + shader | 800 unidades sem custo de sprite |

**Regra de ouro do billboard.** Sprite de unidade é vertical, sempre em pé, ancorado nos pés. Não sofre shear. Só o chão é projetado.

**Vantagem escondida da câmera com 4 rotações.** O sprite precisa de 8 direções de face, não de 4 × 8. A mesma biblioteca de 8 direções serve para qualquer yaw de câmera, porque girar a câmera 90° é o mesmo que deslocar o índice de direção do sprite em 2 posições. **A rotação de câmera custa zero arte adicional.**

## 4. A grade isométrica verdadeira

Com pitch 35,264° e yaw 45°, os eixos do chão sobem na tela a 30° exatos e um tile quadrado projeta um losango de proporção √3:1 ≈ 1,732:1.

O problema: 1,732 não é inteiro, então largura e altura nunca fecham juntas em pixels. A solução não é arredondar o ângulo, é **definir a grade pelo passo inteiro**.

| Parâmetro | Valor |
|---|---|
| Losango do tile | **52 × 30 px** |
| Passo entre tiles | **26 px na horizontal, 15 px na vertical** |
| Proporção real obtida | 1,7333 (erro de 0,07% sobre √3) |
| Ângulo real dos eixos | 29,96° (erro de 0,04°) |
| Deriva acumulada | **zero**, porque toda posição é múltiplo inteiro de (26, 15) |

Nenhum outro par pequeno empata: 66×38 tem passo 33×19 mas o tile é 14% maior e consome tela; 64×36 achata a geometria em 2,6%; 44×26 erra 2,3%.

    /\  <- 26 px de meia-largura, 15 px de meia-altura
  /    \
 /      \
 \      /
  \    /
    \/

passo em u: (+26, -15) passo em v: (+26, +15) qualquer tile = (u26 + v26, -u15 + v15), sempre inteiro

**Regra de autoria:** o artista desenha sobre uma grade fixa de 52×30 com passo 26×15, nunca "a 30 graus". O ângulo é consequência.

## 5. Paleta mestra

Uma paleta única, travada em arquivo (`.gpl` no Aseprite), compartilhada por todos os assets. 34 cores.

| Grupo | Cores |
|---|---|
| Preto e sombra | `#0D0F12` `#171A1F` `#22262D` `#2E343C` |
| Concreto e asfalto | `#3B414A` `#4A525C` `#5C6570` `#737D88` |
| Tijolo e ferrugem | `#7A4A35` `#98593C` `#B06A44` `#8A3F2C` |
| Madeira | `#5B4632` `#7A5C3E` `#96764F` |
| Vegetação morta | `#4A5240` `#5E6849` `#767F52` |
| Pele de zumbi | `#55614A` `#6F7D5E` `#8A9972` |
| Sangue e ferida | `#6B1F1F` `#8F2A26` `#7D3A3A` |
| Roupa civil | `#6A655B` `#8C8577` `#A89E8C` |
| Acento Comuna | `#D9A441` `#C96F2E` |
| Luz e fogo | `#F0C05A` `#F7E3A1` `#E0742B` `#F2A13C` |
| Fumaça e vidro | `#575F63` `#7B8386` |

**Saturação:** nada acima de ~55% de saturação, exceto fogo e os dois acentos da Comuna. A cena precisa ser cinzenta para o amarelo mostarda e o laranja saltarem sem esforço.

## 6. Cor como informação

| Informação | Cor | Onde aparece |
|---|---|---|
| Comuna (jogador) | `#D9A441` mostarda + `#C96F2E` laranja | Faixa no braço, toldo, barricada |
| Zumbi comum | `#6F7D5E` verde-cinza | Pele |
| Massa da horda | quase preto + rim `#55614A` | Shader |
| Recém-virado | pulso `#8F2A26` | Contorno do corpo no chão |
| Sucata | `#8A3F2C` ferrugem | Ícone e brilho de objeto coletável |
| Munição | `#B08D57` latão | Ícone e caixa |
| Ruído | `#C9D7DE` branco-azulado | Anel e mapa de calor |
| Perigo estimado | `#8F2A26` vermelho seco | Direção da horda |
| Interativo / objetivo | `#D9A441` | Rádio de evacuação |

Contraste mínimo entre facção e cenário: a Comuna é o único elemento quente da cena além do fogo.

## 7. Unidades da Comuna

**Canvas e âncora.** 32 × 56 px, âncora nos pés (centro-inferior, y = 54), sombra elíptica 16 × 8 separada. Escala comum a todas as unidades: mesma altura de olho, para leitura de hierarquia.

**Direções.** 8 faces obtidas de 5 desenhos + espelho horizontal (as faces 0°, 45°, 90°, 135°, 180° espelham 315°, 270°, 225°). Isso funciona porque a isometria é simétrica à esquerda e à direita.

**Animações por face.**

| Animação | Frames | fps | Observação |
|---|---|---|---|
| Idle | 4 | 8 | Respiração discreta, 1 px de deslocamento |
| Walk | 6 | 10 | Ciclo de 2 passos |
| Ação (atacar/coletar/construir) | 5 | 10 | Mesma base, prop diferente |
| Morte | 6 | 10 | Termina em corpo no chão |
| Hit | 1 | — | Flash de paleta, não frame novo |

**Custo.** 22 frames por face × 5 faces = **110 frames por unidade**. As 8 unidades da Comuna custam ~880 frames, reduzidos a ~600 pelo compartilhamento de base (civil, engenheiro e portador usam o mesmo corpo com props diferentes).

**Distinção por silhueta.** Cada tipo tem um marcador de contorno único, visível a 12 tiles de distância:

| Unidade | Marcador de silhueta |
|---|---|
| Civil | ombros caídos, sem arma, mochila pequena |
| Miliciano | pé de cabra apontando para baixo, postura inclinada |
| Besteiro | arco largo na horizontal, ocupa silhueta larga |
| Vigia | braço estendido, pistola, postura ereta |
| Engenheiro | martelo e tábua nas costas, caixa na mão |
| Portador | carga alta acima da cabeça |
| Batedor | corpo baixo, capuz, sem carga |
| Civil nomeado | faixa mostarda, silhueta idêntica ao civil |

## 8. Zumbis e a massa

**Corpos base.** Três silhuetas: magro, inchado, mutilado. Cada uma com 5 faces e 15 frames (walk 6, idle 4, attack 3, stagger 2) = **75 frames por corpo**, 225 no total.

**Variantes por paleta e parâmetro, sem arte nova.**
- Corredor: mesmo sprite do magro, paleta mais clara, animação a 14 fps e velocidade 2,5×.
- Gritador: corpo próprio, 12 frames × 5 faces = 60, com animação de boca aberta e anel de ruído no VFX.
- Brutamontes: corpo próprio, 75 frames, escala 1,4× (renderizado maior, não redesenhado).

**Corpo em conversão.** 4 estados no chão × 5 faces = 20 frames, mais 3 frames de "levantar" × 5 = 15. Estado pulsante obrigatório: o jogador precisa ver a janela de 8 segundos.

**A massa.** Não é sprite, é shader. Especificação:

| Componente | Especificação |
|---|---|
| Malha | Blob metabólico de 200 a 400 triângulos, recalculado a 10 Hz |
| Textura | Atlas de multidão 256×256, 4 variações (apertada, densa, dispersa, ferida) |
| Camadas de ruído | 3 (forma, ondulação, detalhe) para dar vida sem animação |
| Cor | `#171A1F` de base, rim `#55614A`, especular nenhum |
| Borda | Máscara de borda com dither 2 px para fundir com zumbis individuais |
| Animação | UV scroll lento + pulsação de escala 2% a 1 Hz |
| Transição | Dissolve por dither de 2 a 4 frames ao fragmentar |

**Kit de fragmentação.** Ao seccionar, a massa se divide em duas menores. Cada uma carrega uma "cicatriz" visual (borda irregular e mais escura) por 2 segundos: é o feedback de que o seccionamento funcionou.

## 9. Terreno, prédios e props

**Terreno (3D, texturas repetidas).** Seis materiais, cada um com textura 128×128 pixelada e 4 variações de decal:

| Material | Uso |
|---|---|
| Asfalto | Rua, com rachaduras e faixas |
| Calçada | Meio-fio, ladrilho, tampas |
| Terra e entulho | Terrenos baldios, canteiros |
| Piso interno | Lojas, salas, escritórios |
| Grama morta | Quintais |
| Água rasa | Poças, valas |

Decals (sprite, 8 peças): rachadura, poça, sangue seco, folhas, lixo, faixa viária, bueiro, pichação. Todas em versão que aceita rotação de 90° sem quebrar a grade.

**Prédios: kit modular.** Um kit de **15 módulos** cobre o quarteirão inteiro:

parede baixa, parede média, parede alta, janela simples, janela com sacada, vitrine, porta de rua, porta interna, esquina, telhado plano, telhado inclinado, telhado quebrado, escada externa, muro de terreno, portão de garagem.

Com 2 materiais (tijolo `#98593C`, reboco `#737D88`) e 15 módulos, combinados, saem 30 variações visuais. Duas peças especiais de gameplay: **telhado removível** (cutaway para ver o interior) e **parede oclusível** (material semitransparente usado nas 4 vistas).

**Props (45 peças).**

| Grupo | Quantidade | Observação |
|---|---|---|
| Carros | 12 (4 silhuetas × 3 estados: intacto, saqueado, queimado) | 3D, viram sucata ao desmontar |
| Veículos grandes | 3 (ônibus, van, caminhão) | 3D, carro-barricada |
| Mobília e eletrodomésticos | 12 | Sprite, coletável como sucata |
| Lixo urbano | 8 | Sprite, entulho de rua |
| Barricadas | 7 (madeira 3 níveis, saco de areia 2, arame 1, carro 1) | Precisam ler o nível de resistência |
| Construções da Comuna | 6 (abrigo, oficina, torre, fogueira, isca sonora, rádio) | Cada uma com estado de dano |
| Placas, postes, hidrantes | 6 | Cenário |

**Legibilidade de barricada.** Três níveis contam como resistência: nível 1 = tábua solta e inclinada, 2 = duas fileiras com pregos, 3 = tábuas cruzadas com arame. A silhueta é o indicador; nenhum número na tela.

## 10. Efeitos, luz e sombra

| Efeito | Frames | Nota |
|---|---|---|
| Sangue (impacto, respingo, poça) | 4 + poça | Vermelho seco `#8F2A26`, nunca saturado |
| Fogo | 8 | Única fonte de cor quente forte |
| Fumaça | 6 | Bloqueia visão, vale como cobertura |
| Faísca e impacto de bala | 4 | |
| Anel de ruído | 3 | Expande e desbota, por fonte |
| Flash de tiro | 2 | Alto contraste, é informação de alerta |

**Iluminação.** Oclusão ambiente assada em vertex color + até 3 luzes dinâmicas simultâneas (fogueira, lanterna, rádio) como sprites aditivos. Sem sombra dinâmica de luz: sombra é **elipse 16×8** sob cada unidade, sempre, inclusive em zumbi individual. Massa usa uma única sombra alongada.

**Noite (se entrar).** Não escurecer a cena toda. A noite muda a **paleta de luz**: fonte de calor ganha raio maior, tudo fora do raio perde 2 degraus de valor. Isso mantém a leitura e não custa iluminação real.

## 11. Interface e ícones

| Item | Especificação |
|---|---|
| Ícones de recurso e comando | 20 peças em 24×24 |
| Retratos de unidade | 11 peças em 64×64 |
| Cursores | 4 (padrão, ataque, coleta, construção) |
| Painéis e barras | 12 peças em 9-slice |
| Fonte | Pixel bitmap 8 px, com acentuação completa (português) |
| Sobreposição de ruído | Máscara 320×180 esticada, com paleta própria de 4 tons |

**Regra de HUD.** Nenhum número que o jogador não possa explicar. "Ruído do refúgio" aparece como barra e como cor, não como valor absoluto. Alerta de horda mostra seta e ícone de massa, nunca contagem.

## 12. Áudio (orçamento)

| Grupo | Quantidade | Nota |
|---|---|---|
| Passos por superfície | 12 (4 superfícies × 3 variações) | Volume por distância, é mecânica |
| Armas | 10 | Cada uma com cauda de eco em duas versões: beco e aberto |
| Zumbis | 12 | Vocalização individual + coro de massa em loop de 4 camadas |
| Construção e demolição | 10 | Ruído do jogador |
| Ambiente | 4 | Quarteirão, interior, noite, evacuação |
| Interface | 8 | |
| Música | 3 faixas de 90 s | Camadas que entram por nível de ameaça |

Prioridade de mixagem explícita: alerta > ruído do jogador > combate > ambiente > música.

## 13. Orçamento total de assets

| Categoria | Peças / frames | Semanas (1 artista) |
|---|---|---|
| Terreno e decals | 6 texturas + 8 decals | 0,5 |
| Prédios (15 módulos × 2 materiais) | 30 | 1,5 |
| Props e barricadas | 45 | 2,0 |
| Unidades da Comuna | ~600 frames | 3,0 |
| Zumbis | ~395 frames | 2,0 |
| Massa, shaders e VFX | 30 + 3 shaders | 1,5 |
| UI, ícones e fonte | ~140 | 1,5 |
| Áudio | ~60 | 2,0 (terceirizável) |
| **Total** | | **~14 semanas** |

**O corte do protótipo.** A vertical slice usa um terço disso: 8 peças de terreno, 1 kit de prédio com 1 material, 12 props, 4 unidades (civil, miliciano, besteiro, engenheiro), 2 zumbis, 1 shader de massa, UI mínima. **~2 semanas de arte**, dentro das 6 do plano.

## 14. Pipeline e ferramentas

**Ferramentas.** Aseprite para sprite e paleta, Blender para módulos e props 3D, Godot 4.x como engine, Audacity e um sintetizador para áudio.

**Estrutura de pastas.**

horderts/ art/ palette/horderts.gpl sprites/units/comuna/{civil,miliciano,besteiro,engenheiro,...}/ sprites/zombies/{magro,inchado,mutilado,gritador,brutamontes}/ sprites/vfx/ sprites/ui/ models/buildings/ models/props/ textures/ground/ textures/walls/ audio/{steps,weapons,zombies,ui,music}/


**Convenção de nome.**

{classe}{faccao}{id}_{anim}d{direcao}{frame}.png

u_com_civil_walk_d3_04.png z_zmb_magro_attack_d0_02.png bld_mod_parede_media_tijolo.png prp_car_sedan_queimado.png vfx_fogo_08.png


`classe`: u (unidade), z (zumbi), bld (prédio), prp (prop), vfx, ui, tex.

**Folha de sprite.** Exportar uma folha por unidade e animação, em grade de 32×56 na ordem das direções 0 a 7. No Godot, `Sprite3D` com `hframes = 8` e `vframes = n`, mais `AnimationPlayer` trocando o índice. Nada de `AnimatedSprite3D` individual por zumbi em massa: `MultiMesh` com UV por instância.

**Regras de importação.**

| Asset | Filtro | Mipmap | Compressão |
|---|---|---|---|
| Sprite de unidade e zumbi | Nearest | Não | Lossless |
| Textura de chão e parede | Nearest | Sim, com bias +0,5 | Lossless |
| UI e fonte | Nearest | Não | Lossless |

**Etapas obrigatórias.**

1. Blockout cinza jogável antes de qualquer arte final: cápsulas e caixas.
2. Arte final só depois do teste de 800 instâncias rodando a 60 fps.
3. Revisão de legibilidade em 480×270, não em 1080p. Se não lê no zoom mais próximo, refazer.
4. Teste de silhueta: converter todos os sprites para preto puro e verificar se ainda se distinguem.

## 15. Regras de mão (proibições)

1. **Sem outline preto puro.** Contorno usa a versão mais escura da cor local. Preto puro só em silhueta contra luz de fogo.
2. **Sem rotação de sprite.** Nem 90°. Sprite girado quebra a grade e treme.
3. **Sem escala fracionária em sprite.** Variação de tamanho só em múltiplos inteiros (brutamontes 1,4× é exceção consciente, aceita por ser massa e não precisar de leitura fina).
4. **Sem anti-alias, sem blur, sem glow suave.** Brilho é sempre aditivo em blocos.
5. **Sem dithering em unidade.** Some na escala de jogo e vira sujeira.
6. **Sem detalhe abaixo de 2 px.** Detalhe de 1 px isolado desaparece no upscale.
7. **Sem sombra desenhada no sprite.** Sombra é elipse separada, para não conflitar com oclusão.
8. **Sem texto na arte.** Rótulo é UI, nunca parte do sprite.

## 16. Produção nas 6 semanas

| Semana | Arte | Entregável |
|---|---|---|
| S1 | Blockout total em cinza; teste de 800 instâncias; paleta travada | Cena jogável sem arte |
| S2 | Terreno, 1 kit de prédio, 6 props, 1 zumbi, 1 civil | Primeira cena legível |
| S3 | 4 unidades, 2 zumbis, barricadas, VFX essencial | Combate e construção legíveis |
| S4 | Shader de massa, transição e fragmentação, corpo em conversão | O sistema central finalmente visível |
| S5 | UI completa, ícones, sobreposição de ruído | Jogo apresentável |
| S6 | Polimento, correções de legibilidade, captura de trailer | Slice pronta para playtest |

## 17. Pendências

| # | Decisão | Opções | Impacto |
|---|---|---|---|
| 1 | Altura dos prédios | **1 a 2 andares com telhado removível (recomendado)** ou 3 a 4 andares com oclusão pesada | Define o kit e a leitura do mapa |
| 2 | Gore | **Sugestão (manchas e silhuetas, recomendado)** ou explícito | Paleta, público, classificação |
| 3 | Outline | **Escuro local (recomendado)** ou preto puro | Estilo geral de todos os sprites |
| 4 | Ciclo dia/noite no protótipo | **Fora (recomendado)** ou dentro | +1 semana de arte e de luz |

## 18. Correções ao GDD v1.1

| Item do GDD | Correção | Motivo |
|---|---|---|
| "Texturas de chão autoradas já no losango √3:1" | O chão é geometria 3D com textura quadrada e repetida. O losango vem da projeção | Autorar losango à mão é trabalho dobrado e gera emenda visível |
| "Tile de lado 1 vira losango de √3:1" sem dimensão em pixel | Fica fixado em **52×30 px**, passo **26×15** | É o menor par que respeita √3 com passo inteiro e sem deriva |
| Escala de personagem não definida | Humano = 51 px de altura | Define canvas de sprite, props e portas |
| Altura de prédio não considerada | A 640×360, um prédio de 3 andares ocupa 75% da tela | Exige decisão 1 acima |
