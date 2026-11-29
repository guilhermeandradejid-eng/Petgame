#!/bin/bash
# ver.sh nome anim "q1 q2 ..." [yaw_lado] : tira de cima (câmera alta) + de lado -> out3/v_<nome>_<anim>.png
cd $(dirname $0)/..
N=$1; A=$2; Q=$3; Y=${4:-70}; S=${SIZE:-1.6}
I=""; for f in $Q; do I="$I,$N:$A:$f"; done
n=$(echo $Q | wc -w); W=$((n*230))
L="az=30 el=50 key=2.2 keycor=fff0dc quente=0.2 luzp=0.0 chao=0 bg=#3a3d46"
tools/run.sh fplus ${W}x380 out3/_t1.png cena=tiras of=3 itens=${I:1} yaw=0 dx=0.9 size=$S cy=0.0 pitch=62 $L > /dev/null
tools/run.sh fplus ${W}x380 out3/_t2.png cena=tiras of=3 itens=${I:1} yaw=$Y dx=0.9 size=$S cy=0.45 pitch=12 $L > /dev/null
python3 - "$Q" out3/v_${N}_${A}.png <<'PY'
import sys
from PIL import Image, ImageDraw
a=Image.open('out3/_t1.png'); b=Image.open('out3/_t2.png')
c=Image.new('RGB',(a.width,a.height+b.height)); c.paste(a,(0,0)); c.paste(b,(0,a.height))
d=ImageDraw.Draw(c); q=sys.argv[1].split(); w=a.width/len(q)
for i,f in enumerate(q): d.text((i*w+6,4),f,fill=(255,255,255))
c.save(sys.argv[2])
PY
echo out3/v_${N}_${A}.png
