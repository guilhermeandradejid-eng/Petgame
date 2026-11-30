# Plumbdeep: relíquias, modificadores e builds

*Documento de design, 30/11/2026. Complementa `plumbdeep-v3.md` (seção 2.10, "Poder dentro da corrida").*

**Pedido do usuário:** "Se inspire nas relíquias e modificadores de Ember Knights para itens e builds."

**Troca de matéria aplicada aqui:** a pedido do usuário ("retira a resina, quem usa resina em RPG, por outro elemento"), a **resina/Visgo sai do jogo e entra o Gelo**. A Arqueira passa a usar **flecha de gelo** e **flecha d'água**. O papel que o Visgo tinha (isolar o aliado da eletricidade) passa para a **Casca de Gelo**: Gelo aplicado num aliado vira uma casca que absorve o raio. Neste documento as matérias são sete: **Gelo, Estalo (raio), Água, Brasa, Sal, Esporo e Fundo**. As reações que antes usavam Visgo ganham uma versão com Gelo na seção 3.2. Elas são uma proposta e precisam ser levadas para a tabela de reações do `plumbdeep-v3.md` (seção 4.1), que ainda cita o Visgo, o Âmbar e o Piche Ardente.

**Nome no jogo:** as relíquias continuam se chamando **Penduricalhos** (penduradas no cinto, visíveis no modelo). Neste documento "relíquia" e "Penduricalho" são a mesma coisa.

---

## Parte 1. Como Ember Knights faz itens e builds (pesquisa)

### 1.0 Sobre as fontes

A pesquisa foi feita em 30/11/2026. **Nenhuma página abriu pela rede desta sessão**: progameguides.com e treyexgaming.com não resolveram (o domínio está fora da rede permitida). Tudo abaixo vem **dos trechos que a busca na web retornou** (Steam, SteamDB, Xbox Wire, PC Gamer, TryHardGuides, Pro Game Guides, Nintendo Everything). Também não achei wiki dedicada (fandom ou wiki.gg) do jogo. Onde a busca não confirmou algo, está escrito "não confirmado". O que é leitura de design minha está marcado como **(leitura)**.

### 1.1 O que o jogo é

- Roguelite de ação 2D em pixel art, co-op local e online de 1 a 4 jogadores, com crossplay PC e Xbox na edição Heroes of the Nexus. Desenvolvido pela Doom Turtle, publicado pela Twin Sails Interactive.
- A descrição na Steam resume o laço: "empunhe armas e skills, monte sinergias com relíquias que mudam o jogo".
- Volume de conteúdo (a contagem cresceu a cada atualização): Acesso Antecipado com 2 armas (espada e arco), 12 skills e "mais de 60 gemas e relíquias"; depois 6 armas, 17 skills e "mais de 80 relíquias e gemas"; no pacote atual, **7 armas, 9 modificações por arma, 20 skills e bem mais de 100 relíquias**. A edição Nexus acrescenta 2 armas (Hyper Gloves e Ember Buster) e 9 skills.

### 1.2 Tipos de item

| Tipo | Como funciona (pelo que a busca mostrou) |
|---|---|
| **Arma** | A base da build. Cada arma tem seu próprio **sistema de modificação** ("9 modificações por arma"). Os mods são desbloqueados jogando, e há desafios do tipo "desbloquear todos os mods da Ember Blade" |
| **Skills** | São ativas, e o herói só carrega **2 ao mesmo tempo**. As recomendações mudam com a arma (os guias separam skills para arco e para espada). Exemplos do Acesso Antecipado: Frost Wall, Arcane Bolts, Blast Bomb e Knight's Charge. As patch notes falam em "acertos necessários para recarregar a skill", ou seja, **a skill recarrega batendo, não com o tempo** |
| **Upgrades de skill** | Vieram com a atualização Skills Mastery (maio de 2024). Cada skill pode ser melhorada de várias formas: carga extra, cura ao matar com a skill, menos acertos para recarregar, mais alcance. Depois de desbloqueados, podem ser equipados em qualquer ordem |
| **Relíquias e gemas** | São passivas e fazem o grosso das sinergias. Aparecem **em salas** e **nas lojas** |
| **Consumíveis** | A busca não trouxe detalhes. Não confirmado |

### 1.3 Raridade e onde aparecem

- **Lojas:** aparecem depois das lutas contra minichefes e **só vendem relíquias que você já desbloqueou**. Um patch mudou o reroll da loja: rerolar agora pode trazer um tipo de item diferente.
- **Salas:** as relíquias também vêm como recompensa de sala. A busca não mostrou se a escolha é entre 3.
- **Raridade:** existe pelo menos um nível **lendário**. A atualização 1.2 dá uma "relíquia lendária" de recompensa por completar a Ember Tree. Os pesos por raridade não foram confirmados.
- **Empilhamento de cópias:** não confirmado.
- **Maldições:** não achei relíquia amaldiçoada nem sala de maldição. Não confirmado.

### 1.4 Elementos, status e sinergias

- Os status que aparecem nas fontes são **queimar, congelar, veneno e raio**. Um exemplo é a skill Warrior Wisp, que invoca um espírito que aplica esses quatro status. Essa fonte é de baixa confiança (parece raspada de outro site).
- **A sinergia típica é aplicar um status e depois bater mais forte em quem está nele.** O post da Xbox sobre o co-op cita a Combustion Stone (dano bônus ao incendiar) com o Fury Charm (mais dano em inimigo queimando), usados por um time de piromantes com skills como Molten Boulder e Ember Fire. Outro exemplo do post é um colega com o Guardian Bow e relíquias de dano bônus em inimigo atordoado.
- Os desenvolvedores dizem que reavaliaram as sinergias entre armas, skills e relíquias para incentivar "colaboração com sentido".
- **(leitura)** A família de uma relíquia é definida pelo status que ela aplica ou consome. A relíquia que aplica abre a build, e a que consome fecha.

### 1.5 Meta-progressão entre corridas

