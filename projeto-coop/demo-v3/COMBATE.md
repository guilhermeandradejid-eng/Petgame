# Plumbdeep v3 — combate (controle, habilidades, efeitos, juice, Penduricalhos)

Resposta ao teste do usuário: "ataques com o personagem fixo no chão, gameplay travada", "efeitos saindo do ar",
"mais habilidades", "passar a corda não fez sentido". Decisões aplicadas: o **Passar item saiu** (o botão virou
habilidade), controle **fluido estilo Hades**, **3 habilidades por classe** com recarga, **Penduricalhos** (relíquias
de roguelite) que mudam as habilidades e a **resina/Visgo saiu do jogo inteiro: entrou o GELO**.

Arquivos: `combate.gd` (estende `jogo.gd`; é a cena `cena=jogo`, a padrão), `anim_habilidades.gd` (clipes compostos),
`boneco3.gd` (`compor()`), `hud.gd`, `fx/fx.gd` + `fx/fx_gelo.gdshader`, `reliquias/*.gd`, `dados/*.json`.
`jogo.gd` ficou com o mundo, os inimigos, as ondas, o título e a pausa.

## Controles

| Ação | Toque | Teclado | Controle |
|---|---|---|---|
| Andar / correr | joystick (metade esquerda; pouco = anda, mais = corre) | WASD / setas (corre sempre) | analógico esquerdo |
| Ataque (combo) | **Ataque** (botão grande) | J | X |
| Habilidade 1 / 2 / 3 | os 3 botões em arco em volta do Ataque | K / L / U (ou I) | Y / B / RB |
| Esquiva (2 cargas) | **Esquiva** | Espaço | A |
| Baú de relíquia (teste) | — | G | — |
| Escolher carta | toque na carta | 1 / 2 / 3 (Esc pula) | — |
| Trocar classe, aliados, treino, pausa | menu de pausa | 1-4, T, Y, Esc/P | Start |

### Controle fluido (números em quadros de 60 Hz)

- Corrida 4,1 m/s com aceleração 32 m/s² e freio 40 m/s² (chega no máximo em ~0,13 s); joystick parcial anda a 1,7.
- **Durante o combo o herói anda a 42% da corrida e mira**: até o quadro de contato o corpo gira para o alvo da mira
  assistida (cone em volta do input, pesando distância e ângulo); depois do contato o input gira devagar.
- **Cada golpe avança** na direção da mira: 1,5 × o avanço da ficha + 0,22 m se o direcional estiver apertado; os
  corpo a corpo encostam no alvo (até +0,5 m de "magnetismo") e nunca atravessam. O avanço é deslocamento suave do
  corpo (sem root motion preso: o clipe não carrega mais o avanço, então cancelar não dá tranco).
- **Cancelamentos:** básico cancela em esquiva a qualquer quadro (antes e depois do ativo); o próximo golpe do combo
  sai 3 quadros depois do fim do ativo; mover cancela a recuperação 6 quadros depois do ativo. Especiais travam só
  até o fim do ativo; depois cancelam em esquiva, golpe ou movimento. Levar dano: esquiva liberada após 8 quadros.
- **Buffer de entrada de 150 ms (9 quadros)** para ataque, esquiva e habilidades: apertou cedo, sai assim que puder.
- **Esquiva:** 2,8 m em 13 quadros, invulnerável nos 13, 2 cargas (1 carga volta a cada 54 q), rastro em fitas na
  cor do herói, poeira/respingo; sai correndo (o impulso continua). **Esquiva perfeita**: o golpe inimigo chegou até
  8 q depois do início -> "PERFEITA!", câmera lenta de 22 q, anel e som próprios, a carga volta.
- Combo de 3 (4 com o conjunto Fio 3). Cavaleiro: corte, revés, golpe descendente; Arqueira: tiro d'água, tiro
  firme, tiro d'água (as flechas d'água MOLHAM); Maga: faísca, faísca, faísca (o 3º salta para um 2º alvo);
  Clérigo: maçada, revés, esmagamento curto.
- Os golpes corpo a corpo acertam **todos no arco da frente** (o primeiro leva o golpe inteiro, os outros o nível leve).
- A habilidade também **carrega batendo**: cada acerto de básico tira 0,1 s das 3 recargas.

## v4: variações de ataque

Resposta ao teste ("gameplay repetitiva sem variações de ataques"): o Ataque deixa de ser só o combo fixo de 3.
Segurar carrega um golpe próprio de cada classe, atacar saindo da esquiva vira investida (e contra-ataque depois
de uma esquiva perfeita), uma pausa antes do 3º golpe troca o finalizador e o finalizador num alvo indefeso vira
Execução. Tudo continua sendo golpe BÁSICO (sem técnica): carrega as habilidades batendo (0,1 s por acerto), e os
de golpe 3 (finalizadores e carga) valem para as relíquias de finalizador (Agulha de Sincelo, Pavio de Lanterna,
Juramento de Ferro). Código: `combate.gd`, seção "v4: VARIAÇÕES DE ATAQUE" (+ ganchos em `entrada_jogador`,
`executar_buffer`, `atacar`, `acertar_h`, `motor`, `tiro_h`, `hud_dados`, `ia_heroi`), clipes em
`anim_habilidades.gd` (`aplicar_cargas`), efeitos em `fx/fx.gd` (antes de `_fx_prumo`), anel do botão em `hud.gd`.

