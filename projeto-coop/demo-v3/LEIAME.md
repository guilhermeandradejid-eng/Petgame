# Plumbdeep v3 — demo jogável

Treino da Guilda do Prumo na Poça sob a Cascata: você escolhe um dos quatro heróis e os outros três lutam ao seu
lado com IA simples (co-op), contra ondas de Afogados (comum), Iscas (suporte) e o Guarda Afundado (elite).

## Como abrir

- **iPhone (Safari) ou PC (Chrome, Edge, Firefox, Safari):** abra a página publicada da pasta `demo_web/`, espere a
  barra encher (cerca de 50 MB na primeira vez) e toque em **Tocar para começar**. O toque libera o som e, onde o
  navegador deixa, a tela cheia. No iPhone, o Safari não deixa o jogo em tela cheia; para esconder as barras use
  Compartilhar → Adicionar à Tela de Início. O jogo funciona em pé e deitado (deitado é melhor).
- **Godot 4.7.2 (editor):** abra a pasta deste projeto (a que tem `project.godot`) e aperte F5. Sem argumentos o
  projeto abre a demo. Argumentos de teste: `-- auto=1` (todos os heróis na IA), `-- q=0` (qualidade baixa),
  `-- heroi=0..3`.
- Gerar a página: `Projeto → Exportar → Web` (preset já configurado, template sem threads) e depois
  `python3 web/empacotar.py` (gzip -9 do .wasm e do .pck em partes .bin de até 14 MB e o `index.html` próprio).

## Controles

| Ação | Toque | Teclado | Controle |
|---|---|---|---|
| Andar | joystick virtual (metade esquerda; empurrar até a borda corre) | WASD / setas (Shift corre) | analógico esquerdo (gatilho direito corre) |
| Ataque (combo de 3) | botão grande **Ataque** | J | X / Quadrado |
| Habilidade (especial) | **Habilidade** (o anel mostra a recarga) | K | Y / Triângulo |
| Esquiva (invulnerável) | **Esquiva** | Espaço | B / Círculo |
| Passar o Prumo / pedir | **Passar** (vira **Pedir** quando outro está com ele) | L | A / X |
| Flecha de resina (só Arqueira) | **Resina** | I | RB |
| Bloqueio (só Cavaleiro) | — (parado de frente ele bloqueia sozinho) | B | LB |
| Trocar classe | menu de pausa | 1, 2, 3, 4 | — |
| Pausa | botão no canto superior direito | Esc ou P | Start |
| Mostrar FPS | menu de pausa | F | — |

Combo: aperte Ataque de novo logo depois do golpe (janela de cancelamento) para seguir o combo; o ritmo é
curto-curto-longo e o terceiro golpe é o mais pesado do combo.

## O que testar

1. **Tela inicial:** os quatro heróis em idle (respiração, microgestos, lanternas no cinto). Toque num botão para
   escolher; a câmera aproxima e o jogo começa. A classe pode ser trocada a qualquer hora no menu de pausa.
2. **Ritmo e peso de cada classe** (o mais importante desta rodada):
   - Cavaleiro: corte, revés, golpe descendente (antecipação longa, pés plantados). Habilidade: pancada de escudo
     com investida curta e empurrão forte.
   - Arqueira: tiros rápidos (puxar, soltar, recuo do arco). Habilidade: tiro carregado com pausa no pico.
     Resina: flecha de Visgo num aliado.
   - Maga: faíscas do cristal do cajado. Habilidade: Arco Voltaico; dentro da poça vira **a Corrente**.
   - Clérigo: maçadas com a cabeça da maça atrasando; o terceiro é o esmagamento. Habilidade: Bênção (círculo
     consagrado, cura, levanta caídos, empurra inimigos).
3. **Hierarquia de impacto** (feedback da prévia): os golpes básicos agora são leves e rápidos; o grande impacto
   ficou só para as habilidades e para a Corrente. Veja a tabela abaixo.
4. **Interação-assinatura:** com a Arqueira, aplique a Resina num aliado que está na água (ou deixe a IA fazer:
   ela protege a Maga e você). Depois, com a Maga dentro da poça, use o Arco Voltaico: a Corrente corre pela água e
   eletrocuta os inimigos molhados; quem está com Visgo aparece como **Isolado!** e não toma dano; quem está na
   água sem Visgo toma dano ("sem Visgo!").
5. **Passar o Prumo:** o item da guilda voa num arco até o companheiro mais perto (na direção para onde você olha);
   ele vira, pega no alto e crava no chão, empurrando os inimigos em volta.
6. **Inimigos:** surgem da água com poeira e respingo, telegrafam (brilho magenta e marca no chão crescendo),
   atacam, apanham com flash, achatamento e knockback, e morrem desfeitos. A Isca pulsa e enfurece/cura os Afogados
   perto (mate-a primeiro). O Guarda Afundado perde o elmo e a ombreira ao morrer; esquive da pancada dele.
7. **Vida e reviver:** a barra do grupo fica no alto à esquerda. Herói caído ganha um anel dourado no chão; fique
   perto dele para levantá-lo (os companheiros de IA fazem isso também). Se todos caírem, a onda recomeça.
8. **Som:** golpes, impactos, passos (pedra/água), ambiente da caverna (cascata, goteiras, lanternas, fungos),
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
| Prumo cravado (recepção) | pesado | 6 | 0,45 | 0,03 | — | 0,9 | poeira e empurrão em volta |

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
- A IA dos companheiros é simples (segue, ataca, levanta caídos, usa resina e habilidades em situações óbvias).
- Os personagens ainda são os da v3; as pendências de arte (pescoço, rosto, simplificação low poly) estão em
  `PENDENCIAS.md` e ficam para a próxima rodada.

## Pacote web (`demo_web/`)

| Arquivo | Tamanho |
|---|---|
| `index.html` (página própria: barra de progresso, "Tocar para começar", fetch interceptado, aviso de perda de WebGL) | 0,01 MB |
| `godot.js` | 0,28 MB |
| `godot.audio.worklet.js`, `godot.audio.position.worklet.js` | 0,01 MB |
| `wasm.gz.0.bin` (godot.wasm de 39,5 MB em gzip) | 10,05 MB |
| `pck.gz.0.bin`, `pck.gz.1.bin`, `pck.gz.2.bin` (godot.pck de 73,5 MB em gzip, partes de até 14 MB) | 14,00 + 14,00 + 11,16 MB |
| **Total** | **49,5 MB** |

Servir como página estática comum (não precisa de cabeçalhos especiais). As partes `.bin` são baixadas, juntadas e
descomprimidas no navegador (DecompressionStream, Safari 16.4+ / Chrome 80+).

## Teste automático feito

Servidor local (`python3 -m http.server`) + Chromium do Playwright sem GPU (SwiftShader), roteiro em
`web/teste_web.js`. Capturas em `demo_web_capturas/`.

- iPhone (390x844, móvel, toque): carrega, mostra a tela de escolha, toque no Cavaleiro, joystick (o herói anda e
  para), três toques em Ataque (golpes `espada1` e `espada2`, nível leve, hit-stop 2), Habilidade, Esquiva, Passar e
  Pausa registrados; a qualidade baixa é escolhida sozinha no iPhone. Sem erros no console.
- PC (1280x720, mouse e teclado): clique na Maga, D anda, J ataca, K Arco Voltaico (círculo rúnico), Espaço, Esc
  abre a pausa. Sem erros no console.
- O console mostra linhas `HUD ...` e `JOGADOR ...` (entrada e golpes do jogador) usadas pelo teste.
