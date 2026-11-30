# Plumbdeep — Fase da Expedição (Mata de Lume, Andar 1)

Módulo separado da demo, feito por código: o andar inteiro (terreno, peças, luz, água, névoa), a lógica da
expedição (descida, áreas, encontros, saque, subida, extração) e uma API para a frente de combate ligar.
Não há combate dentro do módulo: ele **pede** inimigos e **recebe** os abates.

Não existe resina neste módulo. A matéria fria é o **Gelo**: a poça pode ser congelada (`congelar_poca`), as
relíquias de reserva usam Gelo, e a reação de Raio na água acende a poça (`eletrificar_poca`).

## Onde está

| O quê | Caminho |
|---|---|
| Projeto Godot de teste (abre sozinho, Compatibility, como a demo) | `plumbdeep-v3/fase/proj/` |
| **O módulo** (é esta pasta que vai para a demo) | `fase/proj/fase/` → `fase.gd`, `dados.gd`, `terreno.gd`, `pecas.gd`, `minimapa.gd`, `resultado.gd`, `gelo_poca.gdshader`, `glb/`, `cache/terreno.res` |
| Peças novas (bpy, Blender 5.3) | `fase/tools/props_fase.py` → baús comum/raro/trancado (com tampa), placa de pressão, saco de ouro, Badalo de Thessimor, berço, estaca da guilda, ponte, ninho, cesto |
| Bancada de teste | `fase/proj/teste/main.gd` (cenas `mapa`, `area`, `descida`, `subida`, `corrida`, `jogar`) |
| Renderizar as entregas | `fase/tools/entregas.sh tudo` (usa `fase/tools/run.sh`) |
| Entregas | `fase/entrega/` (esta pasta) |

Os heróis e os inimigos da bancada usam os GLB **da entrega** (`chibi/herois/entrega/glb` e
`chibi/inimigos/entrega/glb`; o Clérigo com a barba e a coroa novas). A pasta `demo/` não foi tocada: lá o
`assets/glb/clerigo.glb` ainda é o antigo (hash diferente do da entrega) e precisa ser trocado na integração.

## Como rodar

```
G=.../Godot_v4.7.2-stable_linux.x86_64
cd fase/proj
$G --headless --path . -- cena=gerar           # refaz o cache do terreno (2,5 s); só quando dados.gd mudar
$G --path . -- cena=jogar                      # WASD anda, Shift corre, E interage (segure no guincho), J golpe, Espaço pula a descida
$G --path . -- cena=corrida                    # a expedição inteira no piloto automático + conferência dos gatilhos
$G --path . -- cena=area area=ruina pc=1       # mata | ruina | poca | ninho | volta | pouso ; perto=1 = câmera de jogo
```

`pc=1` liga o nível PC (sombras, grama com LOD de 3 touceiras, luzes próprias dos heróis, glow); sem ele é o
nível iPhone; `lite=1` corta metade da grama e as camadas de névoa.

## A expedição (10 a 15 min)

```
POSTO (26 m acima) ─corda─▶ POUSO ─p1─ MATA DOS COGUMELOS ─p2─ RUÍNA DE THESSIMOR ─p3─ POÇA SOB A CASCATA ═ponte═ NINHO
                              ▲                                   (segredo a oeste)                                 │
                              └───────────── TRILHA DO DESABAMENTO (abre quando o Badalo sai do berço) ◀────────────┘
```

