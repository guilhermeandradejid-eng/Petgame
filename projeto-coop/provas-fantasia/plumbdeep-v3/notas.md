# Prova de estilo: Plumbdeep v3, a Guilda do Prumo ("A Poça sob a Cascata")

Esta é a integração das quatro frentes da v3 (conceito, personagens, efeitos e mundo) num projeto só:
`plumbdeep-v3/proj` (Godot 4.7.2) e `plumbdeep-v3/tools` (Blender 5.3 via `bpy`). Todas as imagens e clipes
desta pasta saíram do motor, por código, e eu olhei cada uma antes de entregar.

## Rodada 2 — efeitos, personagens, ataques e câmera (r2b)

Esta parte aplica a crítica 2 nos efeitos (prioridade máxima do retorno novo: "círculos pontilhados grossos, efeitos
de círculos de magia que parecem que não foram bem animados"), nos personagens, nos ataques e na câmera. O cenário da
rodada 2 (grama, flora, fauna, clima, pós e texturas) ficou como estava e foi só integrado. As entregas de antes estão
em `entrega/antes-r2b/`. Renderizei de novo as imagens e olhei cada uma contra a anterior. **Vídeos: a pedido do usuário,
não gravei mais vídeos.** O `clip.mp4` e o `ataques.mp4` de `entrega/` continuam os da rodada 2 (com os anéis antigos); veja
"Vídeos" abaixo.

### (1) Anéis grossos tracejados e discos chapados: saíram todos
- O anel âmbar do Visgo, os 6 arcos brancos e ciano da Corrente, o disco ciano do pico do Arco Voltaico, o anel
  tracejado da carga da Maga, os anéis dourado e cinza segmentados do golpe descendente e do Esmagamento e o anel
  dourado da Bênção eram partículas `ANEL`/`ANEL_CHAO` com traço grosso e "quebra" em segmentos, ou desenhos do
  `fx_chao` com `step`. Todos foram trocados (lista abaixo).
- O **anel do jogador** sólido/tracejado/pontilhado/duplo tinha um erro: os quatro anéis ficavam parados na origem da
  cena (embaixo da Maga), empilhados. Agora cada anel segue o seu herói e gira com ele (`bases_passo`).
- O brilho (`HALO`) em 3 degraus virou queda lisa, e a explosão sagrada (`SOL`) perdeu o aro quebrado.

### (2) Círculos mágicos no nível de ARPG
- **Atlas por código** (`tools/circulos.py`): 3 estilos originais em 2048 px, cada um com 3 camadas nos canais R, G e B,
  guardadas como **campo de distância** (distância ao traço em texels, faixa de 64), não como desenho pronto.
  - `arcano` (Maga, Corrente, Faísca): aros duplos finos, 26 glifos, heptagrama {7/3} e {7/2}, anel interno de 12
    glifos pequenos, 36 raios finos.
  - `sagrado` (Bênção): coroa de 32 raios de sol, 16 glifos, estrela de 8 (dois quadrados + {8/3}), miolo-sol.
  - `resina` (o selo isolante do Visgo): corrente de 30 hexágonos, favo fino, miolo hexagonal com 6 raios.
  - Os glifos são sorteados numa grade de 3x5 nós (haste e galhos); não copiam alfabeto nenhum.
- **Shader** `fx/fx_circulo.gdshader` (decal em grade que acompanha o relevo, aditivo, nos dois níveis):
  - o traço tem espessura **constante na tela** (1 px de meia-espessura no PC, 0,9 no iPhone), medida pela derivada da
    própria distância, então fica fino de perto e de longe, sem serrilhar no chão em escorço;
  - núcleo quase branco no centro do traço, borda na cor do efeito e brilho curto e largo saindo da mesma distância;
  - cada camada gira na sua velocidade e sentido (arcano: +0,15, −0,08 e +0,3 voltas por segundo);
  - **entrada**: o traço se desenha por máscara angular, camada por camada (de fora para dentro, com sentidos
    alternados), com a ponta brilhante na frente do traço, em 10 a 14 quadros;
  - **vida**: pulso de energia correndo pelas linhas e pelo raio;
  - **saída**: erosão por ruído fbm com a beirada acesa (nada de fade uniforme);
  - faíscas finas e esporos-luz que sobem das linhas já desenhadas, luz real projetada no entorno (pintada nos dois
    níveis; OmniLight a mais no PC) e um anel de distorção do ar na entrada (só PC).
- Onde entrou:
  - **Corrente**: o círculo arcano se desenha sob a Maga durante a carga e acende no pico. No clipe ele tem um furo no
    miolo onde fica o selo do Visgo, então os dois se encaixam (arcano por fora, favo por dentro).
  - **Faísca**: círculo arcano pequeno nos pés da Maga na carga; some em 16 quadros depois da soltura.
  - **Bênção**: o chão consagrado agora é o círculo sagrado, que começa a se desenhar 14 quadros antes do estouro e
    some por erosão a partir do quadro 34.
  - **Pilares da Bênção (fim da r2b):** os três cilindros amarelos grossos (cone de 0,3 m de raio, mais um FogVolume de
    0,6 m no PC) ainda liam como colunas chapadas. Saíram. No lugar, `fx/fx_pilar.gdshader` agora desenha **cinco
    feixes finos**: um quad virado para a câmera só no eixo vertical, com perfil de duas gaussianas (núcleo quase
    branco de 1-2 px e halo dourado estreito a ~20%) e estrias de ruído que rolam para baixo só no halo. Cada feixe
    **desce do escuro em 5 quadros** (acelerando, com uma cabeça mais clara na frente), escalonados de 2 em 2 quadros,
    toca o chão com um brilho curto, 5 faíscas que sobem e uma luz local, e **sai afinando até 1/3 e se desfazendo
    por erosão** em 18 quadros. O topo some num fade longo (não há "tampa"). Sem FogVolume. Conferi quadro a quadro
    nos dois níveis (`efeitos.png`, `efeitos_compat.png` e a faixa da Bênção em `efeitos_antes_depois.png`).
  - **Visgo**: o selo de favo se desenha sob o aliado e acende quando o choque passa.

### (3) Ondas de impacto
- A onda de choque (partícula `ANEL`/`ANEL_CHAO`/`ANEL_PLANO`) agora é uma frente nítida de cerca de 1,5 px com
  cauda macia para dentro. Ela **afina enquanto cresce** (de 0,22 para 0,015 do raio), tem alfa (1−idade)² e é comida
  por ruído na saída. Vive 8 a 12 quadros em vez de 16 a 30. Ficou no modo aditivo (antes o modo sólido recortava em
  0,5, e era isso que deixava o traço grosso).
- A onda de poeira no chão (`fx_chao`, desenho 0) virou o mesmo tipo de frente fina com cauda, em 12 a 15 quadros.
- A distorção do ar (`fx_dist`) só desenha onde o ar está deslocado. Antes o cartão inteiro aparecia como uma
  "janela" mais escura na tela, no PC.
- Poeira e detritos 3D: mantive os que já existiam (lascas com física simples e quique e poeira iluminada).
  **Não fiz** as malhas bpy de lasca com o material do chão: as lascas continuam sendo formas desenhadas.

### (4) Telegrafias e marcadores
- **Anel do jogador**: anel contínuo de cerca de 2 px, véu interno de 10%, sombra de contato macia e uma cunha de
  direção pequena na frente. O sinal de forma do jogador (círculo, quadrado, triângulo, losango) ficou pequeno, logo
  atrás da cunha. É isso que separa dois jogadores da mesma classe, e não mais o padrão do traço.
- **Telegrafia inimiga no chão** (Guarda e Lanterneiro, na arena): preenchimento que cresce do centro até a borda pelo
  tempo de carga, com a frente e a borda final em 1 a 2 px no magenta do inimigo.
- **Marolas** (Afogados na água, respingos, goteiras e chuva na poça): anéis contínuos e finos (2 px) que afinam e
  somem por alfa, numa forma nova (`MAROLA`).

### (5) Validação quadro a quadro
- `entrega/efeitos_antes_depois.png`: 9 quadros de cada efeito (antecipação, pico e decaimento) de Visgo, Corrente,
  Bênção e Faísca, antes e depois, no nível iPhone. Os quadros de antes saem de uma cópia do projeto com os arquivos
  de `bak_r2b/` (`out/proj_antes_r2b`).
- `entrega/efeitos.png` e `entrega/efeitos_compat.png`: os 10 efeitos no quadro de contato, no PC e no iPhone.

### Smear e raios (prioridade 3 da crítica)
- **Smear** (`_rastro_osso`):
  - segue pelas posições reais do osso da arma, agora suavizado por Catmull-Rom (sem quina);
  - amostra só 3 quadros e vive 3 a 4 quadros depois do contato;
  - tem 60% da largura anterior;
  - o alfa é um gradiente, forte no gume e na cabeça, e a borda de fuga é comida por ruído que rola (desenho novo
    `D_LAMINA2`, véu com alfa liso);
  - a cor vem do metal, e o núcleo branco aparece só no quadro do contato.
- **Corte no contato**: antes do contato, o rastro é cortado onde entraria na cápsula do alvo (0,26 m do eixo), então
  ele não atravessa o Afogado antes da faísca. O primeiro quadro em que a cabeça toca o alvo fica registrado no
  evento (`_smear_toque`).
- **Raios**:
  - fita aditiva que afina ao longo do galho (largura de 1,0 para 0,2), com núcleo quase branco de 1 a 2 px e halo
    ciano largo a 40%;
  - metade dos galhos secundários, e mais curtos;
  - na Corrente, os arcos sobre a água não nascem nem terminam a menos de 0,9 m da Maga;
  - os galhos desenhados na água são 7 (eram 9), mais finos (0,05 m) e começam a 0,45-0,85 m do toque, então
    nenhum cruza a silhueta dela.

- **Prumo** (o lance do Clérigo para o Cavaleiro): o rastro branco grosso virou uma fita aditiva fina (núcleo claro e
  halo na cor de quem lança), e o anel da pegada dura 11 quadros.
- Os anéis de pressão no ar (escudo, soltura e impacto da flecha, cura subindo pelo corpo) não apareciam (largura
  zero). Agora são desenhados finos, aditivos e a 55% de brilho.

### Personagens (prioridade 4)
- **Pele** (`pintura.py`): saíram do albedo a oclusão larga, a luz pintada e o degradê de cima para baixo (eram eles
  que faziam as manchas laranja e rosadas). Ficou só a cavidade fina (canto de olho, narina, boca) e um rubor pequeno
  e definido nas maçãs. A forma do rosto agora vem da **rampa de 3 tons** do shader (`heroi.gdshader`).
- **Aço**: amassados 3x maiores e esparsos (só em parte das células), relevo de 0,12 em vez de 0,35. A borda clara
  nas quinas vem da curvatura assada, e a sujeira das cavidades.
- **Cabelo e barba em massas** (`cabelo.py`, `massa_sup` e `massa_livre`): seção em lente com shade smooth, curva de
  afinamento e o parâmetro raiz→ponta gravado na cor de vértice, que a pintura usa para o degradê de raiz escura e
  ponta clara.
  - Arqueira: 4 massas de franja (eram 6 cunhas).
  - Maga: 4 massas (eram 6).
  - Clérigo: barba em 5 massas (eram 9) e tonsura em 6 (eram 9).
  - A oclusão assada ficou no cabelo e escurece entre as massas.
  - No shader, o cabelo não tem mais luz de borda (e já não tinha especular).
- **Maga**: cabelo de valor 0,45 (`#7d6f86`) com sombra lilás saturada (`#4e3a62`).
- **Luz de borda da chave fria** nos heróis (no lado aceso e mais forte de cima), sem cabelo, para descolar o herói do
  fundo escuro.
- `entrega/closes.png` repete o enquadramento da rodada anterior e põe a faixa de antes e a Wickwain como referência.

### Ataques e câmera (prioridade 8)
- **Cavaleiro** (`poses2.py`):
  - antecipação com o quadril contra-rodado em 32° no corte e 34° no revés, e o tronco inclinado 16-17°;
  - no contato, o quadril chega a 40° (corte) e −38° (revés) antes do ombro (`LIDERA` já fazia o quadril amostrar 4
    quadros à frente);
  - follow-through com overshoot do quadril a 44° e −42°;
  - golpe descendente com o achatamento do pouso mais forte (1,12/0,8).
- **Câmera de ataques** (`cena_ataques3.gd`):
  - contínua dentro da faixa: posição, alvo e fov amortecidos (fator 0,14 por quadro), sem corte entre os golpes do
    combo;
  - só corta quando a faixa muda ou na câmera de ombro do tiro carregado;
  - a faixa da Arqueira ficou a 6,4 m (era cerca de 8 m), mirando 42% do caminho até o alvo. **Não fiz** o kick de
    vibração da corda do arco do personagem.

### Deformação (prioridade 9)
- O braço do arco da Arqueira abriu cerca de 9° na pose de base. Os triângulos cruzados de braço × tronco no idle
  caíram de 80 para 73 por quadro, mas o quadro continua contando como falha. A falha do idle é de geometria de
  ligação (o braço encosta no tronco já na pose de ligação), não só de pose.
- Teste refeito para os 4 heróis (`out/r2b/teste_def.log`, no fim de `deformacao.png`).
- **Não fiz** as shape keys esculpidas com driver nem o Smooth Vertex Weights no ombro. A meta (menos de 5% de quadros
  com falha no idle) **não foi atingida** na Arqueira, no Cavaleiro nem no Clérigo. A Maga passa (idle 0, anda 0).

### Inimigos e cores (prioridade 10)
- A cor de jogador **giz** virou **carmim** (`#c8323c`). O ΔE mínimo entre jogadores ficou 0,247 no normal, 0,209 em
  deuteranopia e 0,219 em protanopia (era 0,115 em protanopia: ciano × giz).
- Testei o valor do Afogado em 0,66, como a crítica pediu: ele ganha forma no close, mas na câmera de jogo os
  inimigos se aproximam do valor do chão. O portão de cinza piorou (mediana de 0,133 para 0,106 e 8 abaixo de 0,10).
  Voltei para 0,58. **Não pintei** os planos de valor no albedo dos inimigos.
- Portões do estresse finais (`portoes.json`), antes → depois:

  | Portão | Antes | Depois |
  |---|---|---|
  | Heróis em cinza, mínimo / mediana | 0,208 / 0,300 | 0,205 / 0,311 |
  | Inimigos em cinza, mediana | 0,133 | 0,115 |
  | Inimigos em cinza abaixo de 0,10 | 4 de 20 | 6 de 20 |
  | Heróis com borrão de 4 px, mínimo / mediana | 0,159 / 0,219 | 0,162 / 0,215 |
  | Inimigos com borrão de 4 px, mediana | 0,100 | 0,095 |

  Os inimigos pioraram um pouco. A causa provável são os círculos acesos (o arcano na poça e o sagrado embaixo), que
  clareiam o chão em volta de alguns Afogados. A meta de no máximo 4 inimigos abaixo de 0,10 **não foi atingida**.

### Demo jogável (pedido do usuário)
- `proj/demo.gd` (`cena=demo`; é a cena padrão quando o projeto roda sem argumentos): o mundo, os 4 heróis, as
  animações, fichas, efeitos e juice desta prova, no controle do jogador, contra Afogados e o Guarda que reagem,
  morrem (tinta e erosão) e voltam.
- Teclado: 1-4 ou Tab troca de herói, WASD anda, Shift corre, J faz o ataque (combo na janela de cancelamento), K o
  especial e L o extra. Q/E giram a câmera, roda ou +/− dão zoom, R faz os inimigos voltarem, F1 esconde a ajuda.
- Especiais (K): pancada de escudo, tiro carregado, Arco Voltaico/Corrente e Bênção. Extra (L): bloqueio do
  Cavaleiro e flecha de resina (Visgo) da Arqueira num aliado.
- Toque e mouse: botões na tela (heróis, Ataque, Especial, Extra) e toque no chão para andar até lá.
- `auto=1` roda uma vitrine automática (também é o teste: 10 contatos sem erro).
- Como rodar: veja `LEIA-ME-DEMO.txt`.

### Vídeos
- A pedido do usuário ("não precisa mais gravar vídeos"), **não gravei vídeo nenhum** no fim desta rodada. O
  `clip.mp4` e o `ataques.mp4` em `entrega/` são os da rodada 2 e ainda mostram os anéis grossos antigos; as
  imagens desta pasta são a referência atual.
- Antes do pedido, uma execução anterior chegou a gravar os quadros do clipe r2b (`out/r2b/clip/`, sem os feixes
  novos da Bênção). Usei esses quadros já existentes só para remontar a `clip_folha.png`; nos quadros "bênção" e
  "o Prumo" dela ainda aparecem os pilares grossos antigos. O `ataques.png` ficou o da rodada 2 (a gravação dos
  ataques r2b foi interrompida e não foi refeita).

### O que ainda é fraco (r2b)
- Rostos: a pele ficou limpa, mas os planos talhados ainda fazem um mosaico de tons sob a rampa de 3 tons. Pescoço
  largo e rosto quadrado ficaram para depois, a pedido.
- Os heróis do primeiro plano da beauty continuam escuros quando estão de costas para a chave.
- Inimigos: o portão de cinza continua com 4 a 8 abaixo de 0,10 (depende do quadro).
- Deformação: Arqueira, Cavaleiro e Clérigo continuam com interseções de braço × tronco em repouso.
- O selo do Visgo, em close no nível iPhone, ainda lê um pouco denso.
- O chão consagrado da Bênção, no pico, ainda clareia muito a grama no nível iPhone (o miolo do círculo fica
  quase bege por ~10 quadros).
- A demo é teclado/toque simples, sem IA inimiga (os Afogados são bonecos de treino). Também **não exportei** a
  build web (o template 4.7.2 existe em `pesquisa-render-vfx/tpl472`, mas o pacote passaria de 150 MB).
- Nada foi medido num iPhone de verdade.

### Como refazer (r2b)
- Atlas dos círculos: `python3 tools/circulos.py proj`.
- Personagens: `cd tools/personagens && python3 exportar2.py ../../proj --tex 2048 cavaleiro arqueira maga clerigo`.
- Tudo: `tools/render_r2b.sh` (etapas `ETAPAS="clip atq quadros ef seq folhas modelo"`). Depois rode
  `python3 tools/folhas_video_r2b.py` (efeitos, efeitos antes/depois, ataques e quadros do clipe; `SEM_ATAQUES=1` mantém o ataques.png sem vídeo novo) e
  `python3 tools/personagens/folhas_r2b.py`.
- Backup dos arquivos de antes desta parte: `bak_r2b/` (fx, shaders, cenas e `tools/personagens`).


## Rodada 2 — cenário

Esta parte cobre só o cenário do retorno novo: grama estilo anime, flora, fauna, clima, pós-processamento e luz, e
texturas do cenário. Não mexi nos personagens nem nos efeitos de golpe e magia, que ficam com a próxima frente. As
entregas de antes estão em `entrega/antes-r2/`. Renderizei de novo `vista.png`, `beauty.png` e `stress.png` (com
`portoes.json` e `portoes.png`) e fiz a folha `cenario_antes_depois.png`, com a vista, a arena e closes de grama,
pedra, chão e madeira, todos na mesma câmera e no mesmo quadro. Olhei cada imagem e comparei com a anterior.

### (6) Grama estilo anime
- A grama agora é feita de **touceiras de lâminas curvas** com ponta afilada. É geometria, sem recorte por alfa
  (`tools/cenario_r2.py`). São 3 tamanhos para o PC (14, 22 e 30 lâminas) e uma touceira econômica de 9 lâminas
  largas para o iPhone e para o LOD.
- O shader é `shaders/grama.gdshader`. A cor vai da raiz escura até a ponta clara (`uv.y^1,5`), em duas famílias por
  mancha de mundo: verde-musgo e verde-azulado da caverna. Tem pontas secas em algumas lâminas, uma nervura clara no
  meio e oclusão no pé e no miolo da touceira, que faz a sombra de contato.
- O vento vem de um campo comum (`vento_campo` em `comum.gdshaderinc`): brisa de base e **ondas de rajada que
  correm pelo chão**. Na crista da onda a ponta clareia, como na grama de anime. Os heróis abrem caminho (`lq0..3`) e
  o golpe achata a grama, que volta com mola (`choque`).
- A distribuição sai de máscaras do terreno (`flora.json`): **canteiros com borda definida**, beira de trilha, pé
  das pedras, beira da poça e umidade. No miolo do combate a grama é baixa e rala, para não esconder pés e
  telegrafias.
- No PC são cerca de 33 mil touceiras em blocos de 8 m. Até 26 m a touceira é cheia; depois disso entra a
  econômica (`visibility_range`). No iPhone são cerca de 6,9 mil touceiras econômicas numa chamada de desenho só.

### (7) Flora
- **Samambaias**: leque de 7 frondes com folíolos. São 108, no pé das pedras e na umidade.
- **Fios pendentes**: musgo barba-de-velho e raízes na beira do penhasco e sob a ponte de tronco. São 161, em dois
  planos cruzados, e balançam como pêndulo.
- **Cogumelos bioluminescentes** em cachos de 3 famílias (fino e alto, chapéu largo, enxame miúdo) e 3 cores de
  luz (ciano da mata, violeta-azulado, verde-limão). Mais **flores luminosas** âmbar-pálido no musgo
  (`shaders/cogumelo.gdshader`). A luz **pulsa** no ritmo de cada um, com uma onda lenta que corre pela colônia, e
  acende mais na respiração do abismo.
- As 4 maiores aglomerações de cogumelos acendem o chão com **poças frias pintadas** (`lb0..lb3` e `pocas_frias()`
  no `comum`), nos dois renderers. No PC elas ganham também uma OmniLight fria.
- O líquen já estava no shader da rocha. Tudo balança com o mesmo campo de vento (`shaders/planta.gdshader`).

### (8) Fauna ambiente
Tudo fica no shader de vértice, sem CPU e igual nos dois renderers (`shaders/bicho.gdshader`, `vagalume.gdshader`
e `peixe.gdshader`). É uma chamada de desenho por espécie.
- **Mariposas** em órbita das lanternas dos postes, batendo as asas.
- **Morcegos** cruzam o fundo a cada 6 a 10 s, alternando bater e planar.
- **Sapos-luz** pulam de um lado para o outro e o papo aceso infla.
- **Besouros** andam em círculos com paradas, com carapaça iridescente.
- **Vagalumes** piscam sobre os canteiros, e **esporos-luz** ciano ficam perto dos cogumelos.
- **Peixes cegos** com brilho de escama quando viram, logo abaixo da água da poça.
- O alfa e a escala são baixos, e os bichos ficam fora do miolo do combate.

### (9) Clima e ambiente
- **Névoa baixa que rasteja**: 3 camadas rentes ao chão (`shaders/nevoa_baixa.gdshader`). O ruído rola na direção
  do vento a cerca de 0,2 m/s e forma fiapos que abrem e fecham. No PC, a borda com o chão some pela profundidade.
- **God rays**: o `feixe.gdshader` deixou de ser um cilindro chapado. Agora tem estrias pelo ângulo (frente e verso
  dão paralaxe), borda que se desfaz, poeira que desce e pontinhos que cintilam. No PC há também **FogVolume em
  cone com densidade de ruído 3D**, gerada por código, nos rasgos do teto da arena e na Coluna do Meio-Dia da vista.
- **Respiração do abismo**: o uniform global `rajada` sobe do penhasco a cada cerca de 10 s, com um sopro menor no
  meio do ciclo (`Mundo.rajada_em`). Ela move grama, flora, fios, esporos, vagalumes e as duas névoas juntos.
- As gotas e os respingos das goteiras continuam no `fx` (frente de efeitos). Não mexi neles.

### (10) Pós-processamento e luz
- **Gradação por LUT 3D de 33³ gerada por código** (`pos.gd`, `shaders/pos.gdshader`), numa camada 2D sobre o 3D.
  Lê a tela pronta, então sai igual no PC e no iPhone: uma cópia de tela e de 1 a 3 leituras por pixel.
  - Sombras frias puxadas para azul-petróleo e luzes quentes para âmbar.
  - Curva em S suave, com +10% de saturação nos meios-tons e um ombro nos altos.
  - Vinheta fria e grão finíssimo.
  - **Aberração cromática** (até 0,0048) só quando o trauma do juice passa de 0,35, ou seja, nos golpes pesados.
- **Tonemap ACES no PC** (white 6), com exposição de 1,08 na arena e 1,2 na vista. Calibrei a exposição para não
  clarear o mundo além da conta: na arena a média de luminância foi de 0,347 para 0,389.
- Continuam o glow, o SSAO, o DOF e as OmniLights quentes dos postes. As OmniLights frias dos cogumelos são novas.
  A vinheta 3D antiga sai quando o pós está ligado.
- **Não fiz:** a luz de borda nos heróis (`heroi.gdshader`). Ela é da frente de personagens e eu não podia mexer.

### (11) Texturas do cenário
- **Texturas pintadas por código** e repetíveis sem emenda (`tools/texturas_cenario.py`, numpy). Usam ruído
  espectral periódico e Voronoi com distância embrulhada. Cada material tem um RGBA (valor, cavidade, máscara e
  altura) mais um normal:
  - **pedra**: estratos, fissuras ramificadas, lascas com borda clara, poros e veios.
  - **terra**: seixos com volume, pedriscos, raízes e barro rachado.
  - **laje**: pedras talhadas com rejunte, quinas gastas e manchas d'água.
  - **madeira**: lenho tardio, nós, rachas e fibras.
  - **cáustica**.
- Resolução de 1024 no PC (madeira 512×1024) e metade no iPhone (`_m`), com mipmaps.
- **Triplanar em 2 escalas giradas entre si** (micro ×1 e macro ×0,27, `shaders/tex_cenario.gdshaderinc`) para
  esconder a repetição. O normal da textura entra na **luz pintada** (relevo pela chave fria), então lê também no
  iPhone.
  - **Chão** (`chao.gdshader`): ardósia com fissuras e quinas gastas. As **bolinhas brancas em fileira saíram**: a
    trilha agora tem seixos de verdade com sombra, pedriscos, raízes e pegadas. Lajes com rejunte aparecem sob o pó
    de cal da ruína. Há **cáusticas** na beira molhada da poça, no fundo raso e nas rochas perto da água.
  - **Rochas** (`rocha.gdshader`): estratos, fissuras e lascas presos a cada rocha. Os riscos brancos dos lábios
    caíram para 8%. Há cavidade fria e musgo nas juntas.
  - **Ruína** (ladrilhos, colunas e balaustrada; `mini.gdshader` com `tex_k`): pedra talhada com trincas finas.
- **Madeira de verdade** nos postes e no guincho. `poste2.glb` e `guincho2.glb` têm vigas chanfradas com UV ao
  longo do veio (`madeira.gdshader`). O shader faz o veio correr pela viga, com nós, chanfros gastos e claros, topo
  com anéis, pregos com escorrido de ferrugem, sujeira e musgo no pé, cinta de ferro, gaiola da lanterna e corda
  enrolada. `Mundo.malha()` agora junta GLBs com mais de um objeto.
- A paleta e as camadas de antes ficaram. Na primeira passada a textura saiu forte demais (manchas pretas, ruído
  de foto), e abaixei o valor, a cavidade e o normal até ler como pintura.

### Custo (draw calls), antes → depois

| Cena | Compatibility (iPhone) | Primitivas (Compat.) | Forward+ (PC) |
|---|---|---|---|
| Arena, câmera da beauty | 152 → **178** | 1,80 M → 2,29 M | 1.250 → 1.390 (29,6 M primitivas, com sombras) |
| Estresse (20 inimigos, 3 efeitos) | 165 → **191** | 2,32 M → 2,82 M | — |
| Vista do Mirante | 142 → **166** | 1,66 M → 2,08 M | 521 → 591 |

São cerca de 26 chamadas a mais no iPhone: grama, 4 floras, 4 cogumelos e flor, 6 bichos, 3 névoas e as texturas
no mesmo material. No iPhone continua bem abaixo do teto prático de 300 a 500. A memória das texturas do cenário fica
em cerca de 8 MB no iPhone e 33 MB no PC, sem compressão, porque elas carregam por `Image.load_from_file` com
mipmaps. Com o `.import` do Godot (ETC2/ASTC na web, S3TC/BPTC no PC) caem de 4 a 8 vezes. Não rodei o import, porque
ele também reimportaria as texturas dos personagens (`boneco3.tex` prefere o recurso importado) e mudaria o render
da outra frente.

### Portões do estresse depois do cenário (`portoes.json`)

| Portão | antes | depois |
|---|---|---|
| Cinza, heróis (mín. / mediana) | 0,176 / 0,330 | **0,208** / 0,300 |
| Cinza, inimigos (mediana; abaixo de 0,10) | 0,115; 8 de 20 | **0,133; 4 de 20** |
| Borrão de 4 px, heróis (mín. / mediana) | 0,135 / 0,231 | **0,159** / 0,219 |
| Borrão de 4 px, inimigos (mediana) | 0,091 | **0,100** |

O cenário novo não piorou a leitura do combate, e a grama clara atrás dos inimigos escuros até ajudou o contraste.

### O que ainda é fraco (cenário)
- A ponte de tronco e as colunas de cristal continuam lisas, sem textura.
- Os fungos gigantes têm manchas marrons hexagonais antigas no chapéu.
- No close, a trilha com seixos às vezes lê um pouco "foto" demais.
- Em close muito próximo, as mariposas são polígonos simples. Na câmera de jogo elas são pontinhos.
- Os morcegos são silhuetas: leem no fundo, mas não aguentam close.
- As gotas e os respingos das goteiras e as marolas pontilhadas da poça são da frente de efeitos. Não mexi neles.
- O `clip.mp4` e o `ataques.mp4` não foram renderizados de novo nesta parte. A cena de ataques herda o cenário
  novo, mas ainda não tem o pós. Tudo isso entra quando a frente de efeitos fizer o vídeo dela.
- As texturas ainda não estão importadas (sem compressão de GPU). A versão leve existe, mas a compressão
  ETC2/ASTC fica para o export.
- Nada foi medido num iPhone de verdade. O Compatibility roda no llvmpipe.

### Como refazer (cenário, rodada 2)
- Texturas: `cd tools && python3 texturas_cenario.py ../proj`.
- Grama, flora, fauna, madeira e `flora.json`: `cd tools && python3 cenario_r2.py ../proj`. Use `SEM_ESPALHAR=1`
  para não refazer o espalhamento.
- Vista: `tools/run.sh fplus 1920x1080 entrega/vista.png cena=vista frames=4 fov=50 pc=1`.
- Beauty: `TMO=1500 tools/run.sh fplus 1920x1080 entrega/beauty.png cena=arena modo=quadro s=96 frames=24 pc=1 cam=0.4,0.9,1.4,12.5,21,-4,36`.
- Estresse e portões: igual à rodada 1.
- Folha antes/depois: `out/closes.sh` renderiza os closes. O "antes" usa `out/proj_antes`, uma cópia do projeto
  com os arquivos de `bak_r2_cenario/`. Depois rode `python3 tools/folha_cenario_r2.py .`.
- Parâmetros novos na linha de comando: `pos=0` desliga o pós, `aces=0` volta ao tonemap linear, `expo=` muda a
  exposição e `lut_k=` a força da gradação.
- O backup dos arquivos de antes desta parte está em `plumbdeep-v3/bak_r2_cenario/`: shaders, fx, cenas, `mundo.gd`,
  `main.gd` e os GLBs antigos de poste e guincho.


## Rodada 1: correções da crítica 1

A crítica 1 deu à v3 notas de 4,5 a 7,5 (acabamento 4,5, render dos personagens 4,5, ataques com ritmo e peso 4,5,
dark fantasy 4,5). Apliquei as correções pela ordem de prioridade. Todas as imagens e clipes desta pasta foram
renderizados de novo. A versão anterior está em `entrega/antes-r1/`. Olhei cada imagem nova e comparei com a anterior.
O que melhorou está abaixo, junto com o que não deu.

### Prioridade 1

**Cabelo, barba e pele plastificados (`closes.png`).**
- O cabelo, a barba, o bigode e a tonsura agora são **geometria**. São tufos-cunha
  (`tools/personagens/cabelo.py`): seção pentagonal assimétrica com quinas chanfradas, que fica plana com normais
  suaves sem quebrar a casca do contorno. Cada tufo afina até a ponta, ganha uma torção leve e tem o próprio contorno.
  Os tufos deitados na cabeça usam um raio que acha a superfície e se sobrepõem, então o contorno de cada um desenha a
  separação entre as mechas. São 6 tufos de franja na Arqueira, 6 mechas mais o rabo na Maga, 3 mechas sob a viseira
  e 4 cunhas de bigode no Cavaleiro, e 9 tufos de tonsura, 9 de barba em leque e 4 de bigode no Clérigo.
- As sobrancelhas-salsicha viraram placas talhadas.
- No shader (`proj/shaders/heroi.gdshader`), o cabelo não tem mais especular nem faixa anisotrópica. Ele usa uma
  rampa de 3 tons (sombra, médio e alto, com degraus macios). O brilho de mecha agora está pintado no albedo
  (`pintura.py`, `m_cabelo`), preso à UV pela normal de ligação. A borda (rim) no cabelo ficou com metade da força
  (até 0,15), e a luz difusa no cabelo tem teto de 0,78. A Maga passou para cinza-lilás quente (`#a3949e`, valor de
  cerca de 0,6).
- Na pele, a força do normal caiu para cerca de 0,1 (0,7 × 0,14) e o especular para 0,02. A luz difusa da pele tem
  teto de 0,9, então a careca do Clérigo não estoura mais. A poça de luz que bate no personagem ficou contínua: os
  degraus de pincel do chão faziam faixas no rosto.
- **Não deu:** pedi tufos por bmesh/curva com `bevel_depth`, como sugerido, mas fiz um construtor próprio de cunha, que
  dá o mesmo resultado com mais controle. Em close, a barba e a tonsura do Clérigo ainda leem um pouco como "peças
  coladas". O cabelo da Maga sob o cristal ainda clareia bastante.

**Golpes sem peso (`ataques.mp4`, `ataques.png`).**
- A antecipação agora é **segurada**: 5 quadros no corte (contato no q13), 3 no revés (q10) e 10 no golpe descendente
  (q14 a q24, tremendo no alto; contato no q26). Na antecipação, o peso fica no pé de trás, com o quadril recuado e
  baixo.
- **O quadril lidera.** Na linha do tempo, o quadril vai 4 quadros à frente, os pés e a coluna 3 e o peito/ombro 2. A
  arma chega na chave e a cabeça atrasa 2 (`LIDERA` em `poses2.py`, via atraso negativo em `seq`).
- Cada golpe tem um **passo de avanço**, com os pés travados pela IK assada. O pé da frente sai do chão e planta. O de
  trás vem arrastado na recuperação: levanta e assenta, nunca desliza. O avanço da raiz é de 0,24 / 0,20 / 0,36 m no
  combo e 0,5 m na pancada de escudo. A Maçada do Clérigo avança 0,2 m e o Esmagamento 0,3 m, com 5 e 10 quadros de
  pausa no alto.
- A espada ficou 1,35x maior e mais larga (0,64 m de lâmina). A maça ficou 1,2x maior.
- O **rastro** agora é uma fita pelas últimas 6 posições do osso real da arma (12 amostras a cada meio quadro). A
  largura acompanha a velocidade da ponta e o rastro nunca passa da lâmina (`_rastro_osso` em `fx/fx.gd`).
- **Contato real.** A cena posa o herói no quadro de contato de cada ficha, mede onde a arma chega
  (`local_contato`) e põe o alvo ali. Cada golpe empurra o alvo até o ponto do golpe seguinte. No quadro de contato,
  a faísca, o flash e o tremor nascem no ponto da lâmina mais perto do eixo do alvo (`ponto_na_lamina`, a versão
  analítica do ShapeCast3D), e a cena avisa no log se o contato cair no ar.
- Corrigi também um erro antigo: a cena lia a arma **antes** de posar o quadro, então o contato usava a pose do quadro
  anterior. A maça agora bate no alvo, e o anel e as rachas nascem embaixo da cabeça da maça.
- **Não deu:** o pedido era de 0,4 a 0,6 m de avanço de raiz. No corte e no revés ficou 0,2-0,24 m, porque mais que
  isso abria demais a base de um corpo de 0,95 m. Não usei SkeletonModifier3D/TwoBoneIK no Godot: a IK de pé é
  assada no Blender quadro a quadro.

Fichas novas do corpo a corpo (`assets/fichas3.json`):

| Classe | Golpe | Antecipação | Contato | Hit-stop | Cancelamento | Câmera lenta | Avanço (m) |
|---|---|---|---|---|---|---|---|
| Cavaleiro | ataque1 | 12 | q13 | 4 | q22 | 0 | 0.24 |
| Cavaleiro | ataque2 | 9 | q10 | 4 | q18 | 0 | 0.20 |
| Cavaleiro | ataque3 | 25 | q26 | 9 | q50 | 14 | 0.36 |
| Cavaleiro | escudo | 10 | q14 | 6 | q30 | 0 | 0.50 |
| Clérigo | ataque1 | 15 | q16 | 7 | q28 | 0 | 0.20 |
| Clérigo | ataque2 | 11 | q12 | 6 | q22 | 0 | 0.06 |
| Clérigo | ataque3 | 33 | q34 | 9 | q56 | 14 | 0.30 |

**O inimigo reagia pouco e virava silhueta branca.**
- O flash agora **guarda a forma**. O próprio albedo acende 55% sob um lambert fixo de cima, com uma borda quente
  fina, por 2 quadros reais. O overlay do `fx` ficou aditivo e fraco. O Guarda continua com sombra e textura no
  quadro do golpe.
- **Reação aditiva** (`boneco3.gd`, `reagir`): a coluna, o peito, o pescoço e a cabeça dobram no sentido do golpe por
  cima da animação, com peso de 1 para 0 em 12 quadros e um repique. É o mesmo efeito de um AnimationNodeAdd2, feito
  direto no osso porque a cena usa o AnimationPlayer por busca.
- O achatamento no contato é de 0,85 / 1,15, com volta por mola. O empurrão vai a 70% em 3 quadros e assenta em 12,
  com poeira curta.
- O Guarda ganhou a ação **`desmonta`** (bpy): tranco, cambaleio, joelhos no chão em 20 quadros e o tronco tomba sobre o
  cutelo. O **elmo salta** no quadro 6 e a **ombreira** despenca no quadro 21. As duas são cópias rígidas exportadas
  (`guarda_elmo.glb`, `guarda_ombreira.glb`, mesma UV do atlas) que voam com física simples e quicam no chão, enquanto
  o osso da peça encolhe no corpo. Só então vem a tinta magenta e a fuligem, e o corpo some por erosão de ruído em
  30 quadros. Não tem mais "puf".
- **Não deu:** não usei RigidBody3D. A física é integrada à mão a cada quadro da história, para respeitar o hit-stop e
  sair igual no Compatibility.

**Efeitos inacabados.**
- **Fumaça:** no máximo 8 sopros por impacto, vida de 18 a 24 quadros, 0,6x do tamanho e raio 0,7x. A cor é a do chão
  e a fumaça agora é **iluminada** por um lambert de esfera no disco, pela chave fria, pelas luzes de efeito
  `fxl0..3` e pelas poças das lanternas. Ela some por erosão com beirada escura. O vapor da Corrente caiu de 16 sopros
  de 64 quadros para 7 de 22.
- **Bênção:** novo `fx/fx_consagra.gdshader`, aditivo a 60%, com gradiente radial, aro duplo fino e 12 runas que
  acendem em sequência pelo ângulo. Some em cerca de 30 quadros depois do pico.
- **Pilares:** novo `fx/fx_pilar.gdshader`, um cone com fresnel invertido, ruído que rola para baixo, fade no topo e
  na base e um FogVolume no PC. O alfa ficou em 0,2 × 0,6 no PC (e × 0,45 no Compatibility), abaixo dos 0,35
  pedidos, porque no Compatibility o pilar ainda cobria os heróis.
- O `efeitos.png` foi refeito com quadros do motor dos heróis v3 e das armas reais (`ataques.mp4` e `clip.mp4`).

**Câmera.**
- No duelo, a câmera mira o ponto a 65% entre o atacante e o alvo (15% além do meio, para o lado do alvo) e afasta
  até os dois, dos pés à cabeça, caberem em 66% da tela (`enquadra`). O soco de zoom ficou limitado a 8% do FOV
  (`juice.gd`). O ângulo do duelo mudou para não passar por dentro de um fungo gigante.
- Na faixa da Arqueira, o **tiro carregado** tem uma câmera sobre o ombro durante a carga (3 m, 12°, 0,6 m de lado) e
  corta na soltura.
- **Visgo:** virou uma casca **translúcida** (alfa de 0,42 a 0,85 pelo fresnel e refração falsa com a textura de tela
  no PC). A espessura caiu de 0,075 para 0,042 m e o efeito dura cerca de 1,3 s. A Maga aparece dentro da resina,
  com o chapéu e o manto lendo.

### Prioridade 2

**Rostos e forma (cera talhada).**
- O crânio é a superelipse **cortada por planos desenhados**: um poliedro simétrico circunscrito, com quinas de 4 mm
  (`d_facetas` em `sdf.py`). Testa, maçãs, mandíbula e queixo também são blocos facetados, e o **nariz é uma cunha**.
  Usei planos escolhidos à mão, e não o decimate planar sugerido. O decimate deixava lombadas aleatórias (testei
  primeiro com planos sorteados e ficou batata).
- A pálpebra de cima cobre cerca de 30% do olho, e cada classe tem um formato de olho (`botao.gdshader`: inclina,
  baixo, amêndoa, fundo). O Cavaleiro tem olho estreito, a Arqueira amendoado, a Maga caído e o Clérigo fundo sob a
  arcada.
- Ícones 1,3x: nasal e crista alta no Cavaleiro, ponta do capuz caída na Arqueira, chapéu quebrado na Maga e lanterna
  sagrada 1,6x no Clérigo.
- O contorno ficou com 2,7 px, na cor escura da **própria peça** (albedo × 0,22, misturado com a cor do herói).
- **Não deu:** as mãos já tinham 3 dedos e polegar. Só separei os dedos e subi a densidade do corpo de 11 mil para
  15 mil faces. As "luvas" da Maga eram a luz do cristal na mão, e não refiz isso.

**Luz e dark fantasy.**
- O fundo foi para um valor de cerca de 0,12 e a chave fria ficou 26% mais fraca. A névoa volumétrica ficou menos
  densa e mais escura, e a névoa de altura também escureceu.
- Fora das poças de luz, o mundo cai 28% (`pocas()` em `comum.gdshaderinc`). As OmniLights dos postes subiram para
  alcance 5,4 e energia 2,1.
- Os fungos ganharam **emissão ciano que pulsa** de 0,3 a 1,0 em 3 s, com fase por instância (`emis.gdshader`).
- Os olhos dos inimigos ficaram 1,7x maiores. O **Lanterneiro** virou cinza-carne escuro com veias magenta que
  brilham de leve.
- A cor do jogador verde virou **ciano** (`#38d4e4`). O anel de cada jogador tem um **padrão de forma**: sólido,
  tracejado, pontilhado ou duplo.

**Placeholders do cenário.**
- **Cascatas/goteiras:** cada uma é uma fita curva em 3 camadas (`fx/fx_cortina2.gdshader`). A UV rola em velocidades
  diferentes, as bordas são desfiadas, a erosão parte a água em fios embaixo e há névoa macia na base, com marolas e
  um FogVolume no PC.
- **Janelas** (`janela.gdshader`): cada uma é a silhueta de uma casa (telhado em ponta ou varanda com colunas) com 1
  ou 2 janelas de tamanho e brilho diferentes, moldura, caixilho, tremor lento por instância e algumas apagadas.
- **Rochas:** estratos inclinados por instância e quebrados por ruído.
- **Não deu:** a espuma não usa GPUParticles3D, porque os efeitos são deterministas por quadro (MultiMesh). As gotas,
  os respingos e as marolas fazem o mesmo papel.

### Prioridade 3

**Texturas.**
- As lascas do escudo e do sigilo agora são máscaras **contínuas**, com borda de cerca de 1,5 texel.
- A UV usa `smart_project` com ângulo de 66° e margem de 0,004 (empacotamento com margem 0,005), e o preenchimento por
  dilatação é completo.
- O normal ficou mais forte no martelado (0,35), nos rebites (3,2) e nas costuras (0,9).
- O aço tem rugosidade de 0,55 a 0,8 com ruído médio, e o brilho fosco do metal some com a rugosidade.
- `texturas.png`, `cores.png` e `deformacao.png` foram refeitos com o material da rodada 1.

**Deformação.**
- Escrevi o teste automático `tools/personagens/teste_deformacao.py`. Ele avalia a malha deformada pelo depsgraph a
  cada 3 quadros de cada ação e mede com `BVHTree.overlap` os pares braço × cabeça, braço × tronco e saia × coxa.
  Conta como falha quando há mais de 6 pares de triângulos cruzados.
- Corrigi as pegadas erguidas para fora da cabeça (lanterna sagrada, escudo no bloqueio, espada no alto, recepção,
  arco). Os quadros com falha mudaram assim: Cavaleiro de 59 para 48 (o bloqueio e o tranco no escudo zeraram),
  Clérigo de 58 para 55 (a bênção caiu de 5 para 3) e Arqueira 158 em 158, mas com metade dos triângulos cruzados no
  braço do arco. A Maga ficou em 14. Saia × coxa deu zero.
- **Não deu:** as corretivas continuam geradas por regra (não esculpidas por pose com driver). Ainda falham a puxada
  da Arqueira (a mão encosta na bochecha, o que é a âncora do tiro), o braço da maça do Clérigo cruzando a cabeça no
  alto do esmagamento e na recepção, e o braço do arco encostando no tronco em repouso. O resultado completo está no
  fim do `deformacao.png` e em `out/r1/deformacao_*.json`.


### Estresse e portões depois da rodada 1 (`stress.png`, `portoes.json`)

| Portão | v3 | rodada 1 |
|---|---|---|
| Cinza, heróis (mín. / mediana) | 0,134 / 0,173 | **0,176 / 0,330** |
| Cinza, inimigos (mediana; abaixo de 0,10) | 0,115; 7 de 20 | 0,115; 8 de 20 |
| Borrão de 4 px, heróis (mín. / mediana) | 0,110 / 0,131 | **0,135 / 0,231** |
| Borrão de 4 px, inimigos (mediana) | 0,102 | 0,091 (passa no critério de 0,08, mas caiu: o mundo escureceu e os inimigos também são escuros) |
| Jogadores, ΔE mínimo em deuteranopia | 0,025 | **0,176** (o verde virou ciano) |

### Como refazer (rodada 1)

- **Personagens:** `cd tools/personagens && python3 exportar2.py ../../proj --tex 2048 <nome>`. Ele exporta também
  `guarda_elmo.glb` e `guarda_ombreira.glb`.
- **Teste de deformação:** `python3 tools/personagens/teste_deformacao.py proj <nomes...>`.
- **Folhas de personagem:** `tools/personagens/folhas_r1.sh` e depois `python3 tools/personagens/folhas_r1.py`.
  Isso gera `closes.png`, `cores.png`, `texturas.png` e `deformacao.png`.
- **Modelo:** `tools/personagens/folha3.sh` e depois `python3 tools/personagens/modelo3.py out/folha entrega/modelo.png`.
- **Clipe e ataques:** `out/r1/longos.sh`. Os efeitos saem de `out/r1/efeitos.sh`, e as folhas de vídeo de
  `python3 tools/folhas_video_r1.py` (`efeitos*.png`, `ataques.png` e `clip_folha.png`).

### O que ainda é fraco depois da rodada 1

- Os rostos talhados leem como cera, mas em close a junção entre os blocos (maçã, bochecha e queixo) ainda faz
  manchas de sombra. Falta uma passada de mão de escultor.
- Os inimigos comuns continuam blocos escuros no plano de jogo. Os olhos ajudam, mas falta forma interna.
- A Arqueira tem o maior número de interseções de braço (a pose de base aperta o braço do arco no tronco).
- O cabelo claro da Maga perto do cristal ainda clareia demais.
- Na cena de ataques, depois do empurrão do escudo, a câmera passa por alguns quadros por trás do tronco de um fungo
  gigante. Na arena, mudei o ângulo do duelo para evitar isso.
- O log de contato da cena de ataques avisa um golpe só fora do corpo: a Maçada do Clérigo, a 0,64 m do eixo do
  boneco. Os outros 11 contatos caem no corpo do alvo.
- O flash de golpe guarda a forma, mas no Forward+ o Guarda ainda fica bem claro nos 2 quadros do flash.
- Nada foi medido num iPhone de verdade.


---

# Notas da v3 (antes da rodada 1)

## O que mudou da v2 para a v3

| Frente | v2 | v3 |
|---|---|---|
| Classes | Escorador, Cristaleira, Coveira, Gancheiro (inventadas) | **Cavaleiro, Arqueira, Maga, Clérigo**: arquétipos clássicos, com a originalidade na estilização (2,25 cabeças, rosto talhado, lanterna de guilda no cinto, fuligem, remendos) |
| Corpo | peças rígidas presas a cada osso ("reposição de partes") | **malha contínua com skinning**: 2 a 4 ossos por vértice, ossos auxiliares de volume (ombro, cotovelo, torção do antebraço, quadril, joelho), 6 corretivas por ângulo de junta e 6 blend shapes de rosto |
| Textura | cor de vértice chapada | **atlas pintado 2048** por personagem (albedo, ORM, máscara e normal), com AO, cavidade e curvatura assadas |
| Material | toon brilhante | shader `heroi` **fosco e pintado** (v3c, veja abaixo) |
| Cor do jogador | o corpo inteiro | só acento: forro, fita, pluma, anel no chão e luz de borda |
| Inimigos | Ouvidor e Bocalume (bonecos-palito) | **Afogado de Thessimor** (carniçal), **Lanterneiro Cego** (aranha-isca) e **Guarda Afundado** (elite blindado): corpo escuro, aresta fria e magenta só como sinal de perigo |
| Efeitos | traços brancos, bolhas e discos | linguagem única desenhada (SDF recortada, 2 a 3 tons, beirada escura), três atos (antecipação, pico, decaimento), luz de efeito pintada que acende a caverna |
| Juice | hit-stop fixo de 3 a 4 quadros | **juice central** (`proj/juice.gd`): hit-stop, câmera lenta, tremor direcional por trauma², soco de zoom, flash e achatamento no alvo, onda de choque no cenário, tudo pelo peso da ficha |
| Mundo | rochas chapadas e chão camuflado | rochas lascadas com estratos e musgo, chão com máscara de causa (ardósia, terra, musgo, pedra molhada) e a cena de exploração **A Vista do Mirante** |

## A interação-assinatura (clip.mp4 e beauty.png)

A cena é `proj/cena_arena.gd` (`cena=arena`). Tudo é agenda em quadros da **história** a 60 por segundo. O juice
para a história no hit-stop e a desacelera na câmera lenta, enquanto a água, as partículas de ambiente e a câmera
continuam.

1. **Flecha de resina (Visgo isolante).** A Arqueira solta o tiro firme. A flecha voa pingando, estoura na Maga, e a
   resina a cobre com volume e fios que esticam até a poça (contato no quadro 44 da história).
2. **A Corrente.** A Maga carrega o cajado dentro da poça (o cristal acende e o manto infla) e solta no quadro 90. As
   linhas correm pela água e saltam para os 4 Afogados. Dois se desfazem em tinta magenta e dois recuam com espuma. O
   âmbar do Visgo acende por dentro e o choque passa pela Maga sem ferir.
3. **Cavaleiro contra o Guarda Afundado.** O Cavaleiro ergue o escudo vendo o Guarda chegar. Depois vêm o corte
   (contato 122), o revés (138) e o **golpe descendente** (164: hit-stop de 9, câmera lenta de 14 quadros, a laje
   racha em brasa). Fecha com a **pancada de escudo** (204: investida, empurrão de 1,6 m e o Guarda se desfaz).
4. **Bênção e o Prumo.** O Clérigo ergue a lanterna sagrada e a bênção estoura (242). Ele lança o Prumo pela linha, e
   o Cavaleiro pega no alto (268) e crava (274).
5. A câmera volta para a de jogo, e a Arqueira acerta um tiro rápido no Lanterneiro (338).

**Câmera.** São 13 chaves (alvo, distância, pitch, yaw e fov) com suavização de 5ª ordem. A câmera se aproxima no
pico (Corrente: 5,2 m e 18°; golpe descendente: 5,2 m), abre para mostrar a Corrente correr (10,5 m e 36°) e volta à
câmera de jogo (16 m, 46°, fov 28). O tremor, o soco de zoom e a rolagem vêm do juice, por cima das chaves.

**Coerência no quadro de contato.** Cada `contato(f, ...)` chama `J.golpe(ficha, ...)` no mesmo quadro da
história em que a animação chega ao contato da ficha (`assets/fichas3.json`). Nesse quadro disparam o hit-stop, o
flash e o achatamento no alvo, a faísca e o smear do `fx`, o tremor, a luz de efeito, a poeira e o knockback. O
tamanho do tremor, do soco e do hit-stop sai do peso da ficha. O flash branco do alvo dura **no máximo 2 quadros
reais**, mesmo com a história parada no hit-stop.

**Cenário que reage.** O golpe manda uma onda de choque global (`choque` e `choque_b` em `comum.gdshaderinc`). Ela
corre pelo chão a ~9 m/s: fungos e grama achatam e balançam com mola, as lanternas dos postes balançam como pêndulo
amortecido e tremulam, e a poça espirra com anéis e gotas. Os Afogados fazem marolas ao andar na água e o knockback
deixa um rastro de poeira ou espuma. Os esporos sobem o tempo todo, as goteiras correm e os heróis respiram e piscam.

**Luz.** No PC, cada herói tem uma OmniLight na lanterna do cinto, a Maga tem outra no cristal e o Clérigo tem a
lanterna sagrada. Os 9 postes têm OmniLight (sombra nos 3 primeiros), e há névoa volumétrica, glow, SSAO e DOF que
acompanha a distância. No iPhone, a mesma leitura vem de luz pintada: as poças `lq0..lq3` das lanternas dos heróis,
`lq4..lq9` dos postes e as 4 luzes de efeito `fxl0..3`.

## Retorno "cabelos e reflexos de metal e pele parecem plastificados" (closes.png)

A frente de personagens não tinha resolvido esse ponto, então refiz o shader dos heróis (`proj/shaders/heroi.gdshader`,
v3c) e marquei o cabelo na textura. O `closes.png` compara a v3c com a v3b com a mesma câmera, a mesma luz e a mesma
textura-base.

- **Metal:** o corpo ficou fosco e escurecido. O brilho é estreito e nítido **só nas quinas e rebites**: a curvatura
  é medida em tela (o quanto a normal geométrica gira por metro), e a rugosidade pintada dos riscos quebra o reflexo.
  O reflexo de ambiente ficou fraco, frio e chapado em 2 tons. Saíram as manchas de brilho molhado do elmo.
- **Pele:** não tem mais brilho geral. A rampa é contínua e larga, sem os platôs que liam como verniz. A luz fria
  "entra" quente (a pele absorve azul), o terminador quente ficou discreto e só sobrou um toque mínimo nos altos que
  encaram luz e câmera.
- **Lanterna do cinto:** luzes locais que vêm **de baixo** perdem até 65% da força e ficam 30% dessaturadas. A poça
  pintada da lanterna ficou mais curta. O queixo laranja estourado sumiu.
- **Cabelo e barba:** a pintura (`tools/personagens/pintura.py`) agora grava cabelo como 0,5 no canal G da máscara.
  As mechas ganharam sulco escuro entre os tufos, topo mais claro e fios mais marcados no albedo e no normal. No
  shader, o cabelo tem faixa anisotrópica suave (Kajiya-Kay, seguindo o caimento) em vez de mancha, wrap maior e
  menos borda. Para isso refiz os atlas dos 4 heróis. A UV saiu idêntica (ORM igual ao da v3b), então os GLBs
  não mudaram.
- **Compatibility (iPhone):** o albedo agora é linearizado com `entrada()`. Antes saía duas vezes em sRGB e os heróis
  ficavam lavados. O Compatibility agora bate com o Forward+.

## Estresse e portões (stress.png, portoes.png e portoes.json)

A cena é `proj/cena_estresse3.gd` (`cena=estresse`), no Compatibility, a 1280×720, com a câmera de jogo (16 m,
46°, fov 28). Tem os 4 heróis e 20 inimigos (14 Afogados, 3 Lanterneiros e 3 Guardas) e 3 efeitos no mesmo quadro:
a Corrente na poça, o golpe descendente do Cavaleiro e a bênção do Clérigo.

- **Custo:** 162 draw calls, 163 objetos e 2,14 M primitivas. A máscara dos portões dá 52 draw calls.
- **Portões** (mesmos critérios da v1 e da v2):

| Portão | critério | v2 | v3 | Passa? |
|---|---|---|---|---|
| Cinza, heróis (mín. / mediana) | mín. ≥ 0,12 | 0,188 / 0,202 | **0,134 / 0,173** | sim |
| Cinza, inimigos (mediana; abaixo de 0,10) | mediana ≥ 0,10 | 0,174; 4 de 20 | **0,115; 7 de 20** | sim, com folga menor |
| Borrão de 4 px, heróis (mín. / mediana) | mediana ≥ 0,12 | 0,108 / 0,137 | **0,110 / 0,131** | sim |
| Borrão de 4 px, inimigos (mediana) | mediana ≥ 0,08 | 0,081 | **0,102** | sim, melhorou |
| Miniatura 320×180 | — | heróis de 18 a 27 px | **heróis de 20,5 a 22,2 px; menor inimigo com 13,2 px** | sim |
| Jogadores, ΔE mínimo em deuteranopia | — | 0,025 | 0,025 | **não**: as cores dos jogadores não mudaram (âmbar e verde). A identidade vem do figurino da classe e do sinal de forma no anel |

**Como cheguei lá (e o que piorou no caminho).** Na primeira passada, a mediana dos inimigos no cinza ficou em 0,065
e a Arqueira em 0,009. A aresta fria nova e o ambiente mais claro deixavam os inimigos do valor do chão, então eles
voltaram a ter corpo escuro (`valor` 0,58 no Afogado e 0,72 no Lanterneiro) com aresta fria fina. A Arqueira sumia
porque o clarão de cura da bênção cobria os heróis; no quadro do estresse a bênção ficou 30 quadros antes do pico.

## Ataques (ataques.mp4 e ataques.png)

A cena é `proj/cena_ataques3.gd` (`cena=ataques`), uma faixa por classe na arena, contra bonecos de treino
(Afogados). Os mesmos efeitos e o mesmo juice da interação são disparados no quadro de contato da ficha, e a legenda
mostra a ficha do golpe em curso.

| Classe | Golpe | Antecipação | Contato | Hit-stop | Cancelamento | Câmera lenta | Tremor |
|---|---|---|---|---|---|---|---|
| Cavaleiro | Corte / Revés / **Golpe Descendente** | 8 / 6 / **16** | 10 / 8 / **18** | 4 / 4 / **9** | 18 / 16 / 44 | — / — / **14** | 0,28 / 0,30 / **0,62** |
| Cavaleiro | Pancada de Escudo | 10 | 14 | 6 | 30 | — | 0,45 |
| Arqueira | Tiro Rápido / Tiro Firme / **Tiro Carregado** | 10 / 13 / **38** | 11 / 14 / **38** | 2 / 2 / **6** | 18 / 22 / 54 | — / — / **10** | 0,12 / 0,12 / **0,50** |
| Maga | Faísca / Faísca / **Arco Voltaico** | 8 / 6 / **34** | 10 / 8 / **36** | 3 / 3 / **8** | 18 / 18 / 52 | — / — / **12** | 0,20 / 0,22 / **0,60** |
| Clérigo | Maçada / Revés / **Esmagamento** | 14 / 10 / **32** | 16 / 12 / **34** | 7 / 6 / **9** | 26 / 22 / 54 | — / — / **14** | 0,40 / 0,38 / **0,62** |
| Clérigo | Bênção | 14 | 16 | — | 30 | — | 0,10 |

O ritmo é curto-curto-longo em todas as classes. O 3º golpe tem antecipação 2 a 4 vezes maior, hit-stop maior,
câmera lenta e tremor perto do dobro.

## Números

- **Clipe:** 470 quadros a 60 fps (7,8 s), 1280×720, Forward+, H.264 yuv420p com faststart e sem áudio, 8,5 MB (crf 20).
  Leva ~2 s por quadro no lavapipe. Draw calls no PC: ~1.130 a 1.220 com os passes de sombra.
- **Ataques:** 900 quadros a 60 fps (15 s), 1280×720, Forward+, 7,2 MB. Cobre 720 quadros de história; o resto é
  hit-stop e câmera lenta.
- **Beauty:** 1920×1080, Forward+, no pico da Corrente (quadro 96 da história), 1.220 draw calls. A câmera é mais
  baixa que a de jogo (21°), para mostrar as goteiras, a Coluna e a Pendura ao fundo, como na v2.
- **Vista:** 1920×1080, Forward+, 521 draw calls. Os 4 heróis novos estão na ponta da língua de pedra: o Cavaleiro
  e a Maga andam e os outros respiram. A luz real de cada herói caiu de 4,5 para 2,4 (1,2 no Clérigo), porque
  estourava.
- **Personagens:** de 9,3 a 16,4 mil vértices nos heróis, de 32 a 40 ossos e atlas de 2048. São 78 ações nos 7 GLBs.

## O que ainda é fraco (honesto)

- **Cabelo prateado da Maga.** Melhorou (mechas e menos papel-alumínio), mas o cabelo claro sob a luz fria do cristal
  ainda lê como metal em close. A barba do Clérigo ganhou fios, mas a faixa anisotrópica faz pontinhos de brilho. As
  duas pedem cabelo modelado em mechas (geometria), não só pintado.
- **Rostos** ainda são cabeças lisas e redondas, sem o recorte de cera talhada da Wickwain.
- **Corretivas e deformação.** Não mexi na deformação da frente de personagens: as corretivas continuam geradas por
  regra (inflar na junta), sem ajuste fino, e não houve teste de interseção em todas as poses. `deformacao.png`,
  `texturas.png` e `cores.png` são da frente de personagens (material v3b). O `modelo.png` foi renderizado de novo
  com o material v3c.
- **Folha de efeitos.** `efeitos.png` é a da frente de efeitos e ainda usa os heróis provisórios da v2 com armas de
  prova. A versão com os heróis novos, a arma real e o quadro de contato sincronizado está em `ataques.mp4` e no
  `clip.mp4`.
- **Resina na Maga.** Ela vira um bloco âmbar por uns 3 s. É legível como "isolada", mas esconde a personagem no
  momento em que ela é a protagonista.
- **Arqueira nos ataques.** A faixa dela usa uma câmera de 8 m (para caber o alvo a 4 m), e ela fica pequena; a
  puxada e o recuo do arco leem pouco. O tiro carregado precisa de uma câmera por cima do ombro.
- **Clérigo na vista** brilha demais: a lanterna sagrada pintada soma com a poça de luz do herói.
- **Guarda Afundado** continua um bloco escuro: lê como silhueta forte, mas tem pouco detalhe interno no plano médio.
- **Cordas que vibram** com o choque não foram feitas na arena (só a corda do Prumo no fx). As lanternas, os fungos,
  a grama e a poça reagem.
- **Daltonismo:** âmbar e verde dos jogadores continuam iguais em deuteranopia (ΔE 0,025), como na v2.
- **Hardware real:** nada foi medido num iPhone de verdade. O Compatibility roda no llvmpipe.
- **Números de jogo** (dano, vida, timing) são propostas e não foram testados com controle na mão.

## Arquivos e backup

- O backup do `proj` e do `tools` de antes da integração está em `plumbdeep-v3/bak_pre_integracao/`. Os atlas v3b dos
  heróis, antes do cabelo marcado, estão em `bak_pre_integracao/tex_v3b/`.
- Cenas novas em `proj/`: `cena_arena.gd` (interação e clipe), `cena_estresse3.gd`, `cena_ataques3.gd` e `juice.gd`.
  A integração também mudou `boneco3.gd` (busca de osso por prefixo, aresta fria e valor dos inimigos),
  `shaders/heroi.gdshader` (v3c), `fx/fx.gd` (flash de 2 quadros reais, poça desligada no fim da Corrente, osso real da
  arma, gancho `cb`), `fx/fx_visgo.gdshader` (`choque` virou `choque_v` para não colidir com o global), `mundo.gd`
  (postes em `lq4..lq9`), `cena_vista.gd` (heróis novos) e `main.gd` (cenas `arena`, `ataques` e `estresse`).
- Os scripts de personagem estão em `tools/personagens/`, uma cópia de `personagens/tools2` com o cabelo marcado em
  `pintura.py`.

## Como refazer

- **Personagens:** `cd tools/personagens && python3 exportar2.py ../../proj --tex 2048 <nome>`, com Blender 5.3
  como módulo. A folha de modelo sai de `tools/personagens/folha3.sh` seguido de `python3 tools/personagens/modelo3.py out/folha entrega/modelo.png`.
- **Mundo:** `cd tools && python3 cenario.py ../proj && python3 vista.py ../proj`.
- **Beauty:** `tools/run.sh fplus 1920x1080 entrega/beauty.png cena=arena modo=quadro s=96 frames=24 pc=1 cam=0.4,0.9,1.4,12.5,21,-4,36`.
- **Clipe:** `EXTRA="--write-movie $PWD/out/clip/q.png" tools/run.sh fplus 1280x720 out/clip_run.png cena=arena modo=clipe frames=470 pc=1`, depois ffmpeg (H.264, yuv420p, faststart, crf 20).
- **Estresse e portões:** `tools/run.sh compat 1280x720 entrega/stress.png cena=estresse frames=20`, depois `tools/run.sh compat 1280x720 out/stress_mask.png cena=estresse frames=20 mascara=1` e `python3 tools/portoes.py entrega/stress.png out/stress_mask.png entrega/portoes 4`.
- **Ataques:** `EXTRA="--write-movie $PWD/out/atq/q.png" tools/run.sh fplus 1280x720 out/atq_run.png cena=ataques modo=clipe frames=900 pc=1`.
- **Vista:** `tools/run.sh fplus 1920x1080 entrega/vista.png cena=vista frames=4 fov=50 pc=1`.
