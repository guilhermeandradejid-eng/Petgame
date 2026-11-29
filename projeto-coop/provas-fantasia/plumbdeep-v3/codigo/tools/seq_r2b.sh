#!/bin/bash
# Rodada 2b: 9 quadros (antecipação, pico, decaimento) de Visgo, Corrente, Bênção e Faísca, ANTES (out/proj_antes_r2b,
# os arquivos de bak_r2b/) e DEPOIS (proj), no nível iPhone (Compatibility) a 640x360: out/r2b/seq/<lado>_<nome>_<i>.png
cd $(dirname $0)/..
O=out/r2b/seq; mkdir -p $O
declare -A SQ
SQ[visgo]="arena 44 50 53 56 60 70 90 110 128"
SQ[corrente]="arena 84 88 92 95 97 100 108 120 140"
SQ[bencao]="arena 224 232 238 242 246 252 262 276 296"
SQ[faisca]="ataques 364 368 371 374 376 378 382 390 404"
for lado in antes depois; do
  PJ=$PWD/proj; [ $lado = antes ] && PJ=$PWD/out/proj_antes_r2b
  for n in visgo corrente bencao faisca; do
    set -- ${SQ[$n]}; C=$1; shift
    i=0
    for S in "$@"; do
      PROJ_DIR=$PJ TMO=600 nice -n 5 tools/run_p.sh ${R:-compat} 640x360 $O/${lado}_${n}_$i.png cena=$C modo=quadro s=$S frames=40 > /dev/null 2>&1 &
      i=$((i+1))
      while [ $(jobs -r | wc -l) -ge ${PAR:-3} ]; do sleep 1; done
    done
  done
done
wait
echo FIM