- Existe uma **Ember Tree** com upgrades pagos em **Ember**, a moeda que fica entre corridas. A maioria começa escondida, e comprar ou desbloquear 3 upgrades de um grupo revela o grupo seguinte. Exemplos: Thick Skin (+25 de vida máxima, e cada upgrade da linha dá +5), Slayer (+20% de dano em inimigos normais) e Fury. **O jogador escolhe quais upgrades ficam ativos.**
- Há upgrades de ouro, por exemplo +100 de ouro inicial por corrida.
- Completar a Ember Tree dá uma relíquia lendária. O Ember Shrine deixa escolher a chama e a armadura separadamente (cosmético).
- **Co-op:** os upgrades **não passam para o colega**. O parceiro só tem o upgrade se você comprar para ele, e o número de compras é limitado.

### 1.6 Economia

- **Ouro** fica dentro da corrida e é gasto em loja e reroll. Um guia comenta que o jogo dá muito ouro e não explica bem onde gastar.
- **Ember** fica entre corridas e vai para a árvore.

### 1.7 Co-op e itens

- Há de 1 a 4 jogadores e o jogo inteiro foi pensado para co-op. A PC Gamer brinca que é bom ter co-op porque os chefes são absurdos.
- Os combos de time vêm de **papéis complementares**: um aplica o status e o outro converte em dano. Exemplos: o colega que atordoa e o que bate em atordoado, ou o time de piromantes.
- Se o saque é compartilhado ou individual não foi confirmado. Os upgrades permanentes são individuais (1.5).
- Um aviso de review: é preciso jogar solo e co-op em saves diferentes para não ter problema.

### 1.8 O que faz as builds serem divertidas (crítica)

- A TryHardGuides diz que toda relíquia e skill parece viável, que algumas builds são mais fortes mas nada fica muito mais fraco, e que o jogo "não tem medo de te deixar OP". **O pico de poder é desejado.**
- A Pro Game Guides aponta como defeito que relíquias e skills novas "parecem aleatórias". Os guias de relíquias recomendam pegar as que servem a qualquer build e dizem que caçar as que dobram com poderes específicos é arriscado. **(leitura)** Quando o jogador não consegue ler a sinergia, a corrida parece sorte. Se a relíquia mostrar a família e dizer o que completa, a aposta vira escolha.
- **(leitura)** Ter só 2 skills, que recarregam batendo, deixa a build pequena e legível: a arma, 2 skills e as relíquias. A recarga por acerto também premia a agressão.

### 1.9 O que levamos para o Plumbdeep (resumo)

1. Um laço curto de aplicar e consumir: uma relíquia abre o status e outra paga por ele.
2. Uma build pequena e legível: arma, 2 técnicas e Penduricalhos, com a família sempre visível.
3. Pico de poder permitido, desde que cada pico tenha uma resposta legível do jogo (inimigos que reagem à matéria).
4. Upgrades de técnica dentro da corrida, ligados à recarga.
5. Meta-progressão que abre opções em vez de só somar números, com upgrades individuais por herói.
6. **O que trazemos de novo:** a química do chão, as relíquias que se completam **entre dois heróis** e as relíquias amaldiçoadas com troca de risco (que Ember Knights, pelo que a busca mostrou, não tem).

---

## Parte 2. Sistema original de Penduricalhos do Plumbdeep

### 2.1 Estrutura em três eixos

Cada Penduricalho tem:

1. **Uma família de matéria** (1 das 7): Gelo, Estalo, Água, Brasa, Sal, Esporo ou Fundo. Ou **Neutra**, quando não depende de matéria.
2. **Uma família de estilo** (1 de 5):
   - **Fio:** golpe básico e combo;
   - **Passo:** esquiva e posição;
   - **Oração:** técnicas (skills);
   - **Laço:** co-op, aliados e reviver;
   - **Peso:** Carga e ganância (é a ligação com o laço de extração).
3. **Um papel no laço de sinergia:**
   - **Fonte:** aplica a matéria;
   - **Ponte:** muda como a reação acontece;
   - **Colheita:** ganha com a reação ou com o status.

Na UI, o ícone de cada Penduricalho mostra a cor da matéria, o recorte do estilo e um pequeno símbolo do papel (gota = Fonte, elo = Ponte, foice = Colheita). Com isso o jogador lê a build olhando o cinto.

### 2.2 Raridades

| Raridade | Cor da moldura | Peso no baú, Andar 1 / 2 / 3 / Fundo | Regra |
|---|---|---|---|
| **Chumbo** (comum) | cinza-chumbo | 60 / 50 / 40 / 30 | Número simples e um gatilho só |
| **Cobre** (incomum) | cobre | 30 / 34 / 38 / 40 | Muda uma regra pequena ou tem um gatilho condicional |
| **Prata** (rara) | prata fria | 9 / 14 / 18 / 22 | Muda como uma reação funciona |
| **Ouro-de-Goela** (lendária) | ouro esverdeado com brilho que respira | 1 / 2 / 4 / 8 | Muda a regra da build e é única por grupo |
| **Amaldiçoada** (à parte) | moldura preta com fio vermelho | só vem de Altar da Boca, Explorador no Âmbar e Penhorista à meia-noite | Dá poder de Prata ou Ouro com um custo que dura a corrida inteira |

**Garantia contra má sorte:** se o grupo abrir 4 baús seguidos sem Prata ou melhor, o próximo baú tem pelo menos 1 Prata.

### 2.3 Espaços e empilhamento

- O herói começa com **4 espaços no cinto**. Ganha +1 depois de cada chefe e +1 no Grau da Guilda 12, até no máximo 7.
- **Cópias empilham** até o limite de cada Penduricalho (3 para Chumbo e Cobre, 2 para Prata, 1 para Ouro e Amaldiçoada). **A cópia ocupa o mesmo espaço**, e o pingente ganha uma argolinha a mais no modelo.
- **Regra de empilhamento por tipo de efeito:**
  - porcentagem de dano: soma linear (+15%, +30%, +45%);
  - chance: soma, com teto de 60%;
  - duração: soma com retorno decrescente (cópia 2 dá 70% do valor, cópia 3 dá 50%);
  - recarga interna: cada cópia corta 20% da recarga;
  - efeito de "transforma": a cópia 2 aumenta a área ou o número de alvos, nunca repete o efeito.
- **Trocar:** com o cinto cheio, o herói pode **Desatar** um Penduricalho. Ele cai no chão (um colega pode pegar) ou vai para o Penhorista por 40% do valor.

### 2.4 Como aparecem

