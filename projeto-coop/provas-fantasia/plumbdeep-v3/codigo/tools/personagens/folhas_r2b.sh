#!/bin/bash
# Rodada 2b (cópia da rodada 1, saída em out/r2b/f): renders das folhas de personagem (closes, cores, texturas em close, deformação em argila) em out/r1/f/.
# Depois: python3 tools/personagens/folhas_r2b.py
cd $(dirname $0)/../..
O=out/r2b/f; mkdir -p $O
R=fplus
# closes de rosto e busto em luz de caverna (fria de cima + quente da lanterna), 4 heróis
for i in 0 1 2 3; do
  W=$(python3 -c "print(['cavaleiro','arqueira','maga','clerigo'][$i])")
  CX=$(python3 -c "print([-0.93,-0.31,0.31,0.93][$i])")
  YW=$(python3 -c "print([18,18,18,-28][$i])")
  nice -n 5 tools/run.sh $R 560x560 $O/close_$i.png cena=close of=3 who=cavaleiro,arqueira,maga,clerigo dx=0.62 cy=0.62 dist=3.2 ch=0.12 yaw=$YW fov=11.5 cx=$CX frames=3 > /dev/null
done
# a 3 m, na luz da lanterna (corpo inteiro, câmera de jogo próxima)
nice -n 5 tools/run.sh $R 2240x620 $O/close3m.png cena=close of=3 who=cavaleiro,arqueira,maga,clerigo dx=0.75 cy=0.48 dist=3.0 ch=0.9 yaw=18 fov=38 quente=1.0 frames=3 > /dev/null
# cores: cada herói com as 4 cores de jogador + dois da mesma classe lado a lado
L="az=30 el=45 key=2.3 keycor=fff0dc quente=0.35 luzp=0.35 bg=#23262e"
for w in cavaleiro arqueira maga clerigo; do
  nice -n 5 tools/run.sh $R 2400x560 $O/cores_$w.png cena=cores of=3 who=$w dx=0.75 size=1.25 cy=0.5 pitch=14 $L > /dev/null
done
nice -n 5 tools/run.sh $R 2400x700 $O/cores_jogo.png cena=jogo of=3 who=cavaleiro,cavaleiro,arqueira,arqueira,maga,maga,clerigo,clerigo cores=f0a030,3e7cf0,38d4e4,c8323c,f0a030,38d4e4,3e7cf0,c8323c dx=1.0 fov=12 yaw=20 > /dev/null
# deformação (argila): poses extremas e closes de junta
B="az=30 el=45 key=2.3 keycor=fff0dc quente=0.25 luzp=0.0 bg=#2a2c33 barro=1"
nice -n 5 tools/run.sh $R 2400x700 $O/def_a.png cena=tiras of=3 itens=arqueira:tiro_carregado:30:40,cavaleiro:ataque3:26:70,cavaleiro:recepcao:14:20,clerigo:ataque3:34:60 dx=0.95 size=1.55 cy=0.5 pitch=12 $B chao=0 > /dev/null
nice -n 5 tools/run.sh $R 2400x700 $O/def_b.png cena=tiras of=3 itens=clerigo:bencao:22:20,cavaleiro:bloqueio:20:30,maga:ataque3:30:30,arqueira:ataque2:10:60 dx=0.95 size=1.55 cy=0.5 pitch=12 $B chao=0 > /dev/null
nice -n 5 tools/run.sh $R 600x600 $O/junta_cot.png cena=junta of=3 who=arqueira anim=tiro_carregado t=30 osso=forearm.R caz=60 cel=10 dist=0.55 fov=30 $B > /dev/null
nice -n 5 tools/run.sh $R 600x600 $O/junta_joe.png cena=junta of=3 who=cavaleiro anim=ataque3 t=26 osso=shin.L caz=80 cel=8 dist=0.6 fov=30 $B > /dev/null
nice -n 5 tools/run.sh $R 600x600 $O/junta_omb.png cena=junta of=3 who=clerigo anim=bencao t=22 osso=upperarm.L caz=40 cel=15 dist=0.6 fov=30 $B > /dev/null
nice -n 5 tools/run.sh $R 600x600 $O/junta_agach.png cena=junta of=3 who=clerigo anim=ataque3 t=34 osso=thigh.R caz=70 cel=10 dist=0.65 fov=30 $B > /dev/null
# texturas em close no motor (madeira+tinta lascada do escudo, aço martelado fosco, cabelo/barba em tufos)
nice -n 5 tools/run.sh $R 800x800 $O/tex_escudo.png cena=junta of=3 who=cavaleiro anim=idle t=0 osso=escudo caz=-60 cel=5 dist=0.5 fov=30 quente=0.6 > /dev/null
nice -n 5 tools/run.sh $R 800x800 $O/tex_aco.png cena=junta of=3 who=cavaleiro anim=idle t=0 osso=chest caz=20 cel=10 dist=0.42 fov=30 quente=0.6 > /dev/null
nice -n 5 tools/run.sh $R 800x800 $O/tex_barba.png cena=junta of=3 who=clerigo anim=idle t=0 osso=head caz=25 cel=5 dist=0.6 oy=-0.02 fov=30 quente=0.6 > /dev/null
echo FIM
python3 tools/personagens/folhas_r2b.py
