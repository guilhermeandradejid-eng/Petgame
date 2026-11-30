# Plumbdeep v3 — demo jogável

A Guilda do Prumo desce por uma corda até o **Andar 1 do abismo (Mata de Lume)**. Você escolhe um dos quatro heróis
(Cavaleiro, Arqueira, Maga, Clérigo) e joga **sozinho** ou com os outros três como **aliados de IA**. Há dois modos:

- **Expedição** (o modo principal): uma corrida curta de 10 a 15 minutos. A guilda desce, explora 4 áreas ligadas,
  abre baús, enfrenta o mini-chefe, pega o saque pesado e sobe com ele sob perseguição.
- **Arena**: o treino de antes, na Poça sob a Cascata. São 7 ondas e depois ondas sorteadas, com o boneco de treino
  e a tecla G para abrir um baú de teste.

## Novidades desta versão (v4: cenário, efeitos e variedade de combate)

Resposta ao teste: "a grama ainda não está legal", "props de baixa qualidade e texturas", "habilidades muito
parecidas", "gameplay repetitiva sem variações de ataques". As ideias que ficaram para depois estão em **IDEIAS.md**.
Folhas antes/depois (render por software, qualidade iPhone): `../provas-fantasia/plumbdeep-v3/midia/v4_cenario_antes_depois.jpg`,
`v4_habilidades_antes_depois.jpg` e `v4_combate_inimigos.jpg`.

**Cenário**
- **Gramados de verdade** (`fase/grama.gd`, `shaders/grama.gdshader`, `shaders/gramado.gdshaderinc`): manchas densas e
  orgânicas que se dissolvem na borda, com um **leito pintado no chão** na mesma forma e cor da raiz (acabou o pé
  preto e o musgo-camuflagem). Grama alta na beira norte e em volta de fungos, colunas e rochas; trilhas limpas;
  secura por área. Cada lâmina balança pela raiz, os heróis deixam **rastro deitado** (volta em ~5 s) e golpes médios
  e pesados **cortam** a grama (rebrota em ~12 s). Rajadas sobem do abismo a cada ~10 s. Na qualidade média (PC) entra
  uma camada extra de tapete.
- **Chão por área**: húmus na mata, na volta e na poça; seixos na borda da trilha; lascas de cogumelo perto dos fungos;
  gravetos e ossos no ninho; lama nas trilhas. Saíram as "veias" escuras do chão.
- **Ruína de Thessimor**: piso de **lajes encaixadas** (rejunte, desníveis, lajes partidas, faltando, levantadas por
  raiz, grama e musgo só nas juntas), **colunata** dórica (base, fuste canelado, capitel; inteiras ao norte, quebradas
  no meio, tocos ao sul), arquitrave e tambores caídos; **parede do segredo** em alvenaria com fenda de luz que pulsa
  quando você chega perto e desmorona em blocos; **placas de runa** redondas ligadas ao cofre por canaletas que acendem;
  cofre num estrado com velas e correntes que caem ao destrancar; selos de arena com espinhos de pedra e véu magenta.
- **Ninho do Carrasco** procedural: anel de galhada com casca de verdade, ossos, costelas, crânios em estacas e o cepo com
  o machado; o anel colide (4 entradas).
- **Poça**: margem pela profundidade real, espuma de beira, correnteza da cascata; sumiu a linha clara que "nadava".
- **Pouso**: acampamento da guilda (fogueira acesa, sacos de dormir, caixotes, barris, placa) e cesto de **vime**.
- **Composição**: cristais facetados (ciano na Poça e no Ninho, violeta na Ruína), estalagmites, troncos caídos com musgo,
  raízes, os restos de um aventureiro na entrada da Mata, a carga da guilda espalhada na Trilha, pedregulhos nos paredões.
- **Props com a luz do mundo** (shader `mini`): baús, colunas, ponte, cesto e berço recebem as poças de luz das lanternas
  e das colônias, e o pé assenta no chão. Veio de madeira nos baús e na ponte. Texturas novas geradas por script
  (`ferramentas/`): casca, laje v2 e atlas de runas.
- **O cenário mexe na luta**: **urnas** na Ruína e no Ninho quebram com qualquer golpe e soltam ouro; na luta da Poça
  **estalactites** caem com aviso de 1,3 s e ferem quem estiver embaixo, herói ou inimigo.

**Efeitos das habilidades** (`fx/fx.gd`): cada habilidade ganhou uma assinatura própria de forma e cor.
- Investida âmbar com fantasmas do herói e sulcos com brasa; Grito vermelho com ondas de som, arcos `)))`, "veia de raiva"
  e corrente vermelha até cada inimigo provocado; armadura como anel de brasa que bate como coração.
- Chuva de Flechas com mira ciano própria e **flechas 3D** que cravam; Flecha de Gelo com cristal na ponta, trilha de
  cristais no ar e flor de cristais no alvo.