| Fonte | O que oferece |
|---|---|
| **Baú de relíquia** (1 em cada 4 combates, todo marco de chefe, cofres) | **Escolha 1 de 3.** Pelo menos 1 das 3 é da matéria da classe ou de uma matéria que o herói já tem. Pelo menos 1 é de outra família (para abrir caminho novo) |
| **Penhorista** (1 por andar) | 4 Penduricalhos à venda por Carga (de 15 kg em Chumbo a 60 kg em Prata). **Reroll** custa 5 kg e sobe 5 kg a cada uso. Vende só Penduricalhos já registrados no Livro da Guilda |
| **Capela da Corda** | Graças (seção 2.10 do documento principal). Não são Penduricalhos |
| **Altar da Boca** | 1 Amaldiçoada mostrada aberta, com o custo legível. Aceitar ou não |
| **Explorador no Âmbar** | Saquear a mochila dá 1 Amaldiçoada sorteada, sem ver antes |
| **Fim de chefe** | Escolha 1 de 3 com Prata garantida, mais 1 **Lapidação de Técnica** |

**Sinergia anunciada:** quando um dos 3 Penduricalhos oferecidos completa um conjunto, a carta brilha com um fio dourado que liga até o Penduricalho que ele completa no cinto. É a resposta à crítica de que as relíquias "parecem aleatórias" (1.8).

### 2.5 Conjuntos: sinergias de 2 e 3 peças

Cada Penduricalho tem a etiqueta de **1 matéria** e **1 estilo**. Quando o herói junta peças com a mesma etiqueta, liga um bônus de conjunto:

| Conjunto | 2 peças | 3 peças |
|---|---|---|
| **Gelo** | Congelar dura +0,5 s | Inimigo congelado que é estilhaçado solta 3 lascas que aplicam Gelo |
| **Estalo** | A Corrente atordoa +0,3 s | A Corrente salta para 1 alvo molhado fora da poça |
| **Água** | Poças duram +4 s | A esquiva por dentro da poça deixa um rastro molhado de 3 células |
| **Brasa** | Queimadura +2/s | Inimigo que morre queimando explode (20 de dano em 2 m) |
| **Sal** | Células consagradas curam aliados em 2/s | O Clarão também revela inimigos invisíveis por 4 s |
| **Esporo** | O Fulgor tem +1 m de raio | Inimigo esporado que morre vira mini colônia (aplica Esporo em 1 m) |
| **Fundo** | Você resiste 50% ao próprio Fundo | As reações "ruins" com Fundo poupam você (ainda atingem aliados: cuidado) |
| **Fio** | O 3º golpe do combo +15% | O combo ganha um 4º golpe |
| **Passo** | Recarga da esquiva −15% | A esquiva perfeita para o tempo em 1,5 m por 0,4 s |
| **Oração** | Técnicas precisam de 1 acerto a menos para recarregar | A técnica usada com carga cheia ganha uma carga extra |
| **Laço** | Reviver é 25% mais rápido | Reviver um aliado dá aos dois a matéria do outro no próximo golpe |
| **Peso** | +1 kg de Carga sem penalidade a cada 10 kg | Lastrar sacos causa dano onde eles caem |

**Conjunto Dupla (co-op):** alguns Penduricalhos têm a etiqueta **Metade**. Duas Metades que combinam, em heróis diferentes e a até 8 m um do outro, ligam um terceiro efeito. Um fio de luz entre os dois cintos mostra que está ligado. Ver Penduricalhos 26 a 28.

### 2.6 Técnicas (skills) e Lapidações

- Cada herói carrega a **arma da classe** e **2 técnicas** (escolhe de 4 por classe na Sede; mais técnicas abrem com o nível de classe).
- **Recarga híbrida:** a técnica recarrega com **acertos** (8 a 14, conforme a técnica) **e** devagar com o tempo (40 s), para o jogador de suporte não ficar travado. A barra mostra os entalhes de acerto.
- **Lapidação:** cada técnica tem 3 a 4 Lapidações possíveis. O herói ganha 1 ao vencer cada chefe ou ao comprar no Penhorista (40 kg), e pode ter no máximo 2 por técnica na corrida. Exemplos:
  - **Carga dupla:** guarda 2 usos;
  - **Colheita:** matar com a técnica cura 8;
  - **Pavio curto:** −3 acertos para recarregar;
  - **Matéria trocada:** a técnica aplica a outra matéria da classe (só a Arqueira e o Clérigo têm 2).

### 2.7 Relíquias de classe

Cada classe tem 4 Penduricalhos **de classe**. Eles só aparecem para aquela classe, são sempre Cobre ou Prata e mudam o verbo dela. Entre os 30 abaixo estão 2 de cada classe (os números 17 a 24).

### 2.8 Relíquias amaldiçoadas

- **Regra:** o custo aparece escrito com o mesmo peso visual do benefício e com a palavra **PREÇO** em vermelho. Nada fica escondido. A única exceção é a do Explorador no Âmbar, em que o herói não vê o item antes.
- **Quebrar a maldição:** cada Amaldiçoada tem uma **condição de quebra** (exemplos: "mate 3 Afundados com Purga", "despache 40 kg"). Cumprida a condição, o custo some e o benefício fica pela metade. O jogador escolhe se quebra ou se mantém o poder inteiro com o custo.
- **Co-op:** algumas Amaldiçoadas passam o custo para o grupo. Isso está escrito na carta ("PREÇO, grupo:").

---

## Parte 3. Os 30 Penduricalhos

### 3.1 Notação

- **Força** é a força da reação (1,0 = montada por dois heróis; ver seção 4.1 do documento principal).
- **Pilha** é o número máximo de cópias.
- Os números são o ponto de partida para o primeiro teste de jogo e devem ser ajustados com telemetria.

### 3.2 Reações com Gelo (substituem as de Visgo)

