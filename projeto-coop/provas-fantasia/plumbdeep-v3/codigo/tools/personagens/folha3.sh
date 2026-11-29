#!/bin/bash
# Faixas da folha de modelo v3b (Forward+) em out3/folha/ ; depois: python3 tools2/modelo3.py
cd $(dirname $0)/../..
R=${R:-fplus}
O=out/folha; mkdir -p $O
L="az=30 el=45 key=2.3 keycor=fff0dc quente=0.35 luzp=0.35 bg=#23262e"
tools/run.sh $R 2400x720 $O/a.png cena=folha of=3 who=cavaleiro,arqueira yaws=0,40,90 dx=0.75 size=1.3 cy=0.46 pitch=12 $L
tools/run.sh $R 2400x720 $O/b.png cena=folha of=3 who=maga,clerigo yaws=0,40,90 dx=0.75 size=1.36 cy=0.5 pitch=12 $L
tools/run.sh $R 2400x760 $O/c.png cena=folha of=3 who=carnical,isca,guarda yaws=10,50 dx=0.95 size=2.1 cy=0.72 pitch=12 $L
# costas e vista de cima (câmera de jogo de perto)
tools/run.sh $R 2400x520 $O/d.png cena=folha of=3 who=cavaleiro,arqueira,maga,clerigo yaws=180,0 dx=0.75 size=1.6 cy=0.05 pitch=62 $L
# câmera de jogo real (46°, 16 m, fov 28 recortado) e silhueta
tools/run.sh $R 2400x700 $O/j.png cena=jogo of=3 who=cavaleiro,arqueira,maga,clerigo,carnical,isca,guarda dx=1.25 fov=11 yaw=20
tools/run.sh $R 2400x700 $O/s.png cena=jogo of=3 who=cavaleiro,arqueira,maga,clerigo,carnical,isca,guarda dx=1.25 fov=11 yaw=20 mask=1
# poses-chave de locomoção e reação
tools/run.sh $R 2400x500 $O/e.png cena=tiras of=3 itens=cavaleiro:idle:70,cavaleiro:anda:0,cavaleiro:anda:11,cavaleiro:corre:7,arqueira:idle:70,arqueira:anda:0,arqueira:anda:10,arqueira:corre:6,maga:anda:11,maga:corre:7 yaw=70 dx=0.7 size=1.55 cy=0.52 pitch=12 $L chao=0
tools/run.sh $R 2400x500 $O/f.png cena=tiras of=3 itens=clerigo:anda:0,clerigo:anda:11,clerigo:corre:7,cavaleiro:bloqueio:20,cavaleiro:recepcao:16,arqueira:recepcao:22,maga:recepcao:14,clerigo:bencao:22,cavaleiro:dano:4,arqueira:queda:30:-30 yaw=60 dx=0.7 size=1.55 cy=0.52 pitch=12 $L chao=0
tools/run.sh $R 1440x560 $O/g1.png cena=tiras of=3 itens=carnical:anda:13,carnical:telegrafa:20,carnical:ataque:6,isca:anda:10,isca:telegrafa:24,isca:ataque:6 yaw=60 dx=0.78 size=1.6 cy=0.5 pitch=12 $L chao=0
tools/run.sh $R 960x560 $O/g2.png cena=tiras of=3 itens=guarda:telegrafa:30,guarda:ataque:6,guarda:desmonta:22:-20 yaw=60 dx=1.25 size=2.4 cy=0.8 pitch=12 $L chao=0
python3 -c "
from PIL import Image
a=Image.open('$O/g1.png');b=Image.open('$O/g2.png');c=Image.new('RGB',(2400,560));c.paste(a,(0,0));c.paste(b,(1440,0));c.save('$O/g.png')"
