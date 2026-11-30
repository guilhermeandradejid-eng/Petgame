# Plumbdeep — ideias para as próximas rodadas

O que entrou na v4 está no LEIAME.md, em "Novidades desta versão (v4)". Abaixo estão as ideias que surgiram no
diagnóstico e na implementação e ficaram de fora, separadas por tema e com a ordem sugerida. **Esforço** é a ordem de
grandeza do trabalho (P = horas, M = um dia, G = vários dias).

## As 6 que eu faria primeiro

| # | Ideia | Por quê | Esforço |
|---|---|---|---|
| 1 | **Padrões de encontro**: pinça (metade surge atrás), emboscada (inimigos escondidos que surgem quando o grupo passa), escolta (Guarda + 2 Cultistas atrás dele), enxame (6 Afogados com bote em bando) | os golpes novos dos inimigos rendem muito mais quando a composição da luta também varia; hoje os encontros são fixos | M |
| 2 | **Armadilhas do cenário acionadas por golpe**: fungos que soltam esporos quando atingidos, colunas da Ruína que caem em linha com golpe pesado, poça de piche que pega fogo | liga o cenário novo ao combate, como as urnas e as estalactites já fazem; o Arpão e o Salto do Juízo viram ferramentas de posicionamento | M |
| 3 | **Barra de fúria / ultimate por classe**, cheia com acertos, aparar e esquiva perfeita: Muralha (Cavaleiro, escudo que reflete projéteis), Tempestade de flechas em linha, Tempestade (Corrente em toda a área molhada), Ressurreição em área | dá um objetivo ao jogo limpo (aparar, perfeita, execução) e um pico de poder por luta | G |
| 4 | **Golpe em dupla (co-op)**: dois heróis acertam o mesmo alvo atordoado em até 0,4 s e sai "GOLPE EM DUPLA" (dano extra e câmera lenta); usa o `ultimo_acerto` que já existe | o jogo é co-op e quase nada recompensa jogar junto; Aparar, Arpão e Salto já criam atordoados para isso | P |
| 5 | **Penduricalhos para as mecânicas novas**: carga 30% mais rápida, carga cheia aplica a matéria do conjunto, perfeita recarrega a habilidade 1, aparar solta Sal, Execução cura 0,5, Arpão que puxa em vez de empurrar | as 43 relíquias ainda não conversam com carga, aparar, execução e arpão | M |
| 6 | **Variação procedural da planta**: os geradores novos (piso, colunata, ninho, composição, troncos) com uma semente por corrida | cada descida fica diferente sem arte nova; a planta de `fase/dados.gd` não muda | M |

## Combate do jogador

- Habilidades seguráveis: segurar K/L/U para mirar (linha ou área no chão, com as telegrafias de forma real) e soltar
  para lançar; no toque, segurar o botão da habilidade.
- Lançar e malabarismo: golpe de baixo para cima (Clérigo, carga cheia + direcional para trás) que joga o inimigo para o
  alto; golpes leves o mantêm no ar.
- Arremesso: o Cavaleiro agarra um inimigo atordoado (aparado ou pregado) e o arremessa 4 m. Ao bater, dá dano em área e
  pode fazer o Explosivo estourar onde você quer.
- Golpe pelas costas para todos (x1,25; hoje só os elites têm x1,5), recompensando a esquiva e o golpe de esquiva.
- Contador de estilo (sequência sem levar dano e variedade de golpes), com ranque de D a S que dá ouro no fim do encontro.
- Reações mais variadas dos inimigos: tropeço/queda depois de carga cheia ou do Arpão.
- Habilidades carregáveis: a mira da Chuva cresce e ganha mais flechas; o selo do Martelo aumenta; o Grito segurado vira
  rugido em cone.

## Inimigos e encontros

- Lanterneiro "Chamado": ergue 1 Afogado do chão perto dele a cada 15 s se houver menos de 2.
- Mutadores por área (Ruína: elites blindados; Poça: todos molhados).
- Telegrafia 3D do Carrasco: um machado-fantasma desenha o arco do giro antes do golpe.
- Os aliados de IA desviarem de anéis, piches e da onda de choque (hoje não desviam).

## Cenário

- O ninho desaba de verdade quando o Badalo sai do berço (parte dos galhos cai no abismo com os escombros).
- Abismo com profundidade: plataformas com fungos e cristais nos paredões abaixo da ponte, restos de uma ponte antiga
  pendurada e pó caindo das bordas.
- Ondas na água onde heróis e Afogados pisam; respingos na entrada dos "surge".
- Marcas persistentes: pegadas no pó da Ruína, piche que seca, queimaduras e geada dos efeitos (decalques num pool fixo
  que somem em 20-30 s).
- Estandartes rasgados da guilda e do Carrasco; estátua tombada de Thessimor (o elmo do Guarda escalado e meio
  enterrado); lanternas penduradas nas arquitraves; moedas em volta dos baús raros.
- Grama: flores em cachos nos gramados; vagalumes que sobem quando alguém passa; inimigos também pisam a grama (o giro do
  Carrasco abre uma clareira); gelo e raio na grama (pontas brancas com a Flecha de Gelo, pontas azuis com a Corrente);
  grama bioluminescente perto das colônias; grama de fresta no rejunte da Ruína; paletas de secura por andar.
- Desempenho: grade espacial para os obstáculos (a lista linear cresceu ~50 círculos) e cache das malhas da Ruína e do
  ninho se a montagem pesar no iPhone.

## Efeitos

- Combos visuais entre heróis: Grito + Chuva = "Muralha de Flechas"; Martelo sobre congelado = "Estilhaço Sagrado";
  Investida atravessando o Vapor espalha a nuvem; Cadeia saltando por quem está na Casca de Gelo vira "Prisma".
- Lapidações e Penduricalhos mudando a assinatura, não só os números (Pavio Curto deixa a faísca vermelha; Rastro de
  Geada põe cristais no sulco da Investida).
- Ícones do HUD com a forma da assinatura (mira na Chuva, runa no Martelo, floco na Flecha de Gelo).
- Finalizador elemental: o 3º golpe herda por 3 s a matéria da última habilidade.
- Micro-dolly de câmera nas habilidades grandes; cratera temporária que afunda o chão de verdade no Salto e no Martelo.
- Assinatura sonora e vibração por habilidade, casando com o timing visual.