| Matérias | Reação | Efeito com força 1,0 | Substitui |
|---|---|---|---|
| Gelo em aliado | **Casca de Gelo** | Casca de 3 s que absorve 40 de dano e **anula a Corrente e a Estática Morta** | Visgo isolante |
| Gelo + Água | **Congelar** | Em inimigo molhado: congela por 2 s. Na poça: a poça vira gelo escorregadio por 6 s (inimigos derrapam) | (nova) |
| Gelo + Brasa | **Vapor** | Nuvem de 4 m por 5 s: esconde o grupo dos Ouvidores e escalda 6/s quem estiver dentro sem Casca | Piche Ardente |
| Gelo + Estalo | **Estilhaço** | Em congelado: quebra, causa 45 de dano e solta lascas em 2 m. Em aliado com Casca: a casca absorve e devolve 1 faísca | Âmbar |
| Gelo + Sal | **Salmoura** | Parede de sal e gelo de 3 × 1,5 m por 8 s. Bloqueia projéteis e tapa fendas | Crosta de Sal |
| Gelo + Esporo | **Geada Fúngica** | Os esporos congelam no ar: lentidão de 40% em 3 m por 4 s | (nova) |
| Gelo + Fundo | **Gelo Negro** (ruim) | O chão vira gelo que puxa para o centro: todos escorregam 2 m para dentro | (nova) |

O Veio **Resina Doce** do documento principal vira **Degelo**: "a Casca de Gelo em aliado cura 4/s enquanto derrete".

### 3.3 Tabela dos 30

| # | Nome | Raridade | Matéria / Estilo / Papel | Pilha | Efeito (por cópia) | Sinergia |
|---|---|---|---|---|---|---|
| 1 | **Agulha de Sincelo** | Chumbo | Gelo / Fio / Fonte | 3 | O 3º golpe do combo aplica Gelo (1 pincelada) | Abre Congelar e Estilhaço sem técnica |
| 2 | **Dente Rachado** | Cobre | Gelo / Fio / Colheita | 2 | +40% de dano contra congelados; o golpe que estilhaça cura 4 | Fecha o laço de Gelo do Cavaleiro e da Arqueira |
| 3 | **Bolsa de Neve Velha** | Prata | Gelo / Laço / Ponte | 2 | A Casca de Gelo que você põe num aliado dura +2 s e, ao absorver raio, carrega o próximo golpe do aliado com Estalo | O par Arqueira e Maga, que antes era o Visgo isolante |
| 4 | **Fio de Cobre Torcido** | Chumbo | Estalo / Fio / Fonte | 3 | 15% de chance do golpe aplicar Estalo | Liga Corrente em qualquer classe |
| 5 | **Dente de Ouvidor** | Cobre | Estalo / Oração / Colheita | 3 | A Corrente atordoa +0,4 s | Conjunto Estalo 2 |
| 6 | **Garrafa de Tempestade** | Prata | Estalo / Passo / Ponte | 2 | A esquiva por dentro de uma poça eletrifica a poça (Corrente com força 0,75) | A Arqueira cria a poça e a Maga não precisa estar lá |
| 7 | **Cantil Furado** | Chumbo | Água / Passo / Fonte | 3 | A cada 6 s, a esquiva deixa 1 célula molhada (−1,5 s por cópia) | Combustível para Corrente, Congelar e Água Benta |
| 8 | **Concha de Afogado** | Cobre | Água / Laço / Ponte | 2 | Aliados molhados tomam −15% de dano de fogo e não podem queimar | Deixa o grupo andar no Piche e no Fogo Fundo |
| 9 | **Lágrima de Poço** | Prata | Água / Oração / Colheita | 2 | Toda reação com Água devolve 2 acertos de recarga a quem a disparou | A build da recarga infinita da Arqueira |
| 10 | **Pavio de Lanterna** | Chumbo | Brasa / Fio / Fonte | 3 | O finalizador aplica Brasa | Abre Fulgor, Clarão e Vapor |
| 11 | **Carvão no Bolso** | Cobre | Brasa / Fio / Colheita | 3 | +15% de dano em inimigos queimando | O "aplica e consome" clássico (1.4) |
| 12 | **Brasa Teimosa** | Prata | Brasa / Peso / Ponte | 1 | A queimadura não apaga na água; na poça ela vira Vapor | Inverte o conflito entre Água e Brasa |
| 13 | **Pitada Bento** | Chumbo | Sal / Passo / Fonte | 3 | A esquiva perfeita consagra a célula onde você estava | Defensivo para qualquer classe |
| 14 | **Relicário de Ossos** | Prata | Sal / Oração / Colheita | 2 | A Purga e a Água Benta causam +25% e dão 3 de vida por inimigo atingido ao grupo inteiro | O Clérigo como dano |
| 15 | **Esporo em Vidro** | Cobre | Esporo / Passo / Fonte | 2 | A cada 8 s, a esquiva deixa 1 pincelada de Esporo (−2 s por cópia) | Abre Fulgor com o Cavaleiro |
| 16 | **Pulmão de Fungo** | Prata | Esporo / Laço / Ponte | 1 | Durante a Expira, você e os aliados a até 4 m curam 2/s; a Floração dura o dobro | O andar 1 vira aliado |
| 17 | **Esporão de Arauto** (Cavaleiro) | Cobre | Brasa / Fio / Ponte | 2 | O Golpe de Escudo empurra o inimigo para a célula em brasa mais próxima a até 3 m | Combina com Pavio de Lanterna |
| 18 | **Juramento de Ferro** (Cavaleiro) | Prata | Neutra / Laço / Colheita | 1 | Quando um aliado a até 5 m toma dano, você ganha 1 Juramento (até 5). Cada um dá +6% de dano; o finalizador gasta tudo | Tanque que vira dano |
| 19 | **Pena de Garça Branca** (Arqueira) | Cobre | Gelo / Fio / Fonte | 2 | A flecha carregada atravessa 1 inimigo a mais e aplica Gelo em todos | Congelar em fila |
| 20 | **Aljava Encharcada** (Arqueira) | Prata | Água / Oração / Ponte | 1 | A Chuva de Flechas também molha a área (6 células) | O ponto de partida da Corrente em área |
| 21 | **Cristal Rachado** (Maga) | Cobre | Estalo / Oração / Ponte | 2 | O Raio Bifurcado salta +1 vez, mas só em alvos molhados ou congelados | Maga com Água, Gelo e Estalo |
| 22 | **Anel de Fulgurito** (Maga) | Prata | Estalo / Passo / Colheita | 1 | Disparar uma Corrente dá 1 s de teleporte curto (4 m) na próxima esquiva | Maga agressiva |
| 23 | **Terço de Sal Grosso** (Clérigo) | Cobre | Sal / Laço / Ponte | 2 | A Coluna também deixa 1 pincelada de Sal em cada aliado a até 3 m (o próximo golpe deles consagra) | O Clérigo "pinta" o grupo |
| 24 | **Lâmpada de Vigília** (Clérigo) | Prata | Sal / Oração / Colheita | 1 | A cura em excesso vira escudo de até 30, que dura 5 s | Clérigo que segura o tanque |
| 25 | **Moeda do Barqueiro** | Cobre | Neutra / Peso / Colheita | 2 | +3% de dano a cada 10 kg de Carga do próprio herói | A build de ganância |
| 26 | **Meia-Chave do Norte** (Metade) | Cobre | Gelo / Laço / Ponte | 1 | Sozinha: +10% de dano contra congelados. **Com a Meia-Chave do Sul num aliado a até 8 m:** o Estilhaço vira Corrente sem água | Dupla Arqueira e Maga |
| 27 | **Meia-Chave do Sul** (Metade) | Cobre | Estalo / Laço / Ponte | 1 | Sozinha: +10% de dano contra atordoados. **Com a Meia-Chave do Norte:** ver acima | Par da 26 |
| 28 | **Par de Velas Gêmeas** (Metade, vem em par) | Prata | Brasa + Sal / Laço / Ponte | 1 cada | Quando os dois heróis acertam o mesmo inimigo com até 1 s de diferença, dispara um Clarão com força 1,0 sem precisar das matérias | Dupla de qualquer classe. Ao pegar, a outra vela vai para o colega que você escolher |
| 29 | **Coração de Goela** | Ouro-de-Goela | Fundo / Peso / Ponte | 1 | As reações ruins com Fundo (Fogo Fundo, Estática Morta, Gelo Negro) **viram boas para o grupo**: puxam e ferem só inimigos | Muda a regra da build. Única por grupo |
| 30 | **Dente-de-Sino** (Amaldiçoada) | Amaldiçoada | Neutra / Oração / Colheita | 1 | Técnicas recarregam 2× mais rápido e causam +30%. **PREÇO:** durante a Prende, você não pode esquivar. **Quebra:** acerte 5 técnicas durante a Prende sem levar dano. O custo some e o bônus cai para 1,5× e +15% | Arrisca no ciclo da Respiração |