| Etapa | O que acontece | Tempo estimado |
|---|---|---|
| Descida | Cinemática de 5,5 s: a guilda sai do Posto (guincho, estaca, flâmula), escorrega um a um pela corda e pousa (`recepcao`). Pulável | 0:06 |
| (a) Mata dos Cogumelos | Trilha de terra entre fungos gigantes e colônias acesas (poças de luz fria no chão). 2 encontros leves (3 Afogados; 2 Aranhas + Brotado), 1 baú comum, 2 sacos | 2:00 |
| (b) Ruína de Thessimor | Anel de colunas e lajes. Encontro Guarda + 2 Cultistas. **Cofre trancado por 2 placas** (máquina em dupla: dois heróis, ou herói + aliado de IA, ou sozinho correndo — a placa fica afundada 4,5 s e a runa pisca quando vai soltar). Abrir o cofre acorda 3 Afogados + Lanterneiro. **Segredo**: parede rachada a oeste que quebra com golpe médio/pesado → nicho com baú e 60 de ouro | 3:00 |
| (c) Poça sob a Cascata | Arena de ondas (as saídas se fecham com pedras e luz magenta): 3 ondas que sobem da água. Na água vale a reação Corrente (Raio) e o Gelo (congela a poça). Ao vencer, cai um baú raro | 2:30 |
| (d) Ponte e Ninho | Ponte de tábuas sobre o abismo (2 Aranhas sobem nela). Ninho: **Carrasco + 2 Afogados** com a ponte selada. Ao vencer, baú raro com Prata garantida (fonte "chefe") | 2:30 |
| Saque pesado | O **Badalo de Thessimor** no berço (só depois do Carrasco). Quem pega fica a 55% da velocidade; se cair, solta o Badalo no chão e qualquer um pega. O ninho desaba, os escombros caem no abismo e a Trilha do Desabamento abre | — |
| Subida | Volta pelo atalho até a corda com perseguição crescente (grupo a cada 13 s → 5 s em 2 min, de 2 Afogados a Guarda + 3 Afogados; até 9 vivos), surgindo atrás do carregador e às vezes à frente. Emboscada na clareira da trilha | 2:00 |
| Extração | No Pouso, **segurar** no guincho: 9 s sozinho, 1,7x mais rápido com 2 heróis (o progresso cai devagar se ninguém gira). O cesto sobe pela corda com a guilda; tela de resultado | 0:40 |

O piloto automático (`cena=corrida`, combate de mentira que mata rápido, velocidade 1,6x) termina a rota inteira
em 86 s de jogo e confere 19 gatilhos: **`PROBE TESTE OK`** (ouro 230, 5 relíquias, 37 inimigos, 5/5 baús,
Badalo trazido, segredo achado). Com o combate de verdade a conta acima dá de 10 a 15 minutos.

## API (fase.gd)

### Montar e rodar

```gdscript
const Fase = preload("res://fase/fase.gd")
var fase := Fase.new()
add_child(fase)                                   # antes de construir
fase.construir({"pc": pc, "lite": lite, "cam": cam})   # carrega res://fase/cache/terreno.res (ou gera, 2,5 s)
fase.fonte_reliquias = Callable(self, "sortear_reliquias")   # opcional (ver Ganchos)
fase.conceder_reliquia = Callable(self, "dar_reliquia")      # opcional
fase.iniciar_descida(herois, cam)                 # herois: Array de Node3D; o [0] é o do jogador
# todo quadro:
fase.atualizar(delta, herois)
if fase.fase in ["exploracao", "subida"]:
    cam.global_transform = fase.camera_jogo(heroi.global_position, delta)   # ou use só fase.camera_mira()
```

`fase.fase`: `descida` → `exploracao` → `subida` → `extraindo` → `resultado`. Durante `descida` e `extraindo`
a própria fase move os heróis e a câmera (cinemática). `fase.pular_descida()` corta a descida.

### Sinais (gatilhos)

| Sinal | Quando |
|---|---|
| `entrou_area(area_id, nome)` | o herói do jogador entrou numa área (`pouso`, `mata`, `ruina`, `poca`, `ninho`, `volta`) |
| `encontro_iniciado(encontro_id, onda, lista)` | **crie os inimigos**: `lista = [{tipo, pos: Vector3, yaw, surge: bool, chefe: bool}]`. `surge` = Afogado saindo do chão/da água (animação `surge`). Na subida, `encontro_id == "perseguicao"` |
| `encontro_concluido(encontro_id)` | última onda vencida (selos de arena caem, baús `apos` aparecem) |
| `bau_aberto(bau_id, tipo, ofertas, heroi)` | **mostre a escolha 1 de 3** (`ofertas` vem do gancho `fonte_reliquias`) |
| `reliquia_escolhida(bau_id, reliquia, heroi)` | depois de `escolher_reliquia` |
| `ouro_pego(qtd, total, pos)` | saco recolhido (automático a 1 m) |
| `placa_mudou(placa_id, afundada)` / `cofre_destrancado(bau_id)` | máquina em dupla da ruína |
| `segredo_aberto()` | a parede rachada caiu |
| `saque_pesado_pego(heroi)` / `saque_pesado_solto(heroi, pos)` | Badalo nas costas / no chão |
| `subida_iniciada()` | o Badalo saiu do berço: perseguição e atalho aberto (música `tensao`) |
| `chegou_na_corda(heroi)` | o carregador (ou qualquer herói na subida) chegou a 4,5 m da corda |
| `guincho_progresso(k)` | 0..1 enquanto giram |
| `descida_concluida()` / `extracao_concluida(resultado)` | fim das cinemáticas |
| `aviso(texto)` | frases curtas para o HUD ("Onda 2 de 3", "A saída se fechou!", "Uma passagem escondida!"…) |
| `perigo_ambiente(pos, raio, dano)` | v4: o cenário fere (estalactite da Poça caiu em `pos`). **Aplique** em quem estiver a menos de `raio` m, herói ou inimigo; a expedição usa herói `dano`, inimigo `dano x 3` (`expedicao.gd _ex_perigo`) |

