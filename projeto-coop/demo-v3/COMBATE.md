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

## Habilidades (dano em "golpes": golpe leve = 1; vida de Afogado = 8)

| Classe | Tecla | Habilidade | Recarga | O que faz | Impacto (nível, hit-stop, tremor, câm. lenta) |
|---|---|---|---|---|---|
| Cavaleiro | K | **Pancada de Escudo** | 2,5 s | avança até encostar, 3 de dano no arco de 1,7 m, atordoa 1 s, empurra 1,1 m | pesado, 10, 0,62, 12 |
| Cavaleiro | L | **Investida** | 5 s | arranca 4,2 m atravessando; cada inimigo leva 2, é jogado para o lado e atordoado; armadura durante | médio, 4, 0,26, — |
| Cavaleiro | U | **Grito de Guerra** | 10 s | provoca os inimigos a 6 m por 4 s (o alvo vira o Cavaleiro), empurra quem está colado, ARMADURA 4 s (dano pela metade, sem recuo) | médio, 6, 0,45, — |
| Arqueira | K | **Tiro Carregado** | 3 s | 3 de dano, atravessa +1 na linha, empurra 1 m | pesado, 8, 0,55, 12 |
| Arqueira | L | **Flecha de Gelo** | 5 s | mira inimigos E aliados. Inimigo: Gelo (molhado/na água -> CONGELA 2 s; seco -> gelado/lento, a 2ª congela). Aliado: **CASCA DE GELO** 3 s (absorve 4, imune ao raio da Corrente) | médio, 4, 0,2, — |
| Arqueira | U | **Salto e Chuva** | 7 s | pula 2,6 m para trás invulnerável e atira para o alto; 7 flechas caem em 1,8 m em volta do alvo (1 de dano cada) | leve por flecha |
| Maga | K | **Arco Voltaico** | 5 s | seco: 2 de dano em 2,6 m. Na poça: **a Corrente** em 4,4 m (molha, atordoa 50 q); aliados na água sem Casca levam 1; gelo no chão estilhaça | pesado, 10, 0,7, 16 |
| Maga | L | **Corrente em Cadeia** | 4 s | o raio salta até 4 vezes (3,5 m), 2 de dano caindo 20% por salto; molhado -> Corrente, **congelado -> Estilhaço** | médio, 4, 0,28, — |
| Maga | U | **Lampejo** | 3,3 s | teleporte de 3,6 m para o direcional (invulnerável); deixa uma faísca que estoura em 0,6 s (2 de dano em 1,4 m, Estalo) | médio, 5, 0,3, — |
| Clérigo | K | **Esmagamento** | 3,5 s | segura a maça no alto, pula e desce: 4 no alvo, 3 em 1,6 m, atordoa 1 s, consagra o chão, estilhaça congelado | pesado, 9, 0,62, 10 |
| Clérigo | L | **Bênção** | 8 s | cura 3 a 2,8 m, levanta caídos, empurra inimigos, consagra o chão | pesado, 8, 0,55, 12 |
| Clérigo | U | **Martelo Sagrado** | 9 s | um martelo de luz cai do céu 1 s depois no alvo (até 7,5 m): 5 de dano em 1,8 m, atordoa 70 q; o Clérigo só trava a invocação | pesado, 12, 0,8, 16 |

Clipes próprios (compostos no rig por `anim_habilidades.gd`, folha em `combate_capturas/poses_habilidades.png`):
`esquiva` (todos), `investida`, `grito`, `tiro_gelo`, `salto_tras`, `cadeia`, `lampejo`, `esmagamento`, `invocar`.
Pancada, Tiro Carregado, Arco Voltaico e Bênção usam os clipes de origem.

Aliados de IA usam as mesmas habilidades por situação (Cavaleiro grita com 3+ inimigos perto; Arqueira põe Casca de
Gelo na Maga que está na água; Maga solta a Corrente na poça; Clérigo abençoa quem está ferido) com recarga 1,6x.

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
  Olho de Carrasco (crítico em congelado/preso/atordoado), Manto de Vigia (Bênção dá escudo), Pedra de Raio (golpe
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
`foto=nome`, `fim`). Roteiros e capturas em `../combate_capturas/`:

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
