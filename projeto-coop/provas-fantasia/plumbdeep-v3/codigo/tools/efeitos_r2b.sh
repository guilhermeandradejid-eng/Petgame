#!/bin/bash
# quadros dos efeitos r2b: out/r2b/ef/<modo>_<i>_<nome>[_<sufixo>].png ; L pode ser sobrescrito pelo ambiente
cd /tmp/claude-0/-home-user-Petgame/d82ab3ff-e832-5e99-9156-5bd6d07186e0/scratchpad/plumbdeep-v3
O=out/r2b/ef; mkdir -p $O
L=${L:-"arena:56:visgo arena:96:corrente arena:180:descendente arena:218:escudo ataques:377:estalo ataques:300:flecha ataques:628:esmagamento arena:248:bencao"}
RES=${RES:-800x450}
for R in ${MODOS:-compat}; do
  i=0
  for it in $L; do
    IFS=: read C S N <<< "$it"
    P=""; [ $R = fplus ] && P="pc=1"
    X=""; [ $N = morte ] && X="cam=6.0,0.5,4.8,5.0,26,-12,30"
    TMO=900 nice -n 5 tools/run.sh $R $RES $O/${R}_${N}_${S}${SUF}.png cena=$C modo=quadro s=$S frames=40 $P $X > /dev/null 2>&1 &
    i=$((i+1))
    while [ $(jobs -r | wc -l) -ge ${PAR:-3} ]; do sleep 1; done
  done
done
wait
echo FIM