| Ação | Toque | Teclado | Controle |
|---|---|---|---|
| Combo (igual a antes) | tocar **Ataque** | J | X / Quadrado |
| **Carga** | **segurar** Ataque (o anel dourado em volta do botão enche) | segurar J | segurar X |
| **Golpe de esquiva** | Ataque durante a esquiva ou logo depois | Espaço e J | A e X |
| **Finalizador ritmado** | uma pausa curta antes do 3º toque | idem | idem |

### Carga (segurar o Ataque) — quadros de 60 Hz

- O toque sai na hora como o golpe do combo. Segurando **12 q** (0,2 s; **16 q no toque**, onde o polegar descansa
  no botão entre toques) entra na CARGA, mas só depois do ativo do golpe em curso (o golpe nunca é cortado).
- Carregando: anda a **35%** da corrida e mira pelo direcional (ou pela mira assistida). O botão Ataque ganha um anel
  dourado e o chão em volta dos pés um relógio de 16 traços que enchem no sentido do relógio da tela; motes convergem
  para a arma. Cheia em **40 q** (0,67 s): anel e motes na cor do herói, tique, tranco no corpo, vibração.
- Soltar antes de 30%: nada (volta ao normal). De 30% a cheia o golpe escala (k = 0 em 30%, 1 na cheia).
  **Soltura perfeita**: soltar até **10 q** depois de encher (os traços e o anel ficam brancos e o botão diz
  "SOLTE!") = crítico **x1,5**, "PERFEITA!", câmera lenta curta.
- Segurando 3 s solta sozinho. Esquiva e habilidades cancelam sem golpe; levar 1+ de dano de uma vez (sem
  armadura) quebra a carga ("carga perdida"); a pausa desfaz a carga (não dispara sozinha na volta).

| Classe | Golpe carregado | O que faz | Impacto (parcial / cheia) |
|---|---|---|---|
| Cavaleiro | **Corte Giratório** | gira 360° em 14 q (o yaw do corpo; a lâmina real decide quem é atingido e quando); alcance 1,9 a 2,4 m, dano 2 a 4, empurra para fora; o 1º acerto trava 4-6 q e os seguintes 2 q (o giro não para) | médio 4 q / pesado 6 q |
| Arqueira | **Leque d'Água** | 3 flechas d'água a ±16° (5 na perfeita, só no PC), uma por alvo, 1 a 2 de dano cada; molham | médio 3 / médio 4 |
| Maga | **Globo de Faíscas** | projétil lento (4,5 m/s) até o alvo da mira (sem alvo: 5 m); no caminho dá choque (0,35-0,5) no inimigo mais perto (2,2 m) a cada 10 q; estoura no alvo, numa parede ou num elite: 2 a 3,5 em 1,6 m (2 m na perfeita) com Estalo (Corrente nos molhados) | médio 5 / pesado 8 + câm. lenta |
| Clérigo | **Onda Sísmica** | a maça crava e 3 fissuras correm em linha (1,2 / 2,1 / 3,0 m, uma a cada 6 q; 4 na perfeita); 2+k de dano na 1ª e 1,5+k nas outras, cada inimigo leva só uma; cheia deixa Sal (0,8 m, 4 s) em cada fissura | médio 5 / pesado 7 |

Clipes compostos: `carga` e `carga_anda` (enrola e SEGURA; andando, a cena troca para as pernas em laço sem perder o
tempo do clipe), `solta_giro`, `solta_leque`, `solta_globo`, `solta_onda` e `estocada`. A carga emite
`habilidade_usada(heroi, "carga")`: na expedição ela também quebra a parede rachada do segredo.

### Golpe de esquiva, contra-ataque e execução

- **Golpe de esquiva**: atacar durante a esquiva (o buffer agora segura o ataque e as habilidades até a esquiva
  acabar) ou até **12 q** depois. Cavaleiro e Clérigo avançam até 2 m colando no alvo com o 1º golpe a 1,25x;
  Arqueira: tiro rápido (1,5x); Maga: faísca que salta para um 2º alvo. Dano 2, médio; o combo segue no golpe 2.
- **Contra-ataque**: depois de uma esquiva perfeita (até 45 q), o golpe de esquiva dá **x2**, crítico, pesado,
  "CONTRA!", 12 q de câmera lenta e um anel frio na arrancada.
- **Execução**: o finalizador (3º golpe, 4º com Fio 3, finalizador ritmado, golpe carregado) num alvo **indefeso**
  (atordoado, congelado, preso ou derrubado) dá **x1,75** (x1,3 em elite), vira pesado (quebra a hiper-armadura e
  estilhaça congelado), "EXECUÇÃO!" e 10 q de câmera lenta. Quem apanhou indefeso fica "tonto" mais **20 q** depois
  que o status passa: habilidade que atordoa (Pancada, Flecha-Arpão, Arco Voltaico, Salto do Juízo) + combo de 3
  chega a tempo.
- Os críticos não somam: com o **Olho de Carrasco** (x2) vale o maior dos dois (para a execução, o contra-ataque e
  a soltura perfeita).

### Finalizador ritmado

Uma pausa de **14+ q** (além do mais cedo em que o 3º golpe poderia sair) troca o finalizador; tocando no ritmo
normal o combo é o de sempre.

