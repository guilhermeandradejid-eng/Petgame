#!/bin/bash
# ataques.mp4 e anim.mp4 (1280x720, Forward+, 60 fps)
cd $(dirname $0)/..
P=$(pwd)
for c in ataques anim; do
  rm -rf out3/clip_$c; mkdir -p out3/clip_$c
  N=700; [ $c = anim ] && N=510
  TMO=5000 EXTRA="--write-movie $P/out3/clip_$c/q.png" nice -n 5 tools/run.sh fplus 1280x720 out3/clip_${c}_run.png cena=$c of=3 frames=$N pc=1
  rm -f out3/clip_$c/q.wav
  tools/codificar.sh out3/clip_$c entrega3/$c; rm -f entrega3/$c.gif
done
echo FIM
