#!/bin/bash
# Rodada 2b: re-renderiza TODAS as entregas (vídeos, quadros, folhas) em sequência. Partes: ETAPAS="clip atq quadros ef seq folhas modelo"
cd $(dirname $0)/..
P=$PWD
O=out/r2b; mkdir -p $O
T0=$(date +%s)
enc() { ffmpeg -y -loglevel error -framerate 60 -start_number 0 -i $1/q%08d.png -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p -movflags +faststart -an $2; }
for E in ${ETAPAS:-clip atq quadros ef seq folhas modelo}; do
case $E in
clip)
  rm -rf $O/clip; mkdir -p $O/clip
  TMO=5000 EXTRA="--write-movie $P/$O/clip/q.png" nice -n 5 tools/run.sh fplus 1280x720 $O/clip_run.png cena=arena modo=clipe frames=470 pc=1
  rm -f $O/clip/q.wav; enc $O/clip $O/clip.mp4 ;;
atq)
  rm -rf $O/atq; mkdir -p $O/atq
  TMO=7000 EXTRA="--write-movie $P/$O/atq/q.png" nice -n 5 tools/run.sh fplus 1280x720 $O/atq_run.png cena=ataques modo=clipe frames=900 pc=1
  rm -f $O/atq/q.wav; enc $O/atq $O/ataques.mp4 ;;
quadros)
  TMO=1500 nice -n 5 tools/run.sh fplus 1920x1080 entrega/beauty.png cena=arena modo=quadro s=96 frames=24 pc=1 cam=0.4,0.9,1.4,12.5,21,-4,36 &
  TMO=1500 nice -n 5 tools/run.sh fplus 1920x1080 entrega/vista.png cena=vista frames=4 fov=50 pc=1 &
  wait
  nice -n 5 tools/run.sh compat 1280x720 entrega/stress.png cena=estresse frames=20 &
  nice -n 5 tools/run.sh compat 1280x720 out/stress_mask.png cena=estresse frames=20 mascara=1 &
  wait
  python3 tools/portoes.py entrega/stress.png out/stress_mask.png entrega/portoes 4 > $O/portoes.log 2>&1 ;;
ef)
  rm -f $O/ef/*.png
  L="arena:56:visgo arena:96:corrente arena:180:descendente arena:218:escudo ataques:377:estalo ataques:300:flecha ataques:628:esmagamento arena:248:bencao arena:264:prumo arena:276:morte" MODOS="fplus compat" PAR=3 tools/efeitos_r2b.sh ;;
seq)
  tools/seq_r2b.sh ;;
folhas)
  tools/personagens/folhas_r2b.sh ;;
modelo)
  TMO=900 tools/personagens/folha3.sh > $O/folha3.log 2>&1
  python3 tools/personagens/modelo3.py out/folha entrega/modelo.png ;;
esac
echo "== $E $(( $(date +%s) - T0 )) s"
done
echo FIM