### O que a frente de combate chama

| Função | Para quê |
|---|---|
| `registrar_abate(encontro_id, tipo)` | a cada inimigo morto (o id veio no `encontro_iniciado`); a fase conta e solta a próxima onda |
| `onda_vencida(encontro_id)` | atalho: declara a onda inteira vencida |
| `limitar(de, para, raio := 0.35) -> Vector3` | **colisão**: move deslizando pela beira do abismo, pelas cristas e pelos obstáculos (fungos, colunas, baús, berço, escombros, parede do segredo e o entulho ao norte dela, selos). Devolve a posição com a altura do chão |
| `altura(p) -> float`, `andavel(p, raio) -> bool`, `area_em(p) -> String` | chão, teste de passo e área |
| `na_agua(p) -> bool`, `poca_congelada() -> bool` | reações: Raio na água (Corrente), Gelo + Água |
| `congelar_poca(segundos)` | **Gelo + Água**: placa de gelo azul-gelo com rachaduras e cintilação, cresce da borda; degela sozinha |
| `eletrificar_poca(forca, origem)` | **Raio na água**: acende as linhas elétricas do shader da poça (decai sozinha) |
| `golpe_em(pos, raio, forca)` | golpes com área (`forca` 1 leve, 2 médio, 3 pesado); `forca >= 2` quebra a parede rachada do segredo; v4: qualquer golpe (`forca >= 1`) quebra as urnas (soltam ouro pelo `ouro_pego`) |
| `mult_velocidade(heroi) -> float` | 0,55 para quem carrega o Badalo |
| `soltar_pesado(pos)` | o carregador caiu: o Badalo fica no chão |

### Interação (botão de interagir do HUD)

| Função | Uso |
|---|---|
| `ponto_interacao(heroi) -> {tipo, id, texto, pode, pos}` | o que está ao alcance (baú, Badalo, guincho) e o texto do botão ("Abrir baú", "Trancado: pise nas duas placas", "Pegar o Badalo (pesado)", "Segure para girar o guincho") |
| `interagir(heroi)` | toque/aperto: abre baú ou pega o Badalo |
| `girar_guincho(heroi, delta) -> float` | chame **enquanto segura** perto da manivela; devolve o progresso |
| `escolher_reliquia(bau_id, indice, heroi) -> Dictionary` | depois da escolha 1 de 3 |
| `objetivo() -> {texto, pos}` | a próxima meta (seta do HUD / anel no minimapa) |

### Consultas para montar a luta e o HUD

- `spawns_de(encontro_id) -> {ondas: [[tipo, qtd]...], pontos: [Vector3], surge, arena, area}`
- `lista_baus() -> [{id, tipo, pos, area, fonte, garante, aberto, trancado, visivel, solta}]`
- `ponto_inicio(i) -> Vector3` (onde cada herói pousa), `estado_placas()`, `resultado()`
- Os dados crus (posições, ondas, raios, tabela de perseguição) estão em `dados.gd` (`AREAS`, `CAMINHOS`,
  `ENCONTROS`, `BAUS`, `SACOS`, `PLACAS`, `PERSEGUICAO`).

### Ganchos de relíquia (frente de combate)

```gdscript
# fonte: "bau" | "cofre" | "chefe" ; garantia: "" ou "prata" (baú do Carrasco)
func sortear_reliquias(heroi, fonte: String, garantia: String) -> Array:   # 3 ofertas {id, nome, raridade, materia, texto}
    return Sorteio.rolar_escolha(heroi, fonte)        # reliquias_design.md, 8.2
func dar_reliquia(heroi, oferta: Dictionary) -> void:
    heroi.cinto.conceder(oferta["id"], &"bau")        # reliquias_design.md, 8.3
```

