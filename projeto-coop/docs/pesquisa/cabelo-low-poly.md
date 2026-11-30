# Cabelo em personagens low poly estilizados (chibi/anime, textura pintada à mão)

Pesquisa feita em 30/11/2026. Foco: cabelo de jogos mobile e de RPGs de ação estilizados (Genshin Impact, Guilty Gear Xrd, chibis com textura pintada), gerado **por código** no Blender (bpy) para o pipeline do PlumbDeep v3.

> **Limite desta pesquisa:** nesta sessão só a busca web funcionou. A leitura direta de páginas foi bloqueada pela rede (80.lv e blendernation.com não resolvem). As técnicas abaixo vêm dos trechos que a busca devolveu e da prática de produção que já conheço. A seção "Fontes" separa as duas origens. Onde uma afirmação não tem link, ela vem da prática do ofício, e não de uma fonte lida nesta sessão.

---

## 0. Resumo em uma tela

1. **Cabelo low poly não é feito de fios. É feito de massas.** Primeiro vem a forma grande, que é a silhueta. Depois as mechas médias (tufos/clumps). Por último, poucos detalhes pequenos.
2. Cada mecha é um **tubo achatado com seção em lente** que afina até a ponta (taper) e segue uma **curva em S suave**. Ela nasce **enterrada** numa "calota" de cabelo que cobre o crânio.
3. As camadas têm ordem fixa: **calota → nuca → laterais → coroa/topo → franja**. Elas se sobrepõem como telhas, e é a sobreposição que dá profundidade.
4. A **UV de cada mecha** é aberta como uma faixa: V vai da raiz (0) à ponta (1) e U atravessa a largura. Todas as mechas são **empilhadas na mesma faixa de textura**. Uma textura pequena (256–512 px) serve para o cabelo inteiro.
5. A pintura usa **degradê raiz escura → ponta clara**, uma **faixa de brilho em anel** (angel ring) em zigue-zague, bordas laterais escurecidas (oclusão entre tufos) e um **contorno de cor mais escura e saturada**, nunca preto.
6. No jogo: shader **toon/unlit com rampa de 2 a 3 tons**, rim light, brilho anisotrópico falso (pintado ou com deslocamento de UV) e **contorno por casca invertida**. As **normais são transferidas de uma forma simples** (esfera ou cápsula) para a luz não ficar picotada.
7. Na animação, **1 a 3 ossos com mola por mecha longa**. Mecha curta não recebe osso próprio e segue o osso da cabeça.

---

## 1. Modelagem