- Corrente em Cadeia **violeta** com uma esfera que viaja de alvo em alvo; Lampejo deixa um **fantasma da Maga** que é a
  bomba; Arco Voltaico com raio que desce do alto e raízes rentes ao chão (não se confunde mais com a Cadeia).
- Martelo Sagrado com **malha de martelo** própria, runas que sobem e correm pelo chão e pedras 3D (sem a coluna que tapava
  os personagens). Congelar, Estilhaço e gelo no chão com cristais 3D; Vapor em espiral.
- Base: formas novas (mira, runa, floco, pena, cruz, veia de raiva, queimadura), cor por instância (fim do "tudo
  branco-creme" no aditivo: a cor era escrita como sRGB num atributo linear), peças 3D em MultiMesh, cache das grades de
  chão (as marcas que se movem agora seguem o relevo) e pré-aquecimento dos shaders.

**Habilidades com papéis distintos** (os ids continuam iguais; detalhes em COMBATE.md "v4: habilidades redesenhadas")
- **Pancada de Escudo = Aparar**: um golpe corpo a corpo de frente nos 12 primeiros quadros é **APARADO!** (sem dano,
  atacante atordoado, Pancada crítica, meia recarga de volta). O botão K pisca "APARE!" quando um golpe vai chegar.
- **Tiro Carregado = Flecha-Arpão**: empurra a fila 1,4 m; quem bate em parede, coluna ou beira fica **PREGADO!**.
- **Esmagamento = Salto do Juízo**: salta até 4,5 m, invulnerável no ar, e no pouso **puxa** os inimigos para o centro.
- **Bênção = Santuário**: um círculo que fica 5 s; aliados dentro regeneram e tomam 30% menos dano, inimigos ficam lentos.

**Variações de ataque** (detalhes em COMBATE.md "v4: variações de ataque")
- **Segurar o Ataque carrega** um golpe por classe: Corte Giratório (Cavaleiro), Leque d'Água (Arqueira), Globo de
  Faíscas (Maga), Onda Sísmica (Clérigo). Soltar logo depois de encher = soltura perfeita (crítico).
- **Golpe de esquiva**: atacar durante a esquiva ou logo depois dá uma investida; depois de uma esquiva perfeita vira
  **CONTRA-ATAQUE** (x2).
- **Execução**: o finalizador num inimigo atordoado, congelado ou preso dá x1,75 e vira pesado.
- **Finalizador ritmado**: uma pausa curta antes do 3º golpe troca o finalizador (Estocada, Tiro Duplo, Leque Voltaico,
  Badalada).

**Inimigos** (detalhes em COMBATE.md "v4: inimigos")
- Golpes novos com os clipes que já existiam: **bote** do Afogado (em bando da Ruína em diante), **salto** da Aranha,
  **investida de escudo** do Guarda (se errar fica cansado de costas) e varrida encadeada, **rajada** de 3 piches do
  Cultista, **chuva de esporos** do Brotado, Carrasco na fase 2 com decapitação dupla, **onda de choque** do salto
  (atravesse com a esquiva) e giro que encadeia no salto.
- **Telegrafia com a forma real** do golpe: setor para cone e arco, faixa para linha e investida, anel para a onda, uma
  marca por projétil.
- **Afixos de elite** em inimigos comuns: **Blindado** (dourado, mais vida, só golpe pesado interrompe), **Veloz** (ciano)
  e **Explosivo** (magenta, estoura ao morrer e fere todo mundo). Chance cresce por área; nunca na Mata.
- **Diretor de ataques**: no máximo 2 inimigos comuns batendo corpo a corpo no mesmo herói no iPhone (3 no PC) e 1 à
  distância; os outros rondam.

## Novidades da versão anterior (v3 expedição)

- **Título:** escolha o herói, ligue ou desligue os **Aliados de IA** e toque em **EXPEDIÇÃO** ou **Arena**.
- **A expedição inteira jogável**, com o combate novo. Os detalhes estão na seção "Como funciona a expedição", logo
  abaixo, e a API da fase em `fase/FASE.md`.
- **Botão Interagir** (tecla E, LB no controle). Ele só aparece quando há algo ao alcance e mostra o que faz:
  abrir baú, baú trancado, pegar o Badalo, largar o Badalo ou segurar o guincho.
- **HUD da expedição**, sem o contador de ondas. No alto aparecem a área, o objetivo ("Explore: Ruína de
  Thessimor", "Sobreviva às ondas · onda 2 de 3", "Leve o Badalo até a corda"), o ouro e os inimigos. Uma seta
  dourada aponta o objetivo quando ele está longe. O **minimapa** fica no canto, e as áreas que você ainda não
  visitou aparecem escuras. A barra do guincho aparece na subida.
- **Baús:** a escolha 1 de 3 de Penduricalhos (Sorteio do combate) e ouro. O baú do Carrasco garante Prata.
- **Tela de resultado:** ouro, tempo, inimigos por tipo, baús, Badalo, segredo e relíquias. "Voltar à Sede" leva
  de volta ao título. Se a guilda cair, a tela é de derrota.
- **Inimigos:** a fase pede os inimigos de cada encontro e o combate os cria no ponto pedido. Os 7 tipos se misturam
  por área e a dificuldade cresce com a área: a vida ganha o bônus de "onda" 1 na Mata, 2 na Ruína, 3 na Poça, 4 no
  Ninho e 5 na subida. O conjunto de inimigos ganhou 4 Afogados, 1 Guarda e 1 Aranha, para a perseguição.
- **Modelos:** heróis e inimigos com os GLBs da última entrega (o Clérigo com a barba e a coroa novas). Os GLBs da
  fase (baús, placas, Badalo, berço, cesto, ponte, ninho) estão com `importer="keep"`.
- **Correções encontradas no teste da expedição inteira:**
  - Um inimigo morto nunca voltava ao conjunto. Depois de 6 Afogados mortos, a Arena também travava as ondas.
  - O Carrasco ficava preso no urro: cada golpe recomeçava o urro e ele não entrava na fase 2.
  - Os golpes mais longos ou o knockback podiam jogar alguém no abismo. Agora a colisão desliza pela beira e pelos
    obstáculos.

## Como funciona a expedição

```
POSTO (26 m acima) ─corda─▶ POUSO ── MATA DOS COGUMELOS ── RUÍNA DE THESSIMOR ── POÇA SOB A CASCATA ══ponte══ NINHO
                              ▲                              (segredo a oeste)                                 │
                              └──────────── TRILHA DO DESABAMENTO (abre quando o Badalo sai do berço) ◀────────┘
```

1. **Descida:** uma cinemática de 5,5 s. A guilda escorrega pela corda até o Pouso. Espaço pula a cena.
2. **Mata dos Cogumelos:** 2 encontros leves (3 Afogados; 2 Aranhas e 1 Brotado), 1 baú comum e sacos de ouro (é só
   passar por cima).
3. **Ruína de Thessimor:**
   - Guarda Afundado e 2 Cultistas.
   - O **cofre está trancado por 2 placas de pressão**, uma máquina para dois. Você pisa numa placa e um aliado de
     IA corre para a outra. Sozinho, pise numa e corra até a outra: a placa fica afundada 4,5 s e a runa pisca antes
     de soltar.
   - Abrir o cofre acorda 3 Afogados e um Lanterneiro.
   - **Segredo:** a parede rachada a oeste quebra com o 3º golpe do combo ou com uma habilidade. Atrás dela há um
     nicho com baú e 60 de ouro.
4. **Poça sob a Cascata:** uma arena em que as saídas se fecham com pedras e luz magenta. São 3 ondas que sobem da
   água, e no fim cai um baú raro. Aqui valem as reações:
   - Flecha de Gelo num inimigo dentro d'água: **a poça inteira congela** e quem está dentro fica preso.
   - Arco Voltaico da Maga na água: **a Corrente** acende a poça.
5. **Ponte e Ninho:** 2 Aranhas sobem na ponte. Depois vem o **Carrasco de Thessimor** com 2 Afogados, com a ponte
   selada. O baú do chefe garante Prata.
6. **Saque pesado:** o **Badalo de Thessimor** fica no berço. Quem pega anda a 55% da velocidade. Se essa pessoa cair,
   o Badalo fica no chão; qualquer um pega de novo, e Interagir larga o Badalo para passar a outro herói. Ao pegar,
   o ninho desaba e abre a Trilha do Desabamento, um atalho de volta.
7. **Subida:** volta pelo atalho com **perseguição crescente**. No começo vem um grupo a cada 13 s; depois de 2 min,
   um a cada 5 s. Os grupos surgem atrás e às vezes à frente, e há uma emboscada com Guarda no meio da trilha.
8. **Extração:** no Pouso, **segure Interagir no guincho**. Sozinho leva 9 s; com um aliado girando junto, 1,7x mais
   rápido (os aliados de IA vão para a manivela). O cesto sobe e aparece a tela de resultado.

Regras da corrida:
- **Herói caído:** um companheiro perto levanta.
- **A guilda inteira caiu:** a primeira vez, "a corda ainda segura" (todos levantam com 60% e os inimigos perto são
  empurrados). Na segunda, a expedição acaba.
- **Aliados de IA na expedição:** seguem, lutam, levantam caídos, usam as habilidades, pisam na outra placa e giram o
  guincho. Se ficarem presos numa quina ou mais de 16 m para trás, reaparecem atrás de você.
- **Inimigos que ficam a mais de 40 m de todos** por 6 s saem do jogo, sem contar como abate.

## Novidades da versão anterior (v3 combate)

Detalhes, números e API em **COMBATE.md**. Resumo: controle fluido estilo Hades (anda e mira durante o combo,
avanço curto a cada golpe, qualquer golpe cancela em esquiva, buffer de 150 ms, esquiva com 2 cargas, rastro e
esquiva perfeita); **3 habilidades por classe** (K, L, U / 3 botões em volta do Ataque); o **Passar item saiu**;
a **resina/Visgo saiu e entrou o Gelo** (Flecha de Gelo, Casca de Gelo no aliado, congelar, Estilhaço, Vapor);
efeitos ancorados na arma e no chão; juice com hierarquia; **Penduricalhos** (43 relíquias, conjuntos, Metades,
Amaldiçoadas, escolha 1 de 3 — tecla G abre um baú de teste); heróis e inimigos com os GLBs da última entrega.

## Novidades da v2

- **Personagens chibi low poly.** Os 4 heróis (1.580 a 1.724 triângulos, rosto de anime pintado, 4 expressões trocadas
  por UV, contorno fino) e 7 inimigos (684 a 1.560 triângulos). Os esqueletos, as animações dos heróis e as fichas de
  timing são os mesmos de antes; os controles, os combos, a hierarquia de impacto e os efeitos não mudaram.
- **Inimigos novos e IA por papel** (telegrafia legível: o inimigo carrega a pose, o magenta pulsa e a área do golpe
  cresce no chão até a borda):
  - **Afogado** (comum, bando): arranhão e agarrão. No máximo 2 atacam o mesmo herói; os outros rondam em volta.
    3 peles diferentes. Sai da água com a animação `surge`.
  - **Lanterneiro Cego** (suporte): fica atrás dos Afogados, pulsa a isca (cura +3 e fúria nos aliados perto) e usa a
    isca hipnótica, que puxa quem olha para ele (vire as costas). Golpe médio durante o pulso o atordoa.
  - **Aranha-de-teia**: ronda a 4-5 m, cospe teia (prende 2 s; a esquiva solta) e dá o bote em quem está preso.
  - **Cultista da Boca**: cospe piche em arco (marca no chão onde vai cair), a poça deixa lento; foge aos pulinhos
    quando você chega perto.
  - **Brotado**: sopro de esporos (nuvem que fere) e porretada; ao morrer **sempre estoura** (anel magenta avisa) e
    fere heróis e inimigos em volta.
  - **Guarda Afundado** (elite): guarda alta frontal ("bloqueou"); pelas costas o dano é x1,5 e quebra a guarda.
    Pancada em área e varrida. Perde o elmo e a ombreira na morte.
  - **Carrasco de Thessimor** (mini-chefe, onda 5): decapitação em linha, giro de 360°; com metade da vida urra
    (invulnerável, empurra) e entra na fase 2 (machado aceso, telegrafia mais curta, salto esmagador com marca no
    alvo). Barra de vida própria no alto.
  - Reações pelo peso do golpe: leve = `dano`, médio = `dano_forte` com recuo, pesado = `atordoado`. Golpe leve não
    interrompe telegrafia nem ataque (hiper-armadura); depois de uma reação forte o inimigo fica firme por 50 quadros
    (não trava em cadeia). Duas mortes por inimigo, sorteadas; a morte toca até o chão e só então se desfaz.
- **Balanço** (feedback: "com a máquina junto os inimigos morrem muito rápido"):
  - Vida em golpes básicos de **um** herói (leve 1, médio 2, pesado 3): Afogado 8, Lanterneiro 9, Aranha 6,
    Cultista 7, Brotado 10, Guarda 32, Carrasco 90; um pouco mais a cada onda.
  - A vida escala com os heróis em campo: x(0,55 + 0,45 x heróis). Sozinho = 1,0x; com 3 aliados = 2,35x.
  - **Aliados de IA mais fracos**: metade do dano, knockback e atordoamento x0,6, habilidade 1,6x mais lenta, pausa
    entre golpes (quase sem combo) e um tempo de reação antes de cortar uma telegrafia. Eles priorizam levantar
    caídos, curar, pôr Casca de Gelo e bater em quem ameaça **você**, de preferência num alvo diferente do seu. O número de
    dano dos aliados aparece menor e azulado.
- **Jogar sozinho / com aliados**: no título, escolha o herói e toque **Jogar sozinho** ou **Jogar com aliados**.
  No menu de pausa, **Aliados: ligados/desligados** muda a qualquer momento (a vida dos inimigos vivos acompanha).
  Sozinho, a troca de classe põe o novo herói no lugar do anterior .
- **Inimigo de treino** (menu de pausa ou tecla Y): um boneco que não ataca, reage aos golpes e mostra o dano de cada
  um, o total e o dano dos últimos 3 s. As ondas param enquanto ele está ligado; ao desligar, a onda recomeça.
- **Ondas**: contador "Onda N / 7" com a frase da onda. 1: 4 Afogados · 2: Afogados + Lanterneiro · 3: Afogados +
  2 Aranhas · 4: Afogados + 2 Cultistas + Brotado · 5: **Carrasco** + Afogados · 6: Guarda + Afogados + Lanterneiro +
  Aranha · 7: todos juntos. Depois da 7, ondas sorteadas com um elite a cada duas.
- **Som**: os inimigos novos usam a biblioteca existente, com eventos novos em `audio/godot/eventos.json`
  (`aranha_chiado`, `aranha_bote`, `teia_lancar`, `teia_prende`, `cultista_cuspe`, `piche_poca`, `cultista_foge`,
  `brotado_esporos`, `brotado_estouro`, `carrasco_urro`, `carrasco_swing`, `carrasco_impacto`, `guarda_bloqueio`,
  `lanterneiro_pulso`, `lanterneiro_isca`).

## Como abrir

- **iPhone (Safari) ou PC (Chrome, Edge, Firefox, Safari):** abra a página publicada da pasta `demo_web/`, espere a
  barra encher (cerca de 42 MB na primeira vez) e toque em **Tocar para começar**. O toque libera o som e, onde o
  navegador deixa, a tela cheia. No iPhone, o Safari não deixa o jogo em tela cheia; para esconder as barras use
  Compartilhar → Adicionar à Tela de Início. O jogo funciona em pé e deitado (deitado é melhor).
- **Godot 4.7.2 (editor):** abra a pasta deste projeto (a que tem `project.godot`) e aperte F5. Sem argumentos o
  projeto abre o título. Argumentos de teste: `-- jogar=1` (pula o título), `modo=expedicao|arena`, `-- sozinho=1`,
  `-- heroi=0..3`, `-- q=0` (qualidade baixa); na Arena `-- auto=1`, `-- onda=N`, `-- treino=1`; na expedição
  `piloto=1` (o herói do jogador percorre a rota inteira sozinho: luta, abre os baús, resolve as placas e o segredo,
  pega o Badalo e gira o guincho), `pular_descida=1`, `ir=ruina|poca|ninho`, `forte=N`, `deus=1`, `turbo=1` (com
  `--fixed-fps 60`), `fotos=<pasta>`, `sair_fim=1`.
- Gerar a página: `Projeto → Exportar → Web` (preset já configurado, template sem threads) e depois
  `python3 web/empacotar.py` (gzip -9 do .wasm e do .pck em partes .bin de até 14 MB e o `index.html` próprio).

## Controles

| Ação | Toque | Teclado | Controle |
|---|---|---|---|
| Andar | joystick virtual (metade esquerda; empurrar até a borda corre) | WASD / setas (Shift corre) | analógico esquerdo (gatilho direito corre) |
| Ataque (combo de 3) | botão grande **Ataque** | J | X / Quadrado |
| **Carga** (v4) | **segurar** Ataque (o anel dourado do botão enche) | segurar J | segurar X |
| **Golpe de esquiva** (v4) | Ataque durante a esquiva ou logo depois | Espaço e J | A e X |
| **Aparar** (v4, Cavaleiro) | Pancada (K) quando o botão pisca "APARE!" | K | Y |
| Habilidades 1, 2, 3 | os 3 botões em arco em volta do Ataque (o anel mostra a recarga) | K, L, U | Y, B, RB |
| Esquiva (invulnerável, 2 cargas) | **Esquiva** | Espaço | A / X |
| **Interagir** (baú, Badalo, guincho: segure) | botão **Interagir** (aparece acima das habilidades quando há algo perto) | E | LB |
| Pular a descida | — | Espaço / Enter | A |
| Teste: levar o grupo ao baú fechado mais perto | — | F8 | — |
| Baú de relíquia (teste, só na Arena) | — | G (1/2/3 escolhe) | — |
| Bloqueio (só Cavaleiro) | — (parado de frente ele bloqueia sozinho) | — | — |
| Trocar classe | menu de pausa | 1, 2, 3, 4 | — |
| Aliados liga/desliga | menu de pausa | T | — |
| Inimigo de treino (só na Arena) | menu de pausa | Y | — |
| Título: aliados de IA | botão **Aliados de IA** | T | X |
| Título: começar | **EXPEDIÇÃO** / **Arena** | Enter (Expedição) / R (Arena) / Z (sozinho) | A / Y |
| Voltar ao título | menu de pausa | — | — |
| Pausa | botão no canto superior direito | Esc ou P | Start |
| Mostrar FPS | menu de pausa | F | — |

Combo: aperte Ataque de novo logo depois do golpe (a entrada fica guardada por 150 ms); dá para andar e mirar
durante o combo e cancelar qualquer golpe na esquiva. As habilidades estão em COMBATE.md.

## O que testar

1. **A expedição inteira** (o mais importante desta rodada): descida, as 4 áreas, as placas do cofre (sozinho e
   com aliados), o segredo da ruína, as ondas da Poça, o Carrasco, o Badalo nas costas, a fuga pela trilha, o
   guincho e a tela de resultado. Diga se o ritmo de 10 a 15 min está bom e se a subida pesa o suficiente.
2. **Tela inicial:** toque num herói (ele comemora), escolha os aliados e toque em **EXPEDIÇÃO** ou **Arena**.
3. **Ritmo e peso de cada classe**:
   - Cavaleiro: corte, revés, golpe descendente (antecipação longa, pés plantados). Habilidade: pancada de escudo
     com investida curta e empurrão forte.
   - Arqueira: tiros rápidos (puxar, soltar, recuo do arco; as flechas d'água molham). Habilidades: tiro
     carregado, Flecha de Gelo (inimigo congela; aliado ganha Casca de Gelo) e salto para trás com chuva de flechas.
   - Maga: faíscas do cristal do cajado. Habilidade: Arco Voltaico; dentro da poça vira **a Corrente**.
   - Clérigo: maçadas com a cabeça da maça atrasando; o terceiro é o esmagamento. Habilidade: Bênção (círculo
     consagrado, cura, levanta caídos, empurra inimigos).
4. **Hierarquia de impacto** (feedback da prévia): os golpes básicos agora são leves e rápidos; o grande impacto
   ficou só para as habilidades e para a Corrente. Veja a tabela abaixo.
5. **Interação-assinatura:** com a Arqueira, mire a Flecha de Gelo num aliado que está na água (ou deixe a IA
   fazer: ela protege a Maga e você). Depois, com a Maga dentro da poça, use o Arco Voltaico: a Corrente corre pela
   água e eletrocuta os inimigos molhados; quem está com Casca de Gelo aparece como **Isolado!** e não toma dano;
   quem está na água sem casca toma dano. Gelo + raio num inimigo congelado = **Estilhaço**.
6. **Penduricalhos:** os baús da expedição abrem a escolha 1 de 3; na Arena, a tecla G. O cinto fica embaixo, no
   meio da tela.
7. **Inimigos:** veja a lista em "Novidades". Teste cada onda com `-- onda=N` ou jogando; o inimigo de treino serve
   para comparar o dano dos golpes.
8. **Vida e reviver:** a barra do grupo fica no alto à esquerda. Herói caído ganha um anel dourado no chão; fique
   perto dele para levantá-lo (os companheiros de IA fazem isso também). Se todos caírem, na Arena a onda recomeça;
   na expedição a corda segura uma vez, e na segunda a corrida acaba.
9. **Som:** golpes, impactos, passos (pedra/água), ambiente da caverna (cascata, goteiras, lanternas, fungos),
   música de exploração no título e de tensão no combate. Volume no menu de pausa.

## Tabela de intensidade por golpe

Nível: **leve** = básico rápido; **médio** = 3º golpe do combo; **pesado** = habilidade/especial e a Corrente.
Hit-stop em quadros de 60 Hz; tremor em "trauma" (o tremor da tela é trauma², então 0,05 quase não se vê);
zoom = soco de FOV; câmera lenta em quadros da história; knockback em metros.

| Golpe | Nível | Hit-stop | Tremor | Zoom | Câm. lenta | Knockback | Efeito |
|---|---|---|---|---|---|---|---|
| Cavaleiro · corte (1º) | leve | 2 | 0,05 | — | — | 0,14 | estrela pequena, talho curto, 5 faíscas |
| Cavaleiro · revés (2º) | leve | 2 | 0,06 | — | — | 0,16 | idem |
| Cavaleiro · golpe descendente (3º) | médio | 5 | 0,24 | — | — | 0,45 | anel curto e poeira no chão, 12 faíscas |
| Cavaleiro · pancada de escudo | pesado | 10 | 0,62 | 0,05 | 12 | 1,1 | meias-luas de choque, onda de poeira, detritos, distorção |
| Arqueira · tiro rápido (1º) | leve | 1 | 0 | — | — | 0,10 | estrela pequena, 3 faíscas; soltura sem tremor |
| Arqueira · tiro firme (2º) | leve | 2 | 0,03 | — | — | 0,12 | idem |
| Arqueira · tiro rápido (3º) | médio | 4 | 0,18 | — | — | 0,35 | estrela média |
| Arqueira · tiro carregado | pesado | 8 | 0,55 | 0,045 | 12 | 1,0 | espiral de vento, anel de pressão, soltura com tremor e zoom |
| Maga · faísca (1º) | leve | 1 | 0,03 | — | — | 0,08 | raio fino de 1 ramo, sem círculo rúnico, luz baixa |
| Maga · faísca revés (2º) | leve | 2 | 0,04 | — | — | 0,10 | idem |
| Maga · faísca (3º) | médio | 4 | 0,20 | — | — | 0,30 | raio de 3 ramos, anel no alvo, arcos residuais |
| Maga · Arco Voltaico / Corrente | pesado | 10 | 0,70 | 0,06 | 16 | 0,6 | círculo rúnico, Corrente na água, luz azul na caverna |
| Clérigo · maçada (1º) | leve | 3 | 0,08 | — | — | 0,18 | estrela dourada pequena, sopro de poeira, achatamento leve |
| Clérigo · revés de maça (2º) | leve | 3 | 0,09 | — | — | 0,20 | idem |
| Clérigo · esmagamento (3º) | médio | 6 | 0,30 | — | — | 0,50 | anel, marca de choque, poeira, achatamento médio |
| Clérigo · Bênção | pesado | 8 | 0,55 | 0,045 | 12 | 0,8 | círculo consagrado, luz sagrada, cura, empurrão, poeira |

Regras gerais: soco de zoom só existe nos golpes com zoom na tabela (antes todo golpe dava zoom); a onda de choque
no cenário (fungos, grama, lanternas) é proporcional ao tremor; o flash no alvo é de 1 quadro nos leves e 2-3 nos
pesados; a câmera lenta extra só acontece no último inimigo de cada onda.

## Desempenho (iPhone)

- Compatibility/WebGL2, sem threads (não precisa de cabeçalhos COOP/COEP).
- Qualidade **baixa** (padrão no iPhone/Android): 3D em 60% da resolução, sem pós de tela, 14 esporos, até 5
  inimigos vivos. **Média** (padrão no PC): 3D em 85%, pós de tela, 40 esporos, até 8 inimigos. Troque no menu de
  pausa e ligue o FPS para conferir.
- Texturas em VRAM comprimida (ETC2/ASTC para o celular, S3TC/BPTC para o PC) com mipmaps; áudio em OGG mono.
- Se o navegador perder o contexto WebGL (pouca memória, troca de app), a página mostra um aviso e um botão de
  recarregar.

## Limites conhecidos

- O teste automático foi feito em Chromium sem GPU (SwiftShader, menos de 1 fps); o desempenho real no iPhone
  precisa ser conferido no aparelho.
- A IA dos companheiros é simples (segue, ataca, levanta caídos, usa Casca de Gelo e habilidades em situações óbvias).
- A IA dos inimigos foi conferida em partidas automáticas (todas as ondas rodam, os inimigos telegrafam, acertam e
  morrem); o equilíbrio fino (dano do Carrasco, frequência da teia) precisa de jogo de verdade no iPhone.
- Na expedição, os fungos gigantes e as colunas da ruína que ficam entre a câmera e o herói abrem um furo
  pontilhado. Os cogumelos médios e as rochas não abrem.
- v4: o limiar da carga no toque (16 quadros) não foi testado com dedo de verdade; o aparar é generoso contra o Guarda;
  no iPhone (qualidade baixa) os gramados são mais ralos que no PC; a montagem da fase ficou mais longa (~0,4 s no PC
  com a CPU disputada; conferir no iPhone). O teste foi todo com render por software (llvmpipe), sem aparelho.
- v4: com 3 aliados batendo nele, o Guarda Afundado ainda passa boa parte da luta em reação de dano (o Carrasco já
  voltou a usar a fase 2 normalmente); ajustar jogando.
- A planta do andar é fixa: não há variação procedural.
- Os aliados de IA reaparecem atrás do jogador quando ficam presos ou longe; no teste isso aconteceu cerca de 20
  vezes numa corrida, quase sempre logo depois de uma luta.

## Pacote web (`demo_web/`)

| Arquivo | Tamanho |
|---|---|
| `index.html` (página própria: barra de progresso, "Tocar para começar", fetch interceptado, aviso de perda de WebGL) | 0,01 MB |
| `godot.js` | 0,28 MB |
| `godot.audio.worklet.js`, `godot.audio.position.worklet.js` | 0,01 MB |
| `wasm.gz.0.bin` (godot.wasm de 39,5 MB em gzip) | 10,05 MB |
| `pck.gz.0.bin` a `pck.gz.2.bin` (godot.pck de 55,1 MB em gzip, partes de até 14 MB) | 14,00 + 14,00 + 3,59 MB |
| **Total** | **41,9 MB** (v3 combate: 35,9 MB; a expedição acrescentou o módulo da fase, as peças novas e o cache do terreno) |

Os GLBs são lidos em tempo de execução (`GLTFDocument`), por isso todo `.glb.import` precisa ficar com
`importer="keep"`; um GLB novo importado como cena some do pacote web.

Servir como página estática comum (não precisa de cabeçalhos especiais). As partes `.bin` são baixadas, juntadas e
descomprimidas no navegador (DecompressionStream, Safari 16.4+ / Chrome 80+).

## Teste da expedição (v3 expedição)

**Godot nativo, piloto automático (`piloto=1`).** O herói do jogador percorre a rota inteira com a IA de combate:
luta, abre os 5 baús, pisa nas placas, quebra o segredo, vence o Carrasco, pega o Badalo, foge e gira o guincho.
Os aliados de IA jogam normalmente, com o balanceamento atual. Os logs estão em `expedicao_capturas/logs/`.

| Partida | Resultado | Tempo de jogo | Abates | Baús | Observação |
|---|---|---|---|---|---|
| Cavaleiro com aliados (`r3`) | subiu com o Badalo | 4:55 | 32 | 5/5 | ouro 270, 5 relíquias, segredo achado |
| Clérigo sozinho (`r4`) | subiu com o Badalo | 5:27 | 32 | 5/5 | caiu no guincho; a "corda ainda segura" levantou; pegou o Badalo de novo e subiu |
| Maga com aliados (`r7`) | subiu com o Badalo | 4:38 | 33 | 5/5 | — |
| Arqueira, dano x5 e invulnerável, com imagem (`r_pc2`) | subiu | 3:06 | 39 | 5/5 | capturas em `expedicao_capturas/pc2/` e `folha_expedicao.png` |
| Arena com IA (`modo=arena auto=1`) | ondas 1 a 5 | 2:30 | 25 | — | as ondas voltaram a andar (antes travavam depois de 6 Afogados mortos) |

- Nenhum SCRIPT ERROR.
- **Soft-locks:** nenhum. O piloto marca "PRESO" quando fica 8 s sem chegar a um ponto da rota; isso aconteceu 1
  vez em 3 corridas, e foi a rota do piloto passando atrás de um fungo, não um bloqueio do jogo.
- **Tempo:** o piloto vai direto ao objetivo e não explora, por isso a corrida dele fica perto de 5 min. Um
  jogador explorando deve levar de 8 a 12 min; os 10 a 15 min ainda precisam ser confirmados com jogo de verdade.
- **Um travamento do programa:** numa partida com a CPU disputada por 3 processos, o Godot nativo travou
  (segfault) na onda 2 da Poça, com a Maga. O travamento não voltou na repetição com a mesma semente nem com a
  partida começando na Poça (`ir=poca`). Fica anotado para observar.

**Web (Chromium do Playwright, SwiftShader, 0,7 a 2 fps).** Roteiros `web/e_pc.json`, `web/e_ipr.json` e
`web/e_ipl.json`; capturas em `expedicao_capturas/web/` e `folha_web.png`. Nenhum erro no console.

- **PC (1280x720):** carrega, título, escolhe a Maga, EXPEDIÇÃO, descida, Espaço pula, anda, ataca, usa as
  habilidades K/L/U, F8 (tecla de teste: leva o grupo até o baú mais perto), E abre o baú, escolha 1 de 3 com o
  clique, pausa.
- **iPhone em pé (390x844, toque):** escolhe a Arqueira, Aliados desligados (sozinho), EXPEDIÇÃO, um toque pula a
  descida, joystick, Ataque e Habilidade, pausa.
- **iPhone deitado (844x390, toque):** escolhe o Clérigo com aliados, EXPEDIÇÃO, joystick, Ataque e as 3
  habilidades (Bênção e Martelo), pausa.
- No SwiftShader uma tecla precisa ficar apertada por segundos para cair dentro de um quadro, por isso os roteiros
  seguram cada tecla por 3 s. No aparelho isso não acontece.

## Teste automático da v1 e da v2

Servidor local (`python3 -m http.server`) + Chromium do Playwright sem GPU (SwiftShader), roteiro em
`web/teste_web.js`. Capturas em `demo_web_capturas/`.

- v2: capturas `v2_*` (iPhone em pé, iPhone deitado e PC): título, jogar sozinho, jogar com aliados, andar,
  atacar, inimigos atacando, pausa, desligar/ligar aliados e inimigo de treino. Detalhes no fim deste arquivo.
- v1 (anterior): iPhone (390x844, móvel, toque): carrega, mostra a tela de escolha, toque no Cavaleiro, joystick (o herói anda e
  para), três toques em Ataque (golpes `espada1` e `espada2`, nível leve, hit-stop 2), Habilidade, Esquiva, Passar e
  Pausa registrados; a qualidade baixa é escolhida sozinha no iPhone. Sem erros no console.
- PC (1280x720, mouse e teclado): clique na Maga, D anda, J ataca, K Arco Voltaico (círculo rúnico), Espaço, Esc
  abre a pausa. Sem erros no console.
- O console mostra linhas `HUD ...` e `JOGADOR ...` (entrada e golpes do jogador) usadas pelo teste.

## Teste automático da v2 (capturas `demo_web_capturas/v2_*`)

Servidor local + Chromium do Playwright sem GPU (SwiftShader, muito lento: o jogo anda a poucos quadros por
segundo). Roteiros em `web/teste_web.js` (perfis `iphone`, `iphone_l` e `pc`). Nenhum erro de script nos três.

- **iPhone em pé (390x844):** carrega, título, escolhe a Maga, **Jogar sozinho** (só a Maga em campo, contador
  "sozinho"), joystick, ataque, pausa e **Aliados: ligados** (os 3 voltam ao lado dela).
- **iPhone deitado (844x390):** escolhe o Clérigo, **Jogar com aliados**, anda, maçadas, pausa, **Inimigo de
  treino** (o painel mostra último golpe, total e dano em 3 s) e **Aliados: desligados**.
- **PC (1280x720):** Arqueira com aliados, D anda, J/K, Esc pausa, desliga os aliados no clique, Y liga o treino.
- **Inimigos atacando:** no SwiftShader a onda mal começa no tempo do teste, então os ataques foram conferidos no
  executável nativo: partida automática pelas 7 ondas (`-- auto=1`, log `INIMIGO golpe ...` e `MORTE ...`) e as
  capturas `v2_nativo_onda6_inimigos.png` (Guarda, Lanterneiro pulsando fúria, Aranha, nuvem/poça) e
  `v2_nativo_treino.png`.