**Mais 3 Amaldiçoadas (para fechar o grupo do Altar; elas não entram na contagem dos 30):**
- **Âncora no Peito:** +50% de vida máxima. PREÇO: a esquiva vira tombo de 1,5 m.
- **Fome:** +35% de dano. PREÇO: cada 10 kg de Carga custa 3 de vida máxima. É o Pacto do documento principal, agora como Penduricalho.
- **Eco Errado (revisada):** o Fogo Fundo passa a puxar só inimigos. PREÇO, grupo: a Casca de Gelo passa a **conduzir** a Corrente em vez de bloquear. (Antes o custo era "a Corrente fere quem está envisgado".)

---

## Parte 4. Seis builds-alvo

Cada build tem um **núcleo** (2 a 3 peças que ligam o pico), **apoio** e o **momento de pico** que o jogador deve sentir.

### 4.1 Cavaleiro: "Fornalha de Escudo"

- **Núcleo:** Pavio de Lanterna (10) ×2, Carvão no Bolso (11) ×2 e Esporão de Arauto (17).
- **Apoio:** Esporo em Vidro (15) para fazer Fulgor sozinho.
- **Laço:** o finalizador põe Brasa, o Golpe de Escudo empurra o inimigo para a célula em brasa e cada golpe ganha +30% em quem está queimando. Com o conjunto Brasa 3, quem morre queimando explode.
- **Pico:** uma fila de carniçais empurrada para dentro do fogo, explodindo em cadeia.
- **Contra:** inimigos molhados e o Veio Cinza Fria.

### 4.2 Arqueira: "Rio Gelado"

- **Núcleo:** Agulha de Sincelo (1), Pena de Garça Branca (19) e Dente Rachado (2).
- **Apoio:** Cantil Furado (7) e Lágrima de Poço (9).
- **Laço:** a esquiva molha o chão, a flecha carregada atravessa e aplica Gelo, e o inimigo molhado congela. O Dente Rachado dá +40% no congelado e cura ao estilhaçar. Cada reação com Água devolve 2 acertos de recarga.
- **Pico:** uma fila de aranhas congelada inteira num só tiro e estilhaçada no golpe seguinte.

### 4.3 Maga: "Tempestade na Bacia"

- **Núcleo:** Cristal Rachado (21) ×2, Dente de Ouvidor (5) ×2 e Garrafa de Tempestade (6).
- **Apoio:** Fio de Cobre Torcido (4), e Anel de Fulgurito (22) se aparecer.
- **Laço:** o Raio Bifurcado salta 3 vezes entre alvos molhados, a Corrente atordoa 2 s e a esquiva eletrifica a poça.
- **Pico:** a sala inteira parada no atordoamento enquanto a Maga desliza pela água.
- **Risco:** a Maga precisa de água. Funciona melhor com a Arqueira ou no Andar 3.

### 4.4 Clérigo: "Altar Ambulante"

- **Núcleo:** Terço de Sal Grosso (23) ×2, Relicário de Ossos (14) e Lâmpada de Vigília (24).
- **Apoio:** Pitada Bento (13) e conjunto Sal 2.
- **Laço:** a Coluna pinta Sal nos aliados, e todo golpe deles consagra o chão. As células consagradas curam, o excesso de cura vira escudo e a Purga cura o grupo.
- **Pico:** o grupo atravessando uma maré de Afundados num tapete branco que cura.

### 4.5 Dupla co-op: Arqueira e Maga, "Casca e Corrente"

- **Arqueira:** Bolsa de Neve Velha (3), Meia-Chave do Norte (26) e Aljava Encharcada (20).
- **Maga:** Meia-Chave do Sul (27), Garrafa de Tempestade (6) e Dente de Ouvidor (5).
- **Laço:** a Arqueira molha a área e põe Casca de Gelo na Maga. A Maga entra na poça e eletrifica. A Casca absorve o raio e carrega o próximo golpe dela com Estalo. Com as Meias-Chaves ligadas, cada Estilhaço também vira Corrente.
- **Pico:** a Maga parada no meio de uma poça elétrica, intocada e com brilho de gelo, enquanto tudo em volta treme.
- **Leitura:** esse é o novo "Visgo isolante". Agora a proteção é de gelo, que é visível e derrete.

### 4.6 Dupla co-op: Cavaleiro e Clérigo, "Vela e Juramento"