Sem os ganchos, a fase sorteia de uma reserva de 12 Penduricalhos do `reliquias_design.md` (Gelo, Estalo, Água,
Brasa, Sal, Neutra), com Prata garantida no baú do chefe.

### Câmera, minimapa e resultado

- `camera_jogo(foco, delta, retrato) -> Transform3D`: a câmera 3/4 da demo (10,5 m, 48°) seguindo o foco.
- `camera_mira(foco, delta) -> Vector3`: só a mira presa aos limites da área (`limites_camera(area)`), com
  transição suave nas trocas e solta nos caminhos (o herói nunca sai do quadro; o limite puxa 40%).
- `criar_minimapa(tamanho) -> Control`: chão andável pintado pela cor da área, trilhas, baús, ouro, placas,
  Badalo, corda, heróis e o objetivo; áreas não visitadas ficam no escuro. (`planta = true` = mapa completo.)
- `criar_tela_resultado(res) -> Control`: ouro, tempo, inimigos por tipo, baús, Badalo, segredo e relíquias;
  sinal `continuar`.

## Cenário procedural (v4: ninho, água, Pouso, composição)

Sem Blender: as peças orgânicas saem de código (`organico.gd`) e de uma textura pintada em Python
(`ferramentas/texturas_organicas.py` → `assets/tex/cen_casca_m.png` e `_n_m`). Material `shaders/organico.gdshader`:
uma chamada por malha, com a matéria escolhida por `COLOR.a` (casca, madeira, metal pintado, tinta).

| Arquivo | O que monta | Chamado de |
|---|---|---|
| `organico.gd` | `Malha` (tubo, torno, esfera deformada, caixa), osso, costela, crânio, chifre, `mat_organico`, `mat_cristal` | — |
| `ninho_proc.gd` | o ninho do Carrasco: leito, galhos, ossos, crânios em estacas, crânio de fera, cepo com machado. **O anel colide** (`colisao_anel`: círculos no trecho de parede) e tem vãos pisados nas entradas: ponte, Trilha, berço, baú do chefe, saco e os pontos de entrada dos inimigos do chefe (`entradas`); `no_anel(rel)` é o filtro de grama | `montar_ninho` |
| `acampamento.gd` | o Pouso: fogueira (chama, brasas, poça de luz contida), sacos de dormir, caixotes, barris, rolo de corda, placa das rotas; `cesto(pc)` = cesto de vime da subida (argola em y = 2,25) | `montar_pouso` |
| `composicao.gd` | `enriquecer` (pré-passo no espalho: pedregulhos, montes da guilda, entulho, colônias, pendentes) e `montar` (cristais com halo e luz fria, estalagmites) | `preparar_filtros` / `montar_composicao` |
| `mata_proc.gd` | Mata e Trilha: troncos caídos, tocos, raízes, restos de um aventureiro, carga espalhada, postes tombados, rachas acesas | `Composicao.montar` |
| `interativos.gd` | **urnas** (Ruína 4, Ninho 2; quebram com qualquer golpe de `golpe_em`, força ≥ 1, soltam 6 a 14 de ouro) e **estalactites** na luta `poca_ondas` (a cada 4,5 a 7,5 s perto de um herói: aviso de 1,3 s com sombra e anel magenta numa grade que acompanha o relevo e deita a grama, `perigo_ambiente` no impacto) | `montar_composicao`; passo em `_poca_passo`; golpe em `golpe_em` |

- Água da Poça (`montar_agua`): a profundidade real do terreno vai numa textura R8 (`_tex_profundidade`) para o
  `fx_agua` (margem, espuma, raso) e o `gelo_poca` (mesma margem); `queda` e `cortina` dão a correnteza e o reflexo
  da cascata.
- `preparar_filtros` registra `_ocupado_frente_ninho` (anel do ninho + grade de 2 m com o acampamento e a
  composição) em `filtros_chao`: a grama não nasce sobre essas peças.
- O pré-passo copia `ter.espalho` antes de acrescentar (o cache pode seguir vivo entre corridas).

## Desempenho (iPhone)

