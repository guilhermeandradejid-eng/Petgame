#!/bin/bash
# build.sh [tex] nome... : exporta em paralelo (2 por vez), loga em out3/exp_<nome>.log
cd $(dirname $0)/..
TEX=${TEX:-1024}
for n in "$@"; do
  nice -n 5 python3 tools2/exportar2.py proj --tex $TEX $n > out3/exp_$n.log 2>&1 &
  while [ $(jobs -r | wc -l) -ge ${PAR:-4} ]; do sleep 1; done
done
wait
grep -hE "^[a-z_]+ \{|Error|Traceback|line [0-9]+" out3/exp_*.log | grep -v "Draco\|MeshOpt"