- **Cavaleiro:** Juramento de Ferro (18), Vela Gêmea A (28) e Carvão no Bolso (11).
- **Clérigo:** Vela Gêmea B (28), Lâmpada de Vigília (24) e Terço de Sal Grosso (23).
- **Laço:** o Cavaleiro toma a frente e acumula Juramentos com o dano que o grupo leva. O Clérigo mantém o escudo dele. Quando os dois acertam juntos, sai um Clarão que interrompe a telegrafia do chefe. O finalizador do Cavaleiro gasta 5 Juramentos (+30%) no chefe atordoado.
- **Pico:** cortar a telegrafia do chefe com o Clarão e descarregar o finalizador cheio.

---

## Parte 5. Regras de co-op para itens

1. **Penduricalho é individual.** Fica no cinto de quem pegou e aparece no modelo daquele herói.
2. **O baú de relíquia é por herói.** Cada herói abre a própria escolha de 3, e as escolhas aparecem ao mesmo tempo (ninguém espera ninguém). O baú pesa a escolha pela classe de quem abre.
3. **Passar para o colega:** o herói pode **Desatar** e jogar um Penduricalho para um colega. Se for no mesmo andar em que pegou, não tem custo. Depois disso, o item perde 1 cópia (uma argola fica no chão). Assim o grupo pode montar a build em conjunto, sem virar um mercado infinito.
4. **Compartilhado:**
   - **Graças** valem para o grupo todo;
   - o **Veio** vale para todos;
   - a **Carga** é individual, mas o saldo do Penhorista é do grupo (qualquer um compra com os sacos de todos, e a UI mostra de quem saiu);
   - **Lapidação** é individual.
5. **Metades:** as Metades só ligam em heróis diferentes. Elas mostram a "outra metade" no baú do colega com peso dobrado, para o par se completar.
6. **Morte e Desbotado:** o Desbotado mantém o cinto, e os Penduricalhos ficam sem cor até ele ser revivido. Se o herói morrer de vez, o cinto vai para a mochila (os colegas podem pegar até 2 Penduricalhos).
7. **Escala por número de jogadores:** baús de relíquia por andar = 3 + o número de jogadores. Jogando solo, o herói começa com 1 espaço a mais e o conjunto Laço vira "você mesmo" (ex.: Metades ligam sozinhas com 50% do efeito).
8. **Amaldiçoadas com "PREÇO, grupo":** precisam do aceite de todos. Cada jogador aperta o botão, e o Altar mostra quem já aceitou.

---

## Parte 6. Meta-progressão entre Descidas

Usa as moedas que já existem: **ouro de Pendura** e **Lastro**.

| O que | Como abre | Efeito |
|---|---|---|
| **Livro da Guilda** (registro) | Despachar um Penduricalho novo pelo cabo (ele vai para a Sede) | Registra o Penduricalho no grupo de sorteio. **Um item novo só aparece no baú depois de registrado uma vez.** Começa com 18 dos 30 |
| **Bancada do Ourives** | 1.000 de ouro | Gasta Lastro para "banir" 1 Penduricalho do sorteio (até 5). É o controle de build sem roubar a surpresa |
| **Lapidário** | Grau 6 | Abre a 3ª e a 4ª Lapidação de cada técnica (pagas com Lastro, uma vez) |
| **Cinto de Couro Cru** | Grau 12 | +1 espaço no cinto no início |
| **Mesa de Juramentos** | 1 chefe derrotado com cada classe | Escolhe 1 Penduricalho Chumbo inicial por classe (de 3 registrados) |
| **Talentos por herói** (Árvore do Prumo) | Lastro, comprado por herói | Grupos de 3 que revelam o próximo grupo, e o jogador escolhe quais ficam ativos (até 5). Exemplos: +10 de vida; +1 pincelada inicial; +10% de dano em Afundados; reviver 15% mais rápido. **Comprado por herói, não pelo grupo** |
| **Lendária por feito** | Completar a Árvore do Prumo, matar a Senhora das Âncoras ou chegar ao Fundo | Registra o Coração de Goela e mais 2 Ouro-de-Goela futuras |

**Regra de design:** a meta-progressão abre **opções** (registro, banimento, Lapidações, inicial) mais do que **números** (+vida). O teto de números permanentes é +15% de poder total.

---

## Parte 7. UI de escolha e de inventário

**Escolha de 3 (baú):**
- três cartas penduradas por cordas sobre a mesa, que balançam com a Respiração;
- cada carta mostra:
  - o ícone (cor da matéria, recorte do estilo, símbolo do papel);
  - o nome;
  - **1 linha de efeito** com o número em destaque;
  - as etiquetas;
  - o **fio dourado** quando completa um conjunto ("+1 → Gelo 2/3");
- segurar o botão de Info mostra o texto longo e o que ele completa no cinto dos colegas;
- a escolha não pausa o co-op online. A sala fica limpa quando o baú abre, então não há risco.

**Cinto (inventário):**
- a barra inferior, por herói, tem os espaços em fila;
- os conjuntos ativos aparecem como **contas acesas** em cima dos ícones (ex.: 3 contas azuis = Gelo 3/3);
- no menu de pausa fica a **Folha da Build**: cinto, técnicas com Lapidações, conjuntos ativos e as Metades ligadas, com o nome do colega.

**Legibilidade em combate:**
- o efeito de um Penduricalho que dispara pisca no ícone do cinto e faz um som de tilintar próprio por família;
- o Ouro-de-Goela tem som e brilho exclusivos, para todo mundo saber que alguém "quebrou" a build.

---

## Parte 8. Especificação técnica para o Godot 4

### 8.1 Dados (JSON)

Cada Penduricalho fica num arquivo em `res://dados/penduricalhos/`, ou todos juntos num `penduricalhos.json`. Exemplo:

```json
{
  "id": "bolsa_neve_velha",
  "nome": "Bolsa de Neve Velha",
  "raridade": "prata",
  "materia": "gelo",
  "estilo": "laco",
  "papel": "ponte",
  "pilha_max": 2,
  "classe": null,
  "metade_de": null,
  "maldicao": null,
  "tags": ["casca", "co-op"],
  "registro_inicial": false,
  "texto_curto": "Casca de Gelo em aliado +{dur}s; ao absorver raio, carrega Estalo.",
  "efeitos": [
    {
      "gancho": "on_status_aplicado",
      "filtro": {"status": "casca_gelo", "alvo": "aliado", "fonte": "eu"},
      "acao": "estender_status",
      "params": {"segundos": 2.0},
      "pilha": {"modo": "decrescente", "fatores": [1.0, 0.7]}
    },
    {
      "gancho": "on_status_absorveu",
      "filtro": {"status": "casca_gelo", "materia_absorvida": "estalo"},
      "acao": "carregar_proximo_golpe",
      "params": {"materia": "estalo", "forca": 0.75},
      "alvo_efeito": "portador_do_status"
    }
  ]
}
```

Exemplo de Amaldiçoada:

```json
{
  "id": "dente_de_sino",
  "raridade": "amaldicoada",
  "materia": "neutra", "estilo": "oracao", "papel": "colheita",
  "pilha_max": 1,
  "efeitos": [
    {"gancho": "passivo", "acao": "mod_stat", "params": {"stat": "recarga_tecnica_mult", "valor": 2.0}},
    {"gancho": "passivo", "acao": "mod_stat", "params": {"stat": "dano_tecnica_pct", "valor": 30}}
  ],
  "maldicao": {
    "preco": [{"gancho": "on_fase_respiracao", "filtro": {"fase": "prende"}, "acao": "bloquear_acao", "params": {"acao": "esquiva"}}],
    "escopo": "individual",
    "quebra": {"evento": "on_skill_acertou", "filtro": {"fase": "prende", "sem_dano": true}, "contagem": 5},
    "apos_quebra": {"escala_beneficio": 0.5, "remove_preco": true}
  }
}
```

Exemplo de Metade:

```json
{
  "id": "meia_chave_norte",
  "metade_de": {"par": "meia_chave_sul", "distancia_max": 8.0, "outro_heroi": true},
  "efeitos_ligado": [
    {"gancho": "on_reaction", "filtro": {"reacao": "estilhaco"}, "acao": "disparar_reacao", "params": {"reacao": "corrente", "forca": 0.75, "sem_agua": true}}
  ]
}
```

Conjuntos ficam em `conjuntos.json`: `{"id": "gelo", "tipo": "materia", "limiares": {"2": [...efeitos], "3": [...efeitos]}}`.

Pesos e tabelas de sorteio ficam em `sorteio.json`: os pesos por andar e raridade, a garantia (`"garantia_prata_apos": 4`) e a regra de 1 de 3 (`"min_materia_propria": 1, "min_familia_nova": 1`).

### 8.2 Componentes e autoloads

| Peça | Tipo | Papel |
|---|---|---|
| `BancoPenduricalhos` | autoload | Lê o JSON, valida o esquema na carga (falha alto em dev) e dá `get_def(id)` |
| `Sorteio` | autoload (só no host) | `rolar_escolha(heroi, fonte) -> Array[StringName]`. Aplica pesos, registro do Livro, banimentos, garantia e Metades |
| `Cinto` | `Node` filho de cada herói | Espaços, pilhas, conjuntos ativos e a lista de efeitos instanciados |
| `BarramentoCombate` | autoload | Sinais de gancho. Todos os eventos de combate passam por aqui |
| `Status` | `Node` em cada entidade | Status com duração, força, fonte e pilhas |
| `Quimica` | autoload | A tabela de reações e o Veio. Emite `reacao_disparada` |

### 8.3 API do Cinto

```gdscript
class_name Cinto extends Node

signal penduricalho_ganho(id: StringName, pilhas: int)
signal penduricalho_perdido(id: StringName)
signal conjunto_mudou(conjunto: StringName, nivel: int)

func conceder(id: StringName, origem: StringName = &"bau") -> bool
    # true se coube. Se já tem: empilha até pilha_max (não usa espaço novo).
    # Se não cabe: devolve false e a UI oferece "Desatar".
func remover(id: StringName, pilhas: int = 1) -> void
func desatar(id: StringName, para: Node = null) -> void   # cai no chão ou vai ao colega
func pilhas(id: StringName) -> int
func tem(id: StringName) -> bool
func espacos_livres() -> int
func nivel_conjunto(conjunto: StringName) -> int
func valor_empilhado(base: float, modo: StringName, n: int, fatores := []) -> float
    # "linear": base*n | "decrescente": base*sum(fatores[0..n-1]) | "teto": min(base*n, teto)
func stat(nome: StringName) -> float   # soma dos mod_stat passivos, com cache invalidado no ganho e na perda
```

### 8.4 Ganchos (BarramentoCombate)

Todo gancho manda **um dicionário de contexto** (`ctx`) com chaves fixas: `fonte`, `alvo`, `dano`, `materia`, `forca`, `posicao`, `tags`. Os efeitos podem **mudar** o `ctx` nos ganchos `pre_*`.

| Sinal | Quando | ctx extra |
|---|---|---|
| `pre_hit(ctx)` | Antes de aplicar o dano. Os efeitos podem multiplicar o dano ou adicionar matéria | `golpe_idx`, `e_finalizador`, `e_critico` |
| `on_hit(ctx)` | Depois do dano | `dano_final`, `matou` |
| `on_kill(ctx)` | O alvo morreu | `status_no_alvo: Array` |
| `on_dodge(ctx)` | A esquiva começou | `perfeita: bool`, `celula` |
| `on_skill(ctx)` | A técnica foi usada | `tecnica_id`, `cargas_restantes` |
| `on_skill_acertou(ctx)` | A técnica acertou alguém | idem, mais `alvos` |
| `on_reaction(ctx)` | A Quimica disparou uma reação | `reacao`, `forca`, `participantes: Array[Node]`, `celulas` |
| `on_status_aplicado(ctx)` | Um status entrou | `status`, `duracao` |
| `on_status_absorveu(ctx)` | Uma casca ou escudo absorveu algo | `status`, `materia_absorvida`, `quantidade` |
| `on_aliado_ferido(ctx)` | Um aliado a até X m levou dano | `distancia` |
| `on_reviver(ctx)` | Alguém foi revivido | `quem_reviveu`, `revivido` |
| `on_fase_respiracao(ctx)` | Inspira, Prende ou Expira | `fase` |
| `on_carga_mudou(ctx)` | Os quilos do herói mudaram | `kg_antes`, `kg_depois` |

