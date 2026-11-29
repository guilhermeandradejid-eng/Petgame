#!/bin/bash
# Copia a versão final para o repositório (sem commit): mídia (jpg q88 até 2400 px; sem vídeos, a pedido), notas e código.
set -e
cd $(dirname $0)/..
R=/home/user/Petgame/projeto-coop/provas-fantasia/plumbdeep-v3
mkdir -p $R/midia $R/codigo
for n in beauty vista stress modelo efeitos efeitos_antes_depois cenario_antes_depois deformacao texturas closes cores; do
  [ -f entrega/$n.png ] && python3 -c "
from PIL import Image
im=Image.open('entrega/$n.png').convert('RGB')
if im.width>2400: im=im.resize((2400,int(im.height*2400/im.width)),Image.LANCZOS)
im.save('$R/midia/$n.jpg',quality=88,optimize=True,progressive=True)"
done
cp entrega/notas.md $R/notas.md
rm -rf $R/codigo/tools $R/codigo/proj
mkdir -p $R/codigo/tools $R/codigo/proj
tar --exclude=__pycache__ -cf - -C tools . | tar -xf - -C $R/codigo/tools
tar --exclude=.godot --exclude='*.import' --exclude=./assets/glb --exclude=./assets/tex --exclude='*.png' --exclude='*.log' --exclude='*.mp4' --exclude='*.wav' --exclude='*.zip' -cf - -C proj . | tar -xf - -C $R/codigo/proj
mkdir -p $R/codigo/frentes/efeitos && rm -rf $R/codigo/frentes/efeitos/tools && cp -r efeitos/tools $R/codigo/frentes/efeitos/tools
ls -la $R/midia; du -sh $R/midia $R/codigo