### 1.1 Hierarquia de formas: grande, médio e pequeno
- O guia de cabelo do CG Cookie divide o penteado em **formas grandes** (as massas da silhueta), **formas médias** (tufos e mechas principais) e **detalhe pequeno**, e manda trabalhar nessa ordem. [CG Cookie](https://cgcookie.com/articles/how-to-model-hair-in-blender)
- No workflow de cabelo esculpido do 80.lv, a referência é quebrada em blocos para **testar forma e silhueta antes do detalhe**. [80.lv – guia de cabelo estilizado no ZBrush](https://80.lv/articles/guide-sculpting-stylized-hair-in-zbrush/)
- O treinamento do Blender Studio avisa que mechas feitas com curvas tendem a ficar **duras e cortadas demais**. A solução é **sobrepor mais as mechas e variar fluxo, largura e espessura**. [Blender Studio – Stylized Character Workflow](https://studio.blender.org/training/stylized-character-workflow/5d3a1c874980f083715e40f4)

**Na prática, para um chibi:**
| Camada | O que é | Mechas típicas |
|---|---|---|
| Calota (casca base) | Esfera deformada que cobre o crânio, 1–2 cm acima da pele, e esconde a careca entre as mechas | 1 malha, cerca de 80–200 tris |
| Nuca | Mechas que descem atrás, curtas ou longas | 3–6 |
| Laterais | Saem acima da orelha e emolduram o rosto | 2–4 de cada lado |
| Coroa/topo | Saem do redemoinho e caem para todos os lados | 5–10 |
| Franja | Na testa. Define o personagem | 3–7 (sempre ímpar e assimétrico) |
| Acentos | Antena (ahoge), mecha solta, rabo, coque | 0–3 |

**Total:** 15–30 mechas. Em mobile, de **400 a 1500 triângulos** para o cabelo de um chibi. Esse número é estimativa de produção: os packs "anime hair low poly" do CGTrader ficam nessa ordem ([exemplo](https://cgtrader.com/3d-models/character/woman/anime-hair-pack-20models-low-poly)).

### 1.2 Raiz e redemoinho
- Escolha **um ponto de redemoinho** atrás do topo da cabeça (no chibi, cerca de 20–30° atrás do zênite).
- As mechas da coroa saem desse ponto em **leque radial**. A franja sai de uma **linha de risca** (reta ou de lado) que vai do redemoinho à testa.
- A raiz fica **enterrada na calota**, 2–4 mm para dentro. Assim nunca aparece um "toco" com a ponta para cima.

### 1.3 Forma de cada mecha
- **Caminho em S suave:** a mecha sai da raiz **para cima e para fora** (o lift, ou volume), cai e, perto da ponta, curva **para dentro** ou para o lado. Sem o lift, o cabelo fica "colado" como um capacete. Sem a curva para dentro, vira espinho.
- **Perfil de largura (taper):** começa a ~80% da largura máxima na raiz, atinge o pico a 25–35% do comprimento e afina até ~5% na ponta. A curva de afinamento é exponencial: a ponta afina mais rápido no final.
- **Seção:** uma **lente assimétrica**, com o topo convexo (mais alto) e a base quase chata ou levemente côncava, que encaixa na mecha de baixo. A proporção espessura/largura fica entre **0,35 e 0,6**. Um cilindro (proporção 1,0) dá cara de macarrão.
- **Torção:** uma leve torção ao longo do comprimento (10–30°) quebra a repetição.
- **Ponta:** fechada num vértice, um pouco para fora da última seção.

### 1.4 Mecha grossa ou card?
| | Mecha volumétrica (tubo achatado) | Card (plano com textura alfa) |
|---|---|---|
| Estilo | Chibi, anime "sólido", Genshin, Guilty Gear | Realista/semi-realista, fios soltos |
| Contorno por casca | **Funciona** (tem volume) | Não funciona (é um plano sem volume) |
| Alfa / ordenação | Não precisa | Precisa de alpha test/blend e dá problema de ordem |
| Custo | 8–14 vértices por anel × 6–12 anéis | 4–20 tris por card, mas muitas camadas |
- Os artigos do 80.lv sobre cabelo de jogo realista descrevem cards com truques de shader para economizar desempenho. [80.lv – técnicas de cabelo para jogos](https://80.lv/articles/techniques-for-game-character-hair-creation), [80.lv – cabelo real-time](https://80.lv/articles/creating-hair-for-real-time-game-characters/)
- **Para chibi com textura pintada, a recomendação é a mecha volumétrica.** Cards ficam só para fiapos soltos opcionais na franja.

### 1.5 Silhueta e como evitar o visual de espinhos aleatórios
Causas do "ouriço" e as correções:
1. **Mechas todas iguais.** Varie largura (±30%), comprimento (±25%) e espessura. Use **3 tamanhos**: grande, médio e pequeno, na proporção 1 grande : 2 médias : 1 pequena.
2. **Direções aleatórias.** Todas as mechas seguem **um campo de fluxo único** (radial a partir do redemoinho, mais a gravidade). A variação é **pequena e coerente**, como ruído suave, nunca um sorteio independente para cada mecha.
3. **Pontas retas saindo da cabeça.** Toda ponta curva **para dentro ou para baixo**. Só a antena (ahoge) e 1 ou 2 mechas de acento podem apontar para fora.
4. **Espaçamento uniforme.** Agrupe em **clumps**: 2–3 mechas vizinhas juntam as pontas (convergem), com um vão maior entre os grupos.
5. **Silhueta testada só de frente.** Confira de frente, de perfil, de 3/4 e **por cima**, que é a câmera isométrica do jogo. Renderize uma silhueta preta chapada (emission preto sobre fundo branco).
6. **Pontas que cruzam o rosto.** A franja termina **acima dos olhos** ou entre eles, sem tapar a íris na câmera do jogo.

A Tripo3D, num guia de topologia para tufos estilizados, recomenda **mais geometria onde a silhueta curva muito** (as pontas) e polígonos largos nos planos chatos. [Tripo3D – topologia de tufos](https://www.tripo3d.ai/blog/explore/smart-mesh-topology-for-stylized-hair-clumps)

### 1.6 Interseção e normais
- aVersionOfReality (BlenderNPR) mostra que o cabelo de curvas **se cruza e estraga normais e UV**. A solução dele é **modelar plano e dobrar sobre a cabeça com modificadores**. Ele também lembra que em toon, **normal é tudo**: a rampa expõe qualquer defeito. [BlenderNation – flat modeling anime hair](https://www.blendernation.com/2020/02/01/flat-modeling-anime-hair/), [entrevista na Blender Secrets](https://blendersecrets.squarespace.com/secrets/artist-interview-ascalon-aversionofreality-on-blendernpr-geometry-nodes-ai-and-more)
- O Guilty Gear Xrd **assa as normais do cabelo a partir de uma forma proxy**, como meia cápsula no cabelo da Ramlethal. Assim a sombra toon cai como uma massa só, e não mecha por mecha. [Polycount – discussão do GDC Xrd](https://polycount.com/discussion/comment/2187341), [GDC Vault – GuiltyGearXrd's Art Style](https://gdcvault.com/play/1022031/GuiltyGearXrd-s-Art-Style-The), [slides do Motomura](https://www.ggxrd.com/Motomura_Junya_GuiltyGearXrd.pdf)
- Em cards e planos, a documentação da CryEngine e uma dica no GameDev.net mandam **copiar as normais de uma superfície base**. [CryEngine – Hair Shader](https://cryengine.com/docs/static/engines/cryengine-3/categories/1114113/pages/15010972), [GameDev.net – dica de normais](https://code3d.gamedev.net/blogs/entry/2269410-3-tips-one-for-low-pol-hairfoliage-two-for-unity)
- **No Blender:** use o modificador *Data Transfer* (Custom Normals, *Nearest Face Interpolated*) a partir de uma esfera ou elipsoide um pouco maior que a calota, com fator de mistura entre 0,6 e 1,0.

---

## 2. Topologia e UV

### 2.1 Topologia de cada mecha
- **Anéis ao longo do comprimento:** 6–12, mais densos onde a curva dobra e na ponta.
- **Vértices por anel:** 6–10 no mobile (no PlumbDeep, a `secao_lente(n=14)` já é o limite alto). A ponta fecha num vértice e a raiz num leque escondido na calota.
- Mantenha as faces em **quads** ao longo da mecha, porque elas deformam melhor com ossos.

### 2.2 UV para pintar o degradê raiz → ponta
- Usar a UV da curva exige marcar **"Use UV for Mapping"** no Blender, porque a curva não gera UV aproveitável por padrão. [ArtStation – tutorial de cabelo com curvas](https://pancake_manicure.artstation.com/projects/PmmLgL)
- O Hair Tool (Jose Conseco) repete a UV ao longo do comprimento do card (UV tiling). [Hair Tool – perfis](https://joseconseco.github.io/HairTool_3_Documentation/hair_profiles)
- **Esquema recomendado, que é o que vamos gerar por código:**
  - **V = comprimento normalizado** (0 na raiz, 1 na ponta), pelo comprimento de arco e não pelo índice do anel.
  - **U = ângulo em volta da seção**, de 0 a 1. Corte a costura na **base** da mecha, o lado escondido.
  - Assim, **um único "tile" de textura serve para todas as mechas**: todas as UVs empilham na mesma região. Para variar, faça 2–4 variações (faixas) e sorteie por mecha.
- **Densidade:** como as mechas são empilhadas, a resolução efetiva é a da textura inteira. Uma faixa de 128×512 px (U×V) já dá um brilho nítido num chibi que ocupa 200 px na tela.
- **2ª UV para o anel de brilho:** o Unity Toon Shader projeta o Angel Ring numa **segunda UV** (ou pela câmera) e multiplica textura × cor. [Unity Toon Shader – Angel Ring](https://docs.unity3d.com/Packages/com.unity.toonshader@0.13/manual/AngelRing.html). O Anime Shading Plus usa o canal R de uma máscara na uv2. [Anime Shading Plus – ring highlight](https://erichu33.github.io/ASPDocs/en/articles/shader-properties-references/hair-ring-highlight.html)
  - **UV2 = projeção cilíndrica em volta da cabeça** (U = azimute, V = altura). Pinte um anel horizontal nessa UV2 e ele fica contínuo entre todas as mechas, como no anime.

---

## 3. Pintura (256 a 1024 px)

### 3.1 Camadas, de baixo para cima
1. **Cor base** em degradê de 3 paradas: raiz (escura, ~0,55× do valor, um pouco mais saturada e com o matiz puxado para frio ou roxo), meio (cor do personagem) e ponta (mais clara, ~1,15×, com o matiz puxado para quente). A ponta pode **perder saturação** em cabelo loiro ou branco.
2. **Oclusão lateral:** escureça as **bordas em U**, onde a mecha encosta na vizinha. Use uma função como `1 - k*(1-sin(pi*u))^p`, com k 0,25–0,4.
3. **Oclusão de raiz:** os primeiros 15–20% de V escurecem mais.
4. **Estrias de fio:** 3–6 linhas finas, mais escuras e mais claras, **ao longo de V** com ruído baixo. Elas **seguem o fluxo** e nunca o cruzam. O Blender Artists avisa que fio cruzando a direção da massa quebra a ilusão. [Blender Artists](https://blenderartists.org/t/need-help-with-polygon-hair-maps/537413). Uma dica de pintura do Muddy Colors manda pensar em **tendrils** (mechas finas) e não em fios individuais, e evitar traços regulares. [Muddy Colors](https://muddycolors.com/?p=4114)
5. **Faixa de brilho (angel ring):** uma banda em **V ≈ 0,25–0,40** (na UV1, por mecha) ou numa altura fixa da cabeça (na UV2). A borda é **serrilhada em zigue-zague** (dentes em forma de V que apontam para a ponta) e a cor é clara, quente e de baixa saturação. A largura é 5–8% de V. A documentação do Unity Toon Shader descreve pintar um mapa escuro com bordas claras em V. [Unity Toon Shader – Angel Ring](https://docs.unity3d.com/Packages/com.unity.toonshader@0.13/manual/AngelRing.html)
6. **Pontas:** os últimos 10% podem receber um toque de **luz refletida** (cor complementar suave) ou um clareamento. Uma dica de pintura 2D faz o "fade" das pontas sobre a cor base. [DeviantArt – Painting Hair](https://www.deviantart.com/sheridan-j/art/Painting-Hair-Part-3-Texture-215844364)
7. **Contorno pintado (opcional):** uma linha de 1–2 px na borda U (a silhueta da mecha), na cor **raiz × 0,6, mais saturada**. Use **nunca preto puro**.

### 3.2 Como o Genshin faz
- Pela engenharia reversa da comunidade, as marcas de brilho do cabelo são **pintadas na textura** e servem também de **máscara para um especular** em tempo real. Um *lightmap* RGBA guarda as máscaras: R = especular, B = limiar do especular e A = ID de material, que escolhe a linha da rampa. [bjayers – Recriando o shader do Genshin no Blender](https://bjayers.artstation.com/blog/category/5), [HoyoToon wiki](https://github.com/Melioli/HoyoToon/wiki/Using-the-Genshin-Shader), [Juejin – análise do shader (chinês)](https://juejin.cn/post/7207631397094948920), [URPSimpleGenshinShaders](https://github.com/NoiRC256/URPSimpleGenshinShaders)
- Versões mais novas trocaram o brilho pintado por **especular anisotrópico Kajiya-Kay**. O Galacean também implementa o anel duplo com Kajiya-Kay. [tianc377 – Stylized Character Rendering](https://tianc377.github.io/posts/StylizedCharacterRendering), [Galacean – hair shader](https://galacean.antgroup.com/engine/en/docs/graphics/material/builtinShaders/digitalHuman/hair)

### 3.3 Resolução
| Uso | Textura do cabelo |
|---|---|
| Mobile, chibi pequeno na tela (isométrico) | **256×256** (faixa de 64×256 por variação) |
| Retrato e close de diálogo | 512×512 |
| Herói principal, PC | 1024×1024 (com folga) |
- Pinte em 2× e reduza com *Lanczos*. O brilho serrilhado fica limpo.
- **Use paleta fechada:** 4 a 6 cores por cabelo (sombra profunda, sombra, base, luz, brilho e contorno). Assim fica coerente com a `paleta.py` do projeto.

---

## 4. Shading no jogo

1. **Toon com rampa:** `N·L` passa por uma rampa de 2 a 3 degraus com borda macia (smoothstep de largura 0,02–0,08), multiplicada pela textura pintada. Num mobile muito simples dá para usar **unlit com a textura**, onde a luz já está pintada, mais um rim.
2. **Normais suavizadas** (seção 1.6): sem isso a rampa recorta cada mecha separadamente.
3. **Rim light:** `pow(1 - N·V, 3–5)`, limiarizado e somado só no lado da luz. Na cor, use a luz do cenário.
4. **Especular anisotrópico falso.** Há três opções, em ordem de custo:
   - (a) **Pintado na textura** (anel fixo). Custa zero, mas não se move com a luz.
   - (b) **Pintado e deslocado:** desloque o V da máscara do anel por `offset = (N·H)*0,1` ou pela altura da câmera. O anel "escorrega" quando o personagem gira. O Unity Toon Shader tem Offset U/V para o anel e um modo fixo na câmera. [Unity Toon Shader – Angel Ring](https://docs.unity3d.com/Packages/com.unity.toonshader@0.13/manual/AngelRing.html)
   - (c) **Kajiya-Kay:** `spec = pow(sqrt(1 - dot(T,H)^2), expoente)`, com T = tangente ao longo de V, deslocada pela normal (shift por um mapa de ruído). Depois limiarize para ficar toon. [Galacean](https://galacean.antgroup.com/engine/en/docs/graphics/material/builtinShaders/digitalHuman/hair)
   - O artigo do 80.lv sobre pintura com shaders do Blender usa reflexão anisotrópica em cards de cabelo pintados, com cada card na mesma direção. [80.lv – pintura + shaders no Blender](https://80.lv/articles/how-to-enhance-hand-painting-with-blender-shaders-for-stylized-character-art)
5. **Contorno por casca invertida:** duplique a malha, empurre os vértices pela normal **suavizada** (não pela facetada) e renderize só as faces de trás (cull front), com cor de contorno. O Guilty Gear Xrd usa exatamente isso e controla a **espessura por cor de vértice**. Segundo usuários de fórum, também usa um z-offset para simplificar o contorno em cabelo e detalhes pequenos. A técnica **não resolve linhas internas**. [slides do Motomura](https://www.ggxrd.com/Motomura_Junya_GuiltyGearXrd.pdf), [Guilty Gear Toon Line Control](https://docswell.com/s/ASW_Academy/5LVY67-GG-Toonline-Eng), [NeoGAF – resumo GDC](https://www.neogaf.com/threads/gdc-how-arc-system-achieved-the-cell-shading-in-guilty-gear-xrd.1051437/)
   - Cada mecha com casca própria **desenha a separação entre as mechas** onde elas se sobrepõem. É o efeito "linha entre tufos" de graça, e o `cabelo.py` atual já faz isso.
   - Afine o contorno na **ponta**: grave a cor de vértice com espessura = 1 - V^2. Assim o contorno não engrossa a ponta e vira bolinha.
6. **Sombra do cabelo na testa:** dá para fazer uma sombra 2D projetada no rosto, que o URPSimpleGenshinShaders implementa. Uma versão barata é pintar a sombra na textura do rosto. [URPSimpleGenshinShaders](https://github.com/NoiRC256/URPSimpleGenshinShaders)

---

## 5. Animação

- Os sistemas de mola definem a cadeia por **osso raiz e osso final**. O Godot 4 tem o `SpringBoneSimulator3D` para isso. [Godot – SpringBoneSimulator3D](https://docs.godotengine.org/en/latest/classes/class_springbonesimulator3d.html)
- No SpringFX, o **comprimento do osso** define quantos ossos uma mecha recebe. O Hair Tool permite escolher a contagem e se cada mecha tem cadeia própria ou se um tufo divide uma cadeia. [SpringFX](https://superhivemarket.com/products/springfx/docs), [Hair Tool – animação](https://joseconseco.github.io/HairTool_3_Documentation/hair_animation)
- Algumas ferramentas aceitam cadeias de **um osso só**, adequadas para cabelo espetado. [Unity Asset Store](https://assetstore.unity.com/packages/slug/285929), [fórum da Unreal](https://forums.unrealengine.com/t/physics-for-short-stylized-anime-hair/243622)
- **Regra prática para chibi mobile** (prática de produção, não de uma fonte):
  | Mecha | Ossos |
  |---|---|
  | Curta (franja, coroa) | 0. Segue a cabeça (`peso='head'`) |
  | Lateral média ou ahoge | 1 osso com mola |
  | Longa (rabo, trança, mechas que passam do ombro) | 2–3 ossos em cadeia |
  | Total por personagem | **4 a 10 ossos de cabelo** |
- Agrupe por **tufo**: 3 mechas vizinhas dividem 1 cadeia. Isso economiza e evita que as mechas se separem.
- Parâmetros iniciais de mola (Godot/VRM): rigidez 0,6–1,0, arrasto 0,3–0,5, gravidade 0,1–0,3, e raio de colisão na cabeça e nos ombros.
- **Animação pré-assada (sem física)** é uma alternativa: um "follow-through" em seno atrasado do osso da cabeça (atraso de 2–4 quadros e 30–60% da amplitude). É mais previsível e é o que se usa em sprites renderizados.

---

## 6. Erros comuns e correções

| Erro | Sintoma | Correção |
|---|---|---|
| Capacete | Cabelo colado, cabeça parece careca de lado | Lift na raiz (a mecha sobe 15–30% do comprimento antes de cair) e calota maior |
| Ouriço/espinho | Pontas retas para todo lado | Campo de fluxo único, pontas curvam para dentro, clumps, 3 tamanhos |
| Macarrão | Mechas cilíndricas | Seção em lente com espessura/largura 0,35–0,6 |
| Careca aparecendo | Pele visível entre as mechas | Calota de cabelo por baixo, com a mesma textura de raiz escura |
| Sombra picotada | Cada mecha com sua própria sombra toon | Transferir normais de uma esfera ou cápsula (Data Transfer) |
| Contorno bolota na ponta | Casca grossa em ponta fina | Espessura do contorno por cor de vértice que zera na ponta |
| Brilho desalinhado | O anel "pula" entre mechas | Anel na UV2 cilíndrica, ou mesma altura de V em todas as mechas da coroa |
| Brilho branco puro | Parece plástico | Brilho = base clareada e aquecida, saturação baixa, nunca #FFFFFF |
| Contorno preto | Visual "sujo" | Contorno = cor da raiz × 0,6, saturado |
| Fio cruzando o fluxo | Textura rabiscada | Estrias só ao longo de V |
| Simetria perfeita | Parece boneco de plástico | Risca de lado, franja ímpar, ±10–25% de variação |
| Mechas atravessam o rosto e os olhos | Expressão some | Testar na câmera do jogo e limitar o comprimento da franja |
| Z-fighting entre mechas | Pisca | Afastar 1–3 mm na direção da normal da calota, em camadas por ordem |

---

## 7. Receita reproduzível em bpy (passo a passo com parâmetros)

O projeto já tem a base em `/home/user/Petgame/projeto-coop/provas-fantasia/plumbdeep-v3/codigo/tools/personagens/cabelo.py`: `secao_lente`, `massa_bm`, `taper`, `catmull`, `massa_sup` e `massa_livre`, com casca de contorno por tufo. A receita abaixo é a versão completa. Ela acrescenta UV ao longo do comprimento, UV2 cilíndrica, clumps, normais transferidas e textura procedural.

### 7.1 Parâmetros
```python
P = dict(
    cabeca_centro=(0, 0, 1.0), cabeca_raio=0.18,      # unidades da cena
    redemoinho=dict(az=180, el=65),                         # atrás do topo
    calota_offset=0.012,                               # casca base acima da pele
    n_aneis=10, n_secao=10,                            # mobile: 8x8; herói: 12x12
    espessura_razao=0.45,                              # esp/larg
    lift=0.25,                                         # fração do comprimento subindo
    curva_ponta=0.35,                                  # quanto a ponta volta p/ dentro (0..1)
    torcao_max=25,    # graus
    clump_tam=(2, 3), clump_convergencia=0.6,          # pontas do clump se juntam 60%
    variacao=dict(larg=0.3, comp=0.25, esp=0.2, ang=8),    # ang em graus
    seed=7,
    tex=512, faixas=4,                                  # 4 variações empilhadas em U
)
CAMADAS = [  # ordem de construção = ordem de empilhamento (offset crescente)
  dict(nome='nuca',   n=5, az=(140,220), el=(10,35),  comp=(0.12,0.20), larg=0.06, off=0.000),
  dict(nome='lateral',n=6, az=[(60,110),(250,300)], el=(5,40), comp=(0.14,0.22), larg=0.05, off=0.002),
  dict(nome='coroa',  n=8, origem='redemoinho', az=(0,360), comp=(0.10,0.16), larg=0.07, off=0.004),
  dict(nome='franja', n=5, risca_az=20, az=(-50,50), el=(30,55), comp=(0.08,0.12), larg=0.055, off=0.006),
  dict(nome='ahoge',  n=1, az=10, el=80, comp=0.09, larg=0.03, off=0.008, ponta_fora=True),
]
```

### 7.2 Caminho da mecha (curva em S)
```python
def caminho_mecha(raiz, normal_raiz, dir_fluxo, comp, lift, curva_ponta, rng):
    g = Vector((0, 0, -1))
    # 4 pontos de controle -> Catmull-Rom (catmull() já existe) -> n_aneis
    p0 = raiz - normal_raiz * 0.003                        # enterrada
    p1 = raiz + normal_raiz * comp * lift + dir_fluxo * comp * 0.25   # sobe e sai
    d2 = (dir_fluxo * 0.7 + g * 0.3).normalized()
    p2 = p1 + d2 * comp * 0.45
    # ponta volta para a cabeça: puxa na direção -normal (para dentro)
    p3 = p2 + (d2 * (1 - curva_ponta) - normal_raiz * curva_ponta).normalized() * comp * 0.35
    p3 += ruido_suave(raiz) * comp * 0.05                  # variação coerente, NÃO random puro
    pts = catmull([p0, p1, p2, p3], P['n_aneis'])
    return reamostra_por_arco(pts, P['n_aneis'])           # anéis equidistantes -> V uniforme
```
- `dir_fluxo` = tangente da esfera no ponto da raiz, apontando **para longe do redemoinho** (coroa) ou **para baixo** (nuca e laterais), girada um pouco pela gravidade.
- Para colisão com a cabeça, depois de gerar: para cada ponto `p`, se `|p - c| < raio + calota_offset + esp[i]`, empurre `p` para fora até esse raio.

### 7.3 Perfil (taper) e seção em lente
```python
def taper(t, w0=0.8, pico=0.3, wp=0.05, forma=1.6):     # t = arco normalizado 0..1
    if t < pico: return w0 + (1 - w0) * smoothstep(0, pico, t)
    return wp + (1 - wp) * (1 - ((t - pico) / (1 - pico)) ** forma)

def secao_lente(n=10, cima=0.62, baixo=0.18):
    # x = cos(a), y = sin(a)*cima (a<pi) ou sin(a)*baixo (a>=pi) -> topo alto, base chata
    return [(math.cos(a), math.sin(a) * (cima if a < math.pi else baixo))
            for a in (2 * math.pi * k / n for k in range(n))]
```

### 7.4 Malha, UV1 (ao longo do comprimento) e UV2 (cilíndrica)
```python
def mecha_bm(pts, normais, larg, esp, secao, torcao, faixa, nfaixas, cab_c):
    bm = bmesh.new(); uv1 = bm.loops.layers.uv.new('UVMap'); uv2 = bm.loops.layers.uv.new('UVRing')
    # frame: tangente (diferença central) + normal projetada (como cunha()/massa_bm())
    # transporte paralelo do frame para não torcer sozinho; depois aplica torcao * t
    aneis = [...]                                   # n_aneis x n_secao vértices
    arco = arco_acumulado(pts); V = arco / arco[-1]
    m = len(secao)
    for i in range(len(pts) - 1):
        for j in range(m):
            f = bm.faces.new([aneis[i][j], aneis[i][(j+1)%m], aneis[i+1][(j+1)%m], aneis[i+1][j]])
            for loop, (ii, jj) in zip(f.loops, [(i,j),(i,j+1),(i+1,j+1),(i+1,j)]):
                u = jj / m                          # costura em j=0 -> coloque j=0 na BASE (lado de baixo)
                loop[uv1].uv = ((faixa + u) / nfaixas, V[ii])
                p = loop.vert.co - cab_c            # UV2: azimute x altura em volta da cabeça
                loop[uv2].uv = (0.5 + math.atan2(p.y, p.x) / (2*math.pi), p.z / (4*cab_raio) + 0.5)
    # ponta: leque até 1 vértice (V=1); raiz: leque escondido (V=0)
    return bm
```
- A **costura** fica no anel do lado de baixo (y mínimo da lente). Por isso gire a lista da seção para que o índice 0 caia em `a = 3π/2`.
- Grave a **cor de vértice "contorno"** = `1 - V**2` (espessura da casca) e **"ao"** = `smoothstep(0, 0.2, V)`.

### 7.5 Clumps (agrupamento)
```python
for camada in CAMADAS:
    raizes = distribui_poisson(camada, rng)         # distância mínima ~ 0.7 * larg
    grupos = agrupa_vizinhos(raizes, tam=rng.integers(*P['clump_tam']))
    for g in grupos:
        ponta_media = media([ponta_prevista(r) for r in g])
        tam = rng.choice(['G','M','M','P'])          # 1:2:1
        for r in g:
            pts = caminho_mecha(...)
            # convergência: puxa os últimos 40% do caminho em direção à ponta média
            for i, t in enumerate(V):
                if t > 0.6: pts[i] = pts[i].lerp(pts[i] + (ponta_media - pts[-1]), (t-0.6)/0.4 * P['clump_convergencia'])
            cria_mecha(..., offset=camada['off'])
```

### 7.6 Montagem, normais e contorno
```python
obj = junta_todas_mechas()                          # 1 objeto = 1 draw call
# 1. normais transferidas de uma esfera um pouco maior que a calota
esf = bpy.ops.mesh.primitive_uv_sphere_add(radius=cab_raio*1.15, location=cab_c) ; escala z 1.05
mod = obj.modifiers.new('normais', 'DATA_TRANSFER')
mod.object = esf; mod.use_loop_data = True; mod.data_types_loops = {'CUSTOM_NORMAL'}
mod.loop_mapping = 'POLYINTERP_NEAREST'; mod.mix_factor = 0.8
#   (em Blender < 4.1: obj.data.use_auto_smooth = True)
# 2. contorno por casca: Solidify com normais invertidas + material de contorno backface
sol = obj.modifiers.new('contorno', 'SOLIDIFY')
sol.thickness = -0.004; sol.use_flip_normals = True; sol.use_rim = False
sol.material_offset = 1                              # slot 1 = material contorno (cull back faces visível só por trás)
sol.vertex_group = 'contorno'                       # pesos = 1 - V^2 -> afina na ponta
# 3. ossos: para mechas longas, cadeia de 2–3 ossos ao longo de pts[0], pts[n/2], pts[-1];
#    peso por V (raiz no osso pai 'head')
```

### 7.7 Textura procedural (numpy + PIL)
```python
import numpy as np
from PIL import Image

def textura_cabelo(W=512, H=512, nfaixas=4, raiz=(70,40,90), base=(160,90,170), ponta=(230,170,210),
                   brilho=(255,235,240), contorno=(50,25,70), seed=7):
    rng = np.random.default_rng(seed)
    S = 2                                             # supersample 2x
    w, h = W*S, H*S
    u = np.tile(np.linspace(0, 1, w, endpoint=False), (h, 1))
    v = np.tile(np.linspace(0, 1, h)[:, None], (1, w))     # linha 0 = raiz (V=0): ATENÇÃO, imagem é top-down;
                                                            # inverta no fim (Blender: V=0 embaixo)
    fu = (u * nfaixas) % 1.0                          # U local de cada faixa
    faixa = (u * nfaixas).astype(int)

    # 1. degradê de 3 paradas com curva suave
    def lerp(a, b, t): return a + (b - a) * t[..., None]
    R, B, T = (np.array(c, float) for c in (raiz, base, ponta))
    t = np.clip(v, 0, 1)
    col = np.where((t < 0.45)[..., None], lerp(R, B, smooth(t / 0.45)), lerp(B, T, smooth((t - 0.45) / 0.55)))

    # 2. estrias ao longo de V (ruído 1D em U, esticado em V)
    n_estr = 24 * nfaixas
    ru = np.interp(u[0], np.linspace(0, 1, n_estr), rng.uniform(-1, 1, n_estr))
    rv = 0.5 + 0.5*np.sin(v*6.0 + faixa*1.7)          # varia devagar ao longo
    col *= (1 + 0.07 * ru[None, :] * rv)[..., None]

    # 3. oclusão lateral (bordas da faixa = laterais da mecha) + raiz
    lat = 1 - 0.35 * (1 - np.sin(np.pi * fu)) ** 2.0
    rz = 0.65 + 0.35 * smooth(np.clip(v / 0.2, 0, 1))
    col *= (lat * rz)[..., None]

    # 4. anel de brilho em zigue-zague
    c0, larg = 0.32, 0.055
    dentes = 7                                        # dentes por faixa
    zz = np.abs(((fu * dentes) % 1.0) - 0.5) * 2      # 0..1 triangular
    borda_sup = c0 - larg/2 + 0.010 * rng.uniform(-1, 1, (1, w))
    borda_inf = c0 + larg/2 + 0.035 * zz              # dentes apontam para a ponta
    m = ((v > borda_sup) & (v < borda_inf)).astype(float)
    m *= np.sin(np.pi * fu) ** 0.6                    # some nas laterais (forma de lente)
    m = blur(m, 1.0 * S)                              # borda levemente macia
    col = col * (1 - m[..., None]) + np.array(brilho, float) * m[..., None] * 0.9 + col * m[..., None] * 0.1

    # 5. luz de ponta
    col = lerp(col, T * 1.08, 0.25 * smooth(np.clip((v - 0.88) / 0.12, 0, 1)))

    # 6. contorno nas bordas da faixa (silhueta da mecha)
    e = (fu < 0.025) | (fu > 0.975)
    col[e] = col[e] * 0.4 + np.array(contorno, float) * 0.6

    img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)[::-1])   # inverte: V=0 embaixo
    return img.resize((W, H), Image.LANCZOS)

def smooth(x): x = np.clip(x, 0, 1); return x*x*(3-2*x)
def blur(a, s):  # caixa separável rápida, ou scipy.ndimage.gaussian_filter
    ...
```
- **Máscara do anel separada (canal R)** para o shader da seção 4, opção (b): salve `m` como `cabelo_anel.png` e faça o deslocamento de V no shader Godot. Aí o anel pintado fica neutro e o shader soma `m(uv + offset) * cor_brilho`.
- **Quantizar para a paleta** (opcional, para combinar com o pixel/toon do projeto): `img.quantize(colors=6, palette=paleta_img)`.
- **Variação por faixa:** sorteie por faixa `c0 ± 0.04`, número de dentes 5–9, e matiz ±3%.

### 7.8 Shader Godot (esboço)
```glsl
shader_type spatial; render_mode cull_back;
uniform sampler2D tex : source_color; uniform sampler2D anel; uniform vec3 cor_brilho;
uniform float desloc = 0.08;
void fragment(){ ALBEDO = texture(tex, UV).rgb; }
void light(){
  float nl = dot(NORMAL, LIGHT);
  float r  = smoothstep(-0.05, 0.05, nl) * 0.5 + smoothstep(0.45, 0.55, nl) * 0.5; // 3 tons
  vec3 H = normalize(LIGHT + VIEW);
  float sh = dot(NORMAL, H) * desloc;
  float a = texture(anel, UV + vec2(0.0, sh)).r;                // anel escorrega com a luz
  float rim = step(0.7, pow(1.0 - dot(NORMAL, VIEW), 3.0)) * step(0.0, nl);
  DIFFUSE_LIGHT += ALBEDO * mix(0.55, 1.0, r) * LIGHT_COLOR * ATTENUATION
                 + a * cor_brilho * r + rim * LIGHT_COLOR * 0.25;
}
// + passe de contorno: casca do Solidify com material unshaded, cull_front, cor contorno
```

### 7.9 Checklist de validação (automatizável)
1. Renderize a **silhueta preta** de frente, de perfil, de 3/4 e de cima, e compare: sem espinhos para fora do contorno da calota além do lift previsto.
2. **Contagem de tris** ≤ orçamento (mobile: 1500).
3. Nenhuma mecha com **ponto dentro da cabeça** (teste de raio).
4. UV1 com V **monótono** ao longo de cada mecha (sem flip).
5. Render toon de 8 direções: a sombra cai **em massa**, não em mechas.
6. Em close, o anel de brilho é contínuo na coroa (UV2) ou alinhado (UV1).

---

## Fontes

**Modelagem, formas e silhueta**
- CG Cookie – How to model hair in Blender: https://cgcookie.com/articles/how-to-model-hair-in-blender
- Blender Studio – Stylized Character Workflow (cabelo): https://studio.blender.org/training/stylized-character-workflow/5d3a1c874980f083715e40f4
- Blender Studio – Low Poly Character Creation: https://studio.blender.org/training/low-poly-character-creation/chapter/5978699a8119172dda22c7cb
- 80.lv – Guide: sculpting stylized hair in ZBrush: https://80.lv/articles/guide-sculpting-stylized-hair-in-zbrush/
- 80.lv – Curly hair in low poly style: https://80.lv/articles/artist-shares-the-process-of-creating-curly-hair-in-low-poly-style
- 80.lv – Hairstyle modeling for an anime-like 3D character: https://80.lv/articles/a-closer-look-at-hairstyle-modeling-for-an-anime-like-3d-character
- 80.lv – Wuthering Waves-style hair in Blender: https://80.lv/articles/how-to-create-dynamic-wuthering-waves-style-hair-in-blender
- 80.lv – Traditional Chinese hairstyle in Blender (tubos de curva → geometria): https://80.lv/articles/designing-a-real-time-traditional-chinese-hairstyle-in-blender
- 80.lv – Techniques for game character hair: https://80.lv/articles/techniques-for-game-character-hair-creation
- 80.lv – Creating hair for real-time game characters: https://80.lv/articles/creating-hair-for-real-time-game-characters/
- Tripo3D – Smart mesh topology for stylized hair clumps: https://www.tripo3d.ai/blog/explore/smart-mesh-topology-for-stylized-hair-clumps
- BlenderNation – How to model low poly hair: https://www.blendernation.com/2014/08/17/how-to-model-low-poly-hair/
- BlenderNation – Flat modeling anime hair (aVersionOfReality): https://www.blendernation.com/2020/02/01/flat-modeling-anime-hair/
- Blender Secrets – entrevista com aVersionOfReality: https://blendersecrets.squarespace.com/secrets/artist-interview-ascalon-aversionofreality-on-blendernpr-geometry-nodes-ai-and-more

**Curvas, UV, taper**
- ArtStation – cabelo estilizado com curvas ("Use UV for mapping"): https://pancake_manicure.artstation.com/projects/PmmLgL
- Anime Hair Maker (taper/bevel): https://superhivemarket.com/products/anime-hair-maker/docs
- Hair Tool – perfis e UV tiling: https://joseconseco.github.io/HairTool_3_Documentation/hair_profiles
- Blender Artists – reamostrar curva para controlar o taper: https://blenderartists.org/t/extrude-mesh-along-curve-with-geo-nodes/1525146
- CG Cookie (via Class Central) – cabelo cartoon com Bezier: https://classcentral.com/course/youtube-how-to-model-cartoon-style-hair-in-blender-bezier-curves-tutorial-170794

**Pintura**
- Blender Artists – UV e fluxo de fios: https://blenderartists.org/t/need-help-with-polygon-hair-maps/537413
- Muddy Colors – pintar cabelo: https://muddycolors.com/?p=4114
- 80.lv – Hand-painted anime hair in Substance 3D Painter: https://80.lv/articles/beautiful-hand-painted-anime-hair-in-substance-3d-painter
- DeviantArt – Painting Hair part 3: https://www.deviantart.com/sheridan-j/art/Painting-Hair-Part-3-Texture-215844364

**Shading, anel e contorno**
- Unity Toon Shader – Angel Ring: https://docs.unity3d.com/Packages/com.unity.toonshader@0.13/manual/AngelRing.html
- Anime Shading Plus – hair ring highlight: https://erichu33.github.io/ASPDocs/en/articles/shader-properties-references/hair-ring-highlight.html
- Galacean – hair shader (Kajiya-Kay): https://galacean.antgroup.com/engine/en/docs/graphics/material/builtinShaders/digitalHuman/hair
- bjayers – Recreating the Genshin shader in Blender: https://bjayers.artstation.com/blog/category/5
- HoyoToon wiki: https://github.com/Melioli/HoyoToon/wiki/Using-the-Genshin-Shader
- Juejin – análise do shader do Genshin: https://juejin.cn/post/7207631397094948920
- tianc377 – Stylized Character Rendering: https://tianc377.github.io/posts/StylizedCharacterRendering
- URPSimpleGenshinShaders: https://github.com/NoiRC256/URPSimpleGenshinShaders
- 80.lv – Hand painting + Blender shaders: https://80.lv/articles/how-to-enhance-hand-painting-with-blender-shaders-for-stylized-character-art
- Anime Hair HM Toolkit (mapa de sombra/anel): https://superhivemarket.com/products/anime-hair-hm-toolkit
- GDC Vault – GuiltyGearXrd's Art Style: https://gdcvault.com/play/1022031/GuiltyGearXrd-s-Art-Style-The
- Slides do Motomura (Xrd): https://www.ggxrd.com/Motomura_Junya_GuiltyGearXrd.pdf
- ASW – Guilty Gear Toon Line Control: https://docswell.com/s/ASW_Academy/5LVY67-GG-Toonline-Eng
- Polycount – normais do cabelo por proxy (Xrd): https://polycount.com/discussion/comment/2187341
- NeoGAF – resumo do GDC Xrd: https://www.neogaf.com/threads/gdc-how-arc-system-achieved-the-cell-shading-in-guilty-gear-xrd.1051437/
- CryEngine – Hair Shader (normais): https://cryengine.com/docs/static/engines/cryengine-3/categories/1114113/pages/15010972
- GameDev.net – normais em cards: https://code3d.gamedev.net/blogs/entry/2269410-3-tips-one-for-low-pol-hairfoliage-two-for-unity

**Animação**
- Godot – SpringBoneSimulator3D: https://docs.godotengine.org/en/latest/classes/class_springbonesimulator3d.html
- SpringFX docs: https://superhivemarket.com/products/springfx/docs
- Hair Tool – animação: https://joseconseco.github.io/HairTool_3_Documentation/hair_animation
- VRChat PhysBones: https://creators.vrchat.com/avatars/avatar-dynamics/physbones
- Fórum da Unreal – física para cabelo anime curto: https://forums.unrealengine.com/t/physics-for-short-stylized-anime-hair/243622

**Origem das afirmações sem link:** os números (tris, ossos, proporções, parâmetros) e a receita da seção 7 são escolhas de produção para este projeto, tiradas da prática de cabelo toon. Não são citação de uma fonte. Ajuste-os no teste visual.