**Ordem de execução em um gancho:**
1. Efeitos com prioridade, nesta ordem: `mod` (modificam o ctx), `gatilho` (disparam algo) e `colheita` (cura, recurso).
2. Entre efeitos da mesma prioridade, a ordem é a de chegada no cinto.

**Proteção contra laço infinito:**
- um efeito disparado por outro efeito leva `ctx.profundidade += 1`;
- o barramento ignora tudo com `profundidade > 3`;
- toda reação disparada por Penduricalho tem `recarga_interna` (padrão 0,5 s por fonte).

### 8.5 Efeitos de status

```gdscript
class_name Status extends Node
# Cada entrada: {id, fonte, forca, restante, pilhas, dados}
func aplicar(id: StringName, fonte: Node, duracao: float, forca := 1.0, pilhas := 1) -> void
func remover(id: StringName) -> void
func tem(id: StringName) -> bool
func estender(id: StringName, segundos: float) -> void
func absorver(materia: StringName, quantidade: float) -> float  # devolve o que sobrou
```

| Status | Visual (legibilidade) | Regras |
|---|---|---|
| `molhado` | brilho escuro e pingos | Conduz a Corrente. Apaga a queimadura (exceto com a Brasa Teimosa) |
| `queimando` | bordas laranja | Dano por segundo. Não acumula pilhas, só renova |
| `congelado` | casca azul opaca | Para o alvo. O próximo golpe com Estalo ou um golpe pesado estilhaça. Chefes ficam só 40% do tempo |
| `casca_gelo` (aliado) | casca azul translúcida com fissuras que aumentam conforme absorve | Absorve dano. Anula Corrente e Estática Morta. Derrete em 3 s |
| `eletrificado` | faíscas | Atordoado. Encadeia em vizinhos molhados |
| `consagrado` (célula) | pó branco | Cura aliados e machuca mortos-vivos |
| `esporado` | pontos verdes | Alimenta o Fulgor e a Floração |
| `afundado` (célula) | preto que bebe a cor | Ver as reações ruins |
| `juramento` (Cavaleiro) | contas na ombreira | Pilhas até 5 |

### 8.6 Rede (co-op online)

- **O host é a autoridade** de sorteio, `conceder`, ganchos com chance e reações. Os clientes mandam apenas a intenção ("escolhi a carta 2", "desatar X para Y").
- O sorteio usa `RandomNumberGenerator` com uma semente por corrida e outra por herói, para a escolha poder ser reproduzida em replay e em depuração.
- O cinto é replicado como `{id: pilhas}` num `MultiplayerSynchronizer` por herói. Os efeitos rodam no host, e o cliente só toca o pisca, o tilintar e o número.
- As Metades são checadas no host a cada 0,25 s (distância e par). O estado ligado ou desligado vai como um bit por herói.

### 8.7 Testes automáticos mínimos

- Empilhar além de `pilha_max` devolve false e não muda nada.
- `valor_empilhado` cobre os modos linear, decrescente e teto.
- O laço Estilhaço → Corrente → Congelar → Estilhaço para na profundidade 3.
- Amaldiçoada: a condição de quebra remove o preço e escala o benefício.
- Sorteio com semente fixa sempre devolve as mesmas 3 cartas e respeita a garantia de Prata.

---

## Fontes

Nenhuma destas páginas abriu pela rede nesta sessão. As informações vêm dos trechos que a busca retornou.

- Steam, página do jogo: https://store.steampowered.com/app/1135230
- Steam, pacote (7 armas, 9 mods por arma, 20 skills, mais de 100 relíquias): https://store.steampowered.com/sub/385995
- SteamDB, patch notes do Acesso Antecipado (2 armas, 12 skills, mais de 60 gemas e relíquias): https://steamdb.info/patchnotes/8586184/
- SteamDB, atualização 1.2 (relíquia lendária ao completar a Ember Tree; reroll da loja): https://steamdb.info/patchnotes/12754237
- SteamDB, Skills Mastery (upgrades de skill; acertos para recarregar): https://steamdb.info/patchnotes/14318990
- SteamDB, outras notas (Ember Shrine, mods de arma): https://steamdb.info/patchnotes/12201353
- Xbox Wire, "How Ember Knights was Built from the Ground Up for Co-op" (Combustion Stone, Fury Charm, Guardian Bow, sinergias para co-op): https://news.xbox.com/en-us/2025/10/22/ember-knights-co-op-xbox/
- Xbox Store, Heroes of the Nexus Edition (1 a 4 jogadores, crossplay, 2 armas e 9 skills novas): https://www.xbox.com/en-US/games/store/ember-knights-heroes-of-the-nexus-edition/9p8x48ggw98h
- Pro Game Guides, todos os upgrades (Ember Tree, grupos de 3, co-op individual): https://progameguides.com/ember-knights/all-upgrades-in-ember-knights-explained/
- Pro Game Guides, melhores upgrades (Thick Skin, Fury, Slayer): https://progameguides.com/ember-knights/best-upgrades-to-pick-in-ember-knights/
- Pro Game Guides, lojas (aparecem depois de minichefes e só vendem o que já foi desbloqueado): https://progameguides.com/ember-knights/where-are-the-shops-in-ember-knights/
- Pro Game Guides, melhores relíquias: https://progameguides.com/guides/best-relics-to-choose-in-ember-knights/
- Pro Game Guides, melhores skills (2 skills por vez, por arma): https://progameguides.com/ember-knights/best-skills-in-ember-knights/
- Pro Game Guides, review: https://progameguides.com/ember-knights/should-i-buy-ember-knights-ember-knights-review/
- TryHardGuides, review ("não tem medo de te deixar OP"): https://tryhardguides.com/ember-knights-review/
- PC Gamer: https://www.pcgamer.com/ember-knights-release-date-trailer-pcgs-2023
- Treyex Gaming, tier list de relíquias: https://www.treyexgaming.com/ember-knights-relic-tier-list
- Player.one, mods de arma: https://player.one/ember-knights-players-can-now-mod-their-weapons-latest-update-150295
- Nintendo Everything, Skills Mastery: https://nintendoeverything.com/ember-knights-skills-mastery-update-out-now-on-switch-patch-notes
- Fonte de baixa confiança (Warrior Wisp e os quatro status): https://kejiffita.pages.dev/posts/best-skills-in-ember-knights-ranked