| Classe | Finalizador | O que faz | Impacto |
|---|---|---|---|
| Cavaleiro | **Estocada** | recolhe a espada e enfia reto com o corpo junto: atravessa todos numa linha de 2,8 m, 3 de dano | pesado, 6 q |
| Arqueira | **Tiro Duplo** | duas flechas seguidas no alvo (a 2ª d'água, 7 q depois), 1,5 cada | médio, 4 q |
| Maga | **Leque Voltaico** | 3 raios juntos para 3 alvos no cone de 8 m, 1,5 cada, com Estalo | médio, 5 q |
| Clérigo | **Badalada** | a maça bate como um sino: anel de 1,8 m em volta, 2,5 de dano, empurra para fora | pesado, 7 q |

### Dicas, IA e testes

- Dicas de primeira vez (faixa do HUD): "Segure o Ataque" depois de 2 combos sem carregar, "Ataque logo depois da
  esquiva" depois de 3 esquivas, "Pause antes do 3º golpe" depois de 6 combos (essas esperam 8 s entre si) e o nome
  de cada golpe novo na 1ª vez (Corte Giratório, Contra-ataque, Execução, Estocada...).
- Aliados de IA carregam de vez em quando (35% das vezes em que atacariam, 5 a 8 s entre cargas): Cavaleiro com 2+
  inimigos a 2,3 m ou o alvo a 1,6 m, Clérigo com o alvo a 3,2 m, Arqueira a 3-10 m, Maga a 2,5-7 m; soltam depois
  de 28-50 q (log `IA carga <classe>`; na Arena com `auto=1` foram ~10 cargas em 40 s).
- Roteiro de teste: `atk_segura` / `atk_solta` (aperta e segura / solta o Ataque), `carga=N` (segura N quadros),
  `esq_perfeita` (simula um golpe dentro da janela da esquiva perfeita) e `fx_est` (uso e pico dos pools). Log:
  `JOGADOR carga inicia|cheia|solta nivel=parcial|cheia|perfeita`, `golpe giro|leque|globo|onda`, `giro acerta`,
  `fissura N`, `golpe de esquiva [CONTRA]`, `CONTRA!|EXECUÇÃO! em X`, `finalizador ritmado`, `DICA id`.
- Efeitos (`fx/fx.gd`): `_fx_carga` (relógio no chão, anel, motes na arma), `_fx_giro` (meia-lua de aço que segue a
  lâmina e um fio no alcance), `_fx_leque` (borrifo d'água em leque na soltura), `_fx_globo` (esfera crepitante e
  explosão), `_fx_fissura` (racha em brasa, espinhos de rocha, pedras), `_fx_arranque` (riscos de velocidade do golpe
  de esquiva), `_fx_estocada` (lança de luz na linha) e `_fx_badalada` (ondas douradas no chão e no ar). Custo: só
  partículas e fitas dos pools e luzes pintadas (pico medido nos testes: ~75 partículas sólidas e ~80 aditivas, de
  2048/1024); marcas de chão transitórias (1 chamada cada, ~1 s): até 3-4 rachas da Onda Sísmica, 1 choque no estouro
  do Globo e na Badalada; o Leque soma 2-4 flechas (malhas) por ~1 s. Nenhum material ou malha criado por quadro.

## Habilidades (dano em "golpes": golpe leve = 1; vida de Afogado = 8)

| Classe | Tecla | Habilidade | Recarga | O que faz | Impacto (nível, hit-stop, tremor, câm. lenta) |
|---|---|---|---|---|---|
| Cavaleiro | K | **Pancada de Escudo** (APARAR) | 2,5 s | avança até encostar, 3 de dano no arco de 1,7 m, atordoa 1 s, empurra 1,1 m. **Aparar**: golpe corpo a corpo de frente que chega nos 12 primeiros quadros = sem dano, atacante atordoado 80 q (elite/chefe 45 q), a pancada sai x1,5 e crítica e devolve meia recarga | pesado, 10, 0,62, 12 (aparar: 8, 0,4, 14) |
| Cavaleiro | L | **Investida** | 5 s | arranca 4,2 m atravessando; cada inimigo leva 2, é jogado para o lado e atordoado; armadura durante | médio, 4, 0,26, — |
| Cavaleiro | U | **Grito de Guerra** | 10 s | provoca os inimigos a 6 m por 4 s (o alvo vira o Cavaleiro), empurra quem está colado, ARMADURA 4 s (dano pela metade, sem recuo) | médio, 6, 0,45, — |
| Arqueira | K | **Flecha-Arpão** (id `tiro_carregado`) | 3 s | atravessa a fila (até 3 + Perfurar), 3 de dano em cada e empurra 1,4 m na linha. Contra parede, coluna, obstáculo ou beira: **PREGADO** (atordoa 90 q, elite 50 q, +1). Contra outro inimigo: os dois levam 1 e ficam atordoados 40 q | pesado, 8, 0,55, 12 (pregado: 7, 0,5, 8) |
| Arqueira | L | **Flecha de Gelo** | 5 s | mira inimigos E aliados. Inimigo: Gelo (molhado/na água -> CONGELA 2 s; seco -> gelado/lento, a 2ª congela). Aliado: **CASCA DE GELO** 3 s (absorve 4, imune ao raio da Corrente) | médio, 4, 0,2, — |
| Arqueira | U | **Salto e Chuva** | 7 s | pula 2,6 m para trás invulnerável e atira para o alto; 7 flechas caem em 1,8 m em volta do alvo (1 de dano cada) | leve por flecha |
| Maga | K | **Arco Voltaico** | 5 s | seco: 2 de dano em 2,6 m. Na poça: **a Corrente** em 4,4 m (molha, atordoa 50 q); aliados na água sem Casca levam 1; gelo no chão estilhaça | pesado, 10, 0,7, 16 |
| Maga | L | **Corrente em Cadeia** | 4 s | o raio salta até 4 vezes (3,5 m), 2 de dano caindo 20% por salto; molhado -> Corrente, **congelado -> Estilhaço** | médio, 4, 0,28, — |
| Maga | U | **Lampejo** | 3,3 s | teleporte de 3,6 m para o direcional (invulnerável); deixa uma faísca que estoura em 0,6 s (2 de dano em 1,4 m, Estalo) | médio, 5, 0,3, — |
| Clérigo | K | **Salto do Juízo** (id `esmagamento`) | 4 s | salta até 4,5 m no alvo (ou no direcional; 2,4 m parado), invulnerável no ar; no pouso 4 no centro (1,1 m) e 3 até 2 m, atordoa 1 s, **PUXA** quem está a 3 m 0,7 m para o centro, consagra o chão (Sal), estilhaça congelado | pesado, 9, 0,7, 12 |
| Clérigo | L | **Santuário** (id `bencao`) | 9 s | cura 2 a 2,8 m e levanta caídos; o círculo fica **5 s**: aliados dentro regeneram 0,5 a cada 0,5 s e tomam **30% menos** dano; inimigos dentro andam a **60%**; só empurra quem está colado (1,2 m) | médio, 4, 0,3, — |
| Clérigo | U | **Martelo Sagrado** | 9 s | um martelo de luz cai do céu 1 s depois no alvo (até 7,5 m): 5 de dano em 1,8 m, atordoa 70 q; o Clérigo só trava a invocação | pesado, 12, 0,8, 16 |

Clipes próprios (compostos no rig por `anim_habilidades.gd`, folha em `combate_capturas/poses_habilidades.png`):
`esquiva` (todos), `investida`, `grito`, `tiro_gelo`, `salto_tras`, `cadeia`, `lampejo`, `esmagamento`, `invocar`;
v4: `arpao`, `salto_juizo`, `santuario`. Pancada e Arco Voltaico usam os clipes de origem.

Aliados de IA usam as mesmas habilidades por situação (Cavaleiro grita com 3+ inimigos perto e APARA telegrafias de
frente; Arqueira põe Casca de Gelo na Maga que está na água e usa o Arpão com parede atrás do alvo ou 2+ na linha; Maga
solta a Corrente na poça; Clérigo leva o Santuário até quem está ferido e salta no meio de grupos de 2+) com recarga 1,6x.

## v4: habilidades redesenhadas

Resposta ao teste ("habilidades muito parecidas"): Pancada e Esmagamento eram dois melee em área que atordoam; Bênção e
Grito, duas explosões centradas que empurram; o Tiro Carregado, uma flecha comum maior. Cada uma ganhou um PAPEL (os ids
ficam iguais: relíquias, HUD e roteiros continuam valendo). Números em `combate.gd`, bloco "v4: HABILIDADES REDESENHADAS".

| Habilidade | Papel | Mecânica (quadros de 60 Hz) | Leitura (silhueta / cor) |
|---|---|---|---|
| **Pancada = APARAR** | defesa no tempo certo | `APARAR_Q` 12: golpe corpo a corpo de frente (atacante a até 3,4 m na frente, golpe vindo da frente) que chega nos 12 primeiros quadros não dá dano (vale contra elite); o atacante fica atordoado 80 q (elite/chefe 45 q; nunca no urro do Carrasco) num atordoamento FORÇADO (ignora a hiper-armadura; outro golpe no meio não encurta); a Pancada sai x1,5 e crítica e acerta o aparado mesmo um pouco fora do arco; meia recarga de volta. Projéteis e áreas no chão (piche, teia, nuvem, puxão) não são aparáveis. O botão K pisca em aço com "APARE!" quando um golpe de frente vai chegar em até 18 q (e a Pancada já vira para quem vai bater) | Pancada inteira em AÇO FRIO azulado; o aparar é uma cruz de luz fria, estrela, 2 anéis no plano do escudo e faíscas azuis |
| **Esmagamento = SALTO DO JUÍZO** | mobilidade + juntar | salta até 4,5 m (`JUIZO_MAX`) no alvo (pousa 0,75 m antes dele) ou no direcional (2,4 m parado); voo de 24 q invulnerável; trilha com `limitar()` a cada quadro e ponto de pouso andável (nunca cai no abismo; na ponte para na beira); o corpo sobe pela `cena_raiz` em parábola (0,45 + 0,14 x distância m). Pouso: 4 / 3 de dano, puxa 0,7 m para o centro (a Pancada empurra; o Salto junta), Sal de 1,6 m por 6 s | mira dourada de pouso que se fecha no ar, arco dourado do salto, CRATERA com rachas em brasa que esfriam, 9 pedras que levitam, pairam com aura e caem quicando, riscos rasteiros dos puxados para o centro; sem a estrela do 3º golpe |
| **Bênção = SANTUÁRIO** | zona de defesa | cura 2 e levanta caídos; o círculo de 2,8 m fica 300 q; status `santuario` (reliquias/status.gd) renovado a cada 0,3 s em quem está dentro: aliado -30% de dano (antes da casca/escudo) e regenera 0,5 a cada 30 q; inimigo anda a 60%. Empurra (1 de dano, atordoa 40 q) só quem está a 1,2 m. Não pinta Sal (o Salto pinta) | disco branco-quente com folhas verdes girando, MURETA de luz baixa em volta (3 degraus) com 8 pilares; feixes que sobem de dentro; anel verde nos pés de quem está dentro; nada do círculo de glifos dourado |
| **Tiro Carregado = FLECHA-ARPÃO** | controle de posição | sai na direção do alvo; voa a 0,5 m/q até a primeira parede/coluna/beira na linha (`limitar`) ou 11 m; acerta até 3 + `perfura_extra` na linha (0,55 m de cada lado; elite +0,25); empurra cada um 1,4 m (x kb do tipo, mín. 0,5) passo a passo: bateu na parede/coluna/beira = PREGADO (90 q, elite 50 q, +1); bateu em outro inimigo (fora do arpão) = os dois levam 1 e 40 q | arpão 3D grosso (1,27 m) de ponta larga com farpas e CORDA de fios torcidos até a mão; túnel de vento (3 anéis) e espirais; crava na parede tremendo, com lascas; pregado: estrela fria, anel de pó na parede, o alvo achata contra ela |

Custo: Santuário +2 chamadas por 5 s (disco e mureta, ~400 + 192 triângulos); Salto +1 marca no voo e +1 na cratera
(~2,4 s); Arpão +1 malha (~190 triângulos) por ~2,7 s; aparar só partículas e fitas dos pools. Nenhum material ou malha
criado por quadro (a malha do arpão é estática e cacheada; as grades de chão nascem uma vez por evento).
Aliados de IA: o aparar acerta 70% das vezes; dano, empurrões e atordoamentos x0,5 / x0,6 como o resto.

## Gelo no lugar da resina (reações)

| Matéria + estado | Reação | Efeito na demo (escala x0,1 do design) |
|---|---|---|
| Gelo em aliado | **Casca de Gelo** | 3 s; absorve 4 de dano; anula Estalo (Corrente/Estática): "Isolado!", a casca acende e racha |
| Gelo + molhado / na água | **Congelar** | 2 s parado (chefe/elite 40%); na água a poça congela 2 m por 6 s (inimigos presos e escorregam) |
| Gelo + gelado (2ª camada) | Congelar | (sem água a 1ª flecha deixa "gelado": lento 50%) |
| Gelo + queimando | **Vapor** | nuvem de 2 m por 5 s: inimigos dentro param de atacar e escaldam 0,6/s |
| Gelo + esporado / sal / fundo | Geada Fúngica / Salmoura / Gelo Negro | lentidão em 3 m / gelo que prende em 1,5 m / puxa todos 2 m (ruim) |
| Estalo + congelado (ou golpe pesado) | **Estilhaço** | 4,5 de dano, lascas em 2 m (1,5 e gelado) |
| Estalo + molhado / na água | **Corrente** | 1,5 de dano, atordoa, salta para molhados a 2,5 m |
| Brasa + molhado, Água + queimando | apaga | sopro de vapor |

Efeitos do gelo: `_fx_gelo` (flecha + casca no aliado), `_fx_congela` (bloco de gelo no inimigo), `_fx_estilhaco`,
`_fx_gelo_chao` (poça congelada), `_fx_vapor`; shader `fx/fx_gelo.gdshader` (casca facetada azul-gelo, fissuras,
brilhos, acende ao absorver o raio, derrete por erosão); círculo `assets/tex/circ_gelo.png` (floco de neve,
`../tools/circulos_gelo.py`). Sons novos em `audio/godot/eventos.json`: `gelo_flecha`, `gelo_casca`,
`gelo_congela`, `gelo_estilhaco`, `gelo_absorve`, `gelo_chao`, `vapor`, `investida`, `grito`, `chuva_lancar`,
`chuva_cai`, `lampejo`, `faisca_estouro`, `cadeia`, `martelo_carga`, `martelo_impacto`, `esquiva_perfeita`,
`recarga_pronta`, `reliquia_ganho`, `reliquia_tilintar` (todos montados com a biblioteca existente). Saíram:
`ambar_visgo`, o grupo `resina_visgo`, `fx_visgo`, `fx_frasco`, `circ_resina`.

## Efeitos ancorados

- Corpo a corpo: o ponto de contato é o ponto da LÂMINA / cabeça da maça / escudo mais perto do eixo do alvo,
  lido do osso no quadro do contato; se a arma ficou longe (>0,6 m), o impacto vai para a superfície do corpo
  do alvo (peito, do lado de quem bate). `ancora=1` imprime `ANCORA ...` com a distância.
- Golpe no vazio: sem estrela/faísca no ar; os efeitos de chão (rachas, poeira) nascem embaixo da arma, no chão.
- Os efeitos que dependem da posição do herói seguem o corpo até o contato (`segue`), porque agora ele anda no
  golpe. Flechas saem do osso do arco (atualizado durante a puxada); raios saem do cristal do cajado.
- Marcas e áreas usam a altura do chão no ponto (h); a Corrente nasce sob o cajado no quadro do contato.

## Juice

Hit-stop por peso (1-12 q), tremor direcional por trauma², flash, achatamento e reação aditiva no alvo,
knockback com fricção (ease-out; no gelo 1,7x), poeira/faíscas no ponto, números estilizados (pulam, derivam,
crítico maior e tremido com "!", cor da matéria, faixa nas reações), câmera que segue com antecipação do input
(1,1 m) e da velocidade, vibração (controle; `navigator.vibrate` na web Android — o Safari do iPhone não vibra),
esquiva perfeita (câmera lenta, anel, som) e recarga pronta (o botão pulsa com um anel e um tique).

## Penduricalhos (relíquias)

Design completo: `../reliquias_design.md`. Implementado:

- **43 Penduricalhos** em `dados/penduricalhos/<id>.json` (os **30 do design**, 3 Amaldiçoadas do Altar, 6 do pedido
  anterior que mudam habilidades: Rastro de Geada na Investida, Pena Saltitante (ricochete), Faísca no Calcanhar,
  Olho de Carrasco (crítico em congelado/preso/atordoado), Manto de Vigia (o Santuário dá escudo), Pedra de Raio (golpe
  leve eletriza) e 4 **Lapidações** (upgrades de habilidade: Carga Dupla, Pavio Curto, Colheita, Alcance)),
  `_indice.json`, `conjuntos.json` (12 conjuntos de 2 e 3 peças) e `sorteio.json`. Gerados por
  `../tools/gerar_penduricalhos.py` (edite lá e rode `python3 tools/gerar_penduricalhos.py demo`).
- Raridades Chumbo / Cobre / Prata / Ouro-de-Goela / Amaldiçoada; pilha 3/3/2/1/1 no mesmo espaço; 4 espaços.
- Ícone pintado por código (`hud.icone_reliquia`): cor da matéria, recorte do estilo (lâmina, divisa, estrela,
  anel, peso), símbolo do papel (gota, elo, foice), moldura da raridade (Ouro respira; Amaldiçoada preta com fio
  vermelho), argolas das pilhas, contorno dourado na Metade ligada, "PREÇO" enquanto a maldição vale. O cinto do
  herói fica embaixo no meio do HUD com os conjuntos acesos ("Gelo 2/3"); o ícone pisca e tilinta quando dispara.
- Escolha 1 de 3: cartas penduradas que balançam, nome, raridade, matéria/estilo/papel, texto, **fio dourado** e
  "+1 -> Gelo 2/3" quando completa um conjunto, "PREÇO" em vermelho. Solo: o jogo para enquanto escolhe. Com o
  cinto cheio, a carta nova avisa "cinto cheio: troca por X" e, escolhida, desata o Penduricalho mais antigo (que
  não seja amaldiçoado).

### Autoloads e nós

| Peça | Arquivo | API |
|---|---|---|
| BancoPenduricalhos | `reliquias/banco.gd` | `get_def(id)`, `ids()`, valida o esquema na carga (assert em depuração) |
| Sorteio (host) | `reliquias/sorteio.gd` | `iniciar_corrida(semente, herois)`, `rolar_escolha(heroi, fonte) -> Array[StringName]`, `registrar(id)`, `banir(id)`, `andar` |
| BarramentoCombate | `reliquias/barramento.gd` | `emitir(gancho, ctx)`, sinais `gancho`, `disparou`; `executor` = a cena |
| Quimica | `reliquias/quimica.gd` | `aplicar(materia, alvo, fonte, forca)`, `disparar(reacao, ctx)`, `pintar_celula()`, `celula_em()`, `veio`; sinal `reacao_disparada` |
| Cinto (Node "Cinto" no herói) | `reliquias/cinto.gd` | `conceder(id, origem) -> bool`, `remover`, `desatar(id, para)`, `pilhas`, `tem`, `espacos_livres`, `nivel_conjunto`, `valor_empilhado`, `stat`; sinais `penduricalho_ganho`, `penduricalho_perdido`, `conjunto_mudou` |
| Status (Node "Status" em heróis e inimigos) | `reliquias/status.gd` | `aplicar(id, fonte, duracao, forca, pilhas)`, `remover`, `tem`, `estender`, `absorver(materia, qtd) -> sobra` |

Ganchos: `pre_hit` (muda o ctx), `on_hit`, `on_kill`, `on_dodge` (perfeita, celula), `on_skill`, `on_skill_acertou`,
`on_reaction`, `on_status_aplicado`, `on_status_absorveu`, `on_aliado_ferido`, `on_reviver`, `on_fase_respiracao`,
`on_carga_mudou`. Ordem: mod -> gatilho -> colheita (empate: chegada no cinto). Anti-laço: profundidade +1 por
efeito em cadeia, corte acima de 3, recarga interna de 0,5 s nos que disparam reação.
Empilhamento: porcentagem linear; chance com teto de 60%; duração decrescente (1 / 0,7 / 0,5); recarga interna −20%
por cópia; "transforma" ganha área/força na cópia 2.

Rede: `conceder`/`remover` só rodam na autoridade (servidor ou offline); o cliente chama `pedir_conceder.rpc_id(1)`
/ `pedir_desatar`; o cinto é replicado como `{id: pilhas}` em `estado_rede` (`Cinto.criar_sincronizador()` cria o
MultiplayerSynchronizer); RNG com semente por corrida e por herói (`Sorteio`); Metades checadas a cada 0,25 s
(solo: ligam com 50%). Co-op: baú individual, escolha simultânea, passar de graça no mesmo andar (depois perde 1
cópia: `desatar`), baús de relíquia por andar = 3 + jogadores, Amaldiçoada "PREÇO, grupo" pede o aceite de todos
(a fase mostra o aceite; o dado está em `maldicao.escopo`).

### Testes automáticos

`godot --headless --path demo -s res://reliquias/testes.gd` -> 34 verificações (limite de pilha, valor_empilhado
nos 4 modos, laço Estilhaço -> Corrente -> Congelar parando na profundidade 3, quebra de maldição, sorteio com semente
fixa e garantia de Prata, Casca de Gelo, desatar). Saída em `../combate_capturas/testes_reliquias.txt`.

## API para a fase (o mapa da expedição)

```gdscript
# a cena de jogo é combate.gd (estende jogo.gd). A fase pode estender combate.gd ou chamá-lo:
combate.abrir_bau(heroi = null, fonte = "bau")      # "bau" | "chefe" (Prata garantida) | "altar" | "explorador" | "penhorista"
combate.conceder_penduricalho(heroi, &"agulha_sincelo", &"bau") -> bool
combate.fase_respiracao("prende")                  # "inspira" | "prende" | "expira"
combate.carga_mudou(heroi, kg_antes, kg_depois, {"despachou_kg": 40})
combate.pintar_celula("agua", ponto, raio, segundos, fonte)
Sorteio.andar = 2                                   # pesos de raridade do andar
Quimica.veio = "degelo"                             # Veio do andar
# sinais: penduricalho_escolhido(heroi, id), habilidade_usada(heroi, id), reacao_ocorreu(nome, ctx)
# o mapa entra sobrescrevendo h(x, z) (altura do chão), na_agua(p) e limitar(p) (limites andáveis)
```

## Teste automático com entrada simulada

`-- jogar=1 heroi=N sozinho=1 roteiro=<arquivo> fotos=<pasta> ancora=1 reliquias=id,id` roda um roteiro
"quadro: ação" (`mov=x,y`, `solta`, `atk`, `esq`, `h0`..`h2`, `bau`, `carta=N`, `rel=id`, `perto=m`, `treino`,
`foto=nome`, `fim`; `tp=x,z,yaw` agora também gira o herói). v4: `apara` (aperta a Pancada quando o próximo golpe de frente
estiver a 8 q), `fev=evento:atraso:nome` (foto N quadros reais depois de `aviso`, `aparou`, `salto`, `juizo`,
`santuario`, `arpao`, `pregou` ou `bateu`). Roteiros e capturas em `../combate_capturas/`:

| Pasta | O que mostra |
|---|---|
| `t_cav/`, `t_cav2/` | combo andando, cancelamento em esquiva, Pancada, Investida, Grito; onda com aliados (Corrente, Casca de Gelo da IA) |
| `t_arq/`, `t_gel/` | flechas d'água, Flecha de Gelo congelando, Tiro Carregado estilhaçando, Salto e Chuva, rastro da esquiva |
| `t_mag/`, `t_mc/` | faíscas, Cadeia, Lampejo e a faísca que estoura; a Corrente na poça com a Maga isolada pela Casca de Gelo |
| `t_cle/` | combo, Esmagamento, Bênção, Martelo Sagrado (telegrafia, queda, impacto) |
| `t_coop/` | escolha 1 de 3, cinto, onda com os 4 heróis e habilidades da IA |
| `hud_pc/`, `hud_retrato/` | HUD no PC (1280x720) e no celular em pé (botões, cinto, cartas) |
| `poses_habilidades.png` | os clipes compostos das habilidades (6 instantes cada) |
| `testes_reliquias.txt` | saída dos testes automáticos dos Penduricalhos |

Cada pasta tem `log.txt` (linhas `JOGADOR`, `ANCORA`, `ROTEIRO`) e `folha.png` (as capturas lado a lado).

## v4: inimigos (repertório novo, telegrafia com forma, afixos de elite, diretor de ataques)

Pedido: "gameplay repetitiva sem variações de ataques". Cada tipo ganhou golpes ou sequências novas com os clipes que
já existiam: em `GOLPES` (jogo.gd) a chave é o nome do golpe e `clip` é o clipe tocado (padrão: a própria chave), então
um golpe novo reaproveita animação sem quebrar as chaves antigas (`ataque`/`ataque2`/`ataque3`, que relíquias e log usam).

| Inimigo | Golpe novo | Como funciona | Como desviar |
|---|---|---|---|
| Afogado | **Bote** (`bote`) | de 2 a 3,6 m: carga (faixa no chão), corre 2,4 m em linha e termina num tapa. Da Ruína em diante, os Afogados a até 4 m **seguem o bote com 8-16 q de atraso** (bando) | sair de lado da faixa; o escudo do Cavaleiro para a corrida |
| Aranha | **Salto** (`salto`) | de 2,6 a 5,5 m: pula (arco de 0,9 m) e cai na marca do alvo (raio 0,9) | a marca segue o alvo até 70% da carga e depois trava: saia dela |
| Guarda | **Investida de escudo** (`investida`) | carga de 4,5 m em linha. Se não acertar ninguém (ou se o herói atravessar com a esquiva), fica **cansado 60 q** de costas | esquivar de lado e bater pelas costas (x1,5 de elite) |
| Guarda | **Varrida -> Pancada** | a varrida (arco) encadeia na pancada com carga curta de 18 q (50%, Ruína em diante); a varrida também sai contra um herói só | depois da varrida, sair da frente |
| Cultista | **Rajada** (`rajada`) | 3 piches em cerco: no alvo e a 1,3 m de cada lado (corta a fuga lateral) | correr para a frente ou para trás, não para o lado |
| Brotado | **Chuva de esporos** (`chuva`) | de 2 a 5 m: 4 bolas em arco caem a até 2,2 m do alvo; cada uma vira uma nuvem pequena (R 0,85, 150 q, 0,5/s; o 1º dano sai 20 q depois) | as marcas verdes ficam no chão durante o voo |
| Carrasco | **Decapitação dupla** (`decap2`, fase 2) | depois da decapitação vem outra (2 de dano), com nova mira e mais alcance (2,8 m) | a segunda faixa aparece com carga de 28 q |
| Carrasco | **Onda de choque** (salto, fase 2) | o pouso solta um anel que cresce de 1,2 a 4,5 m (0,09 m/q, 1 de dano) | atravessar o anel com a esquiva (i-frames); quem tomou o salto não toma a onda |
| Carrasco | **Giro -> Salto** (fase 2) | se o alvo fugir para 2,6-6 m depois do giro, o salto sai com carga de 26 q (40%) | não fugir em linha reta logo depois do giro |

- **Investida e salto andam a cada quadro com `limitar()`** (`investida_inimigo`, `pulo_inimigo`): deslizam na beira e
  param na parede ou na coluna; nunca jogam o inimigo no abismo. O arco vertical do salto fica em `surge_y`. A marca do
  salto já nasce dentro do alcance do pulo (`salto_min`..`salto_max`): fugir para além dele é desviar.
- **Sequências**: campos `seq`, `seq_p`, `seq_tele`, `seq_fase`, `seq_min`, `seq_dist`. A sequência é sorteada no
  começo do golpe e sai logo depois do trecho ativo (sem a recuperação inteira) se o alvo estiver na faixa de distância.
- **Dificuldade (`min`)**: 1 Mata, 2 Ruína, 3 Poça, 4 Ninho e subida (na Arena, metade da onda). Bote e Salto já
  aparecem na Mata, mas com recarga x1,4 e sem bando; Rajada, Chuva, Investida e a sequência do Guarda só da Ruína em
  diante. Os golpes novos têm recargas longas (340-740 q) e a primeira vez sai 90-240 q depois de surgir.

### Telegrafia com a forma real (fx/fx_chao.gdshader, desenho 6)

A marca no chão agora tem a forma do golpe: **cone e arco em setor** a partir do corpo (uniform `setor` = cosseno do
meio ângulo, `setor_dir`), com as bordas retas desenhadas; **linha e investida em faixa** (uniform novo `larg` > 0 =
meia largura em UV, ao longo de `setor_dir`) que cresce do começo para a ponta; **vários projéteis, várias marcas** (uma
por mira; a marca de pouso do piche e do esporo fica no chão durante o voo); **onda de choque em anel** (`larg` < 0) com
o alcance máximo marcado. O disco continua sendo o padrão (pulso, reviver e estouro não mudaram). Chave das marcas:
`300000 + inimigo*32 + golpe*4 + marca` (cada nó tem raio fixo: a grade da marca é criada no 1º uso); voo
`440000`/`440100`, onda `430000`.

### Afixos de elite (inimigos comuns)

| Afixo | Contorno | Efeito |
|---|---|---|
| Blindado | dourado, mais grosso, corpo 1,12x | vida x1,6; só golpe pesado (carga cheia, Execução, aparar) o interrompe, também andando |
| Veloz | ciano | anda x1,35, carga x1,25 mais rápida, recarga x0,7 |
| Explosivo | magenta | ao morrer: pavio de 0,9 s (anel no chão, o corpo pisca) e estouro de 2 em 1,6 m que fere heróis **e** inimigos (empurre-o para o grupo) |

Chance pela área: Mata 0%, Ruína 12%, Poça 18%, Ninho e subida 25%; na Arena, da onda 4 em diante (12% + 3% por onda,
até 25%). No máximo 1 afixado vivo no iPhone (qualidade baixa) e 2 no PC; nunca em elite (Guarda, Carrasco) nem no
treino; o Brotado não sai Explosivo (já estoura). O nome aparece ao surgir e a primeira vez de cada afixo mostra a dica.
Custo zero de desenho: o contorno já é um passe do material, só mudam `cor` e `px`. `recolher()` limpa o afixo (o
conjunto de inimigos é reaproveitado).

### Diretor de ataques

`pode()` conta na hora os outros inimigos comuns (não elite) em carga ou ataque contra o **mesmo herói**: corpo a corpo
no máximo 2 no iPhone e 3 no PC; à distância (piche, teia, chuva, nuvem, puxa) 1 por herói. Elites e chefe ficam de
fora; quem segue o bando do bote também passa pelo diretor. Quem fica sem vez **ronda** num anel em volta do alvo
(`rondar()`), indo e voltando de lado, em vez de ficar parado encostado.

### Testes

- `afixo=blindado|veloz|explosivo` força o afixo em todo inimigo comum que surgir (respeita o limite; `afixo=0` desliga).
- `diretor=1`: confere o diretor a cada quadro (`DIRETOR max corpo N dist N`; `DIRETOR EXCEDEU` se passar do limite) e
  mede o dano recebido pelos heróis (`DANO q... total ... quedas ...` a cada 10 s).
- `semente_ia=N`: sorteios repetíveis (a corrida sem render e a captura saem iguais no começo).
- `fotos_golpes=N` (com `fotos=<pasta>`): foto das N primeiras cargas (`<tipo>_<golpe>_tN`) e golpes (`..._gN`) de cada
  golpe, da onda de choque e do pavio do Explosivo.
- Log: `INIMIGO golpe <tipo> <golpe> acertou|errou|lancou N q<quadro>`, `INIMIGO encadeia`, `INIMIGO bando`,
  `INIMIGO cansado`, `AFIXO <tipo> <afixo>`, `ESTOURO <tipo>`. Golpes por tipo:
  `grep "INIMIGO golpe" log | awk '{print $3,$4}' | sort | uniq -c`.