- **Cache**: o terreno (campo de distância 0,5 m, altura, 35 blocos de malha de 16 m e o espalhamento das peças)
  é gerado uma vez e salvo em `fase/cache/terreno.res` (950 KB). O jogo só carrega.
- **Streaming por área**: cada área é um `Node3D` próprio; ficam ligadas a área atual e as vizinhas do grafo
  (`AREAS[*].viz`), as outras saem do render e do processo. O chão some por distância (60 m iPhone / 78 m PC).
- **Peças em MultiMesh** por área e categoria (rochas, fungos, cogumelos, grama, flores, pendentes, lajes,
  colunas, postes): ~1 chamada cada.
- **Grama**: PC com LOD (touceira cheia até 24 m, econômica depois, blocos de 10 m); iPhone só a econômica,
  some aos 34 m, metade no modo `lite`. Flores, cogumelos e pedriscos somem aos 30 m (40 no PC).
- **Luz pintada**: as 6 lanternas mais perto viram poças de luz quente (`lq4..lq9`) e as 4 colônias de cogumelos
  mais perto, poças de luz fria (`lb0..lb3`) — sem luzes reais no iPhone.
- Chamadas de desenho medidas (Compatibility, renderizador da demo): **iPhone 89 a 121** em todas as capturas
  (4 heróis e 2 a 4 inimigos na tela, descida incluída); PC 181 a 297 (sombras do sol, glow e luzes próprias
  dos heróis ligadas). A planta inteira, sem corte por distância: 448.

## Integração na demo (passo a passo)

1. Copiar `fase/proj/fase/` para `demo/fase/` (código, `glb/`, `cache/`).
2. `export_presets.cfg`: incluir `fase/glb/*.glb` no `include_filter`.
3. Trocar `demo/assets/glb/` pelos GLB da entrega dos heróis e inimigos (o Clérigo novo).
4. **Não** chamar `Fase.registrar_globais()` na demo: o `main.gd` da demo e o `fx.gd` já registram os globais.
   A fase usa `lq4..lq9` e `lb0..lb3` (os `lq0..lq3` continuam das lanternas de cinto dos heróis).
5. No `jogo.gd`: trocar `mundo.construir()` pela fase; `limitar()` do herói e da IA → `fase.limitar()`;
   `chao()` → `fase.altura()`; ligar `encontro_iniciado` ao `novo_bicho`/`surgir` e chamar `registrar_abate` em
   `morrer()`; o botão de interagir (o antigo "Passar", que saiu) chama `interagir` / `girar_guincho`;
   `golpe_em` nos golpes médios e pesados; Gelo na água → `congelar_poca`, Raio na água → `eletrificar_poca`.
6. O som usa o autoload `Som` se existir (`ui_confirmar`, `prumo_recepcao`, `aterrissagem_pesada`,
   `chefe_rugido`, `osso_quebra`, `guarda_bloqueio`, `stinger_vitoria`; músicas `exploracao` e `tensao`).

## Entregas desta pasta

- `mapa.png` — planta de cima (render ortográfico do andar + camada da planta): áreas, caminhos, baús, ouro,
  placas, Badalo, gatilhos e entradas dos encontros, selos de arena, escombros, parede do segredo e a rota da subida.
- `areas/` — para cada área (mata, ruína, poça, ninho), 4 capturas: PC vista geral, PC câmera de jogo (com HUD e
  minimapa), iPhone vista geral, iPhone câmera de jogo; e a folha `<area>.png` com as quatro.
- `descida.png` — a cinemática da descida (6 quadros, nível PC); `descida_iphone.png` — o pouso no nível iPhone. `subida.png` — fuga com o Badalo, o cesto subindo e a tela de resultado.
- `poca_gelo.png` — a poça congelada (Gelo + Água). `poca_raio.png` — Raio na água (`eletrificar_poca`).
- `linha_do_tempo.txt` — os gatilhos disparados no teste completo (`cena=corrida`).

## O que ainda falta

- O combate de verdade (vem da outra frente): aqui os inimigos são pedidos e contados, a luta não acontece.
- A escolha 1 de 3 não tem UI própria no módulo (o sinal `bau_aberto` entrega as ofertas para o HUD da demo).
- A água da poça é o shader da demo (escuro, reflexos); a poça congelada é nova.
- Ainda não há variação procedural do andar: a planta é fixa (`dados.gd`).
