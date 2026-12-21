#!/bin/sh
# [verify-tvc-arb] Rigorous localization (Lemma 4.0 + bootstrap) for every certified case, W3 remainder floors in exact
# arithmetic for the Riccati certificates, rigorous d* for tf=7.  Run from numerics/verify-tvc-arb (python-flint, numpy).
PY=${PY:-python}; export OMP_NUM_THREADS=1
$PY -I loc_arb.py all > loc_arb_all.out                          # tf1 cone/box/R1, tf2, tf3/5/7 caps 80/30 (original tables)
VSS_LIP=0 $PY -I loc_arb.py tf7_cap80 tf7_cap30 > loc_arb_tf7_noLip.out   # same without the v(s*) Lipschitz refinement
$PY -I loc_arb.py tf7rep_cap80 tf7rep_cap30 > loc_arb_tf7rep.out           # repaired tf7 tables (needs tf7/repaired run)
grep "^\[\|RESULT" loc_arb_all.out loc_arb_tf7rep.out
VT=../verify-tvc; T7=../proof-tvc/tf7
( $PY -I remainder_arb.py $VT/theirs_riccati_2.0_none.npz 2 none
  for t in 3 5; do for c in 80 30; do $PY -I remainder_arb.py $VT/theirs_riccati_$t.0_$c.npz $t $c; done; done
  for c in 80 30; do $PY -I remainder_arb.py $T7/verify/theirs_riccati_7.0_$c.npz 7 $c; $PY -I remainder_arb.py $T7/repaired/verify/theirs_riccati_7.0_$c.npz 7 $c; done ) > remainder_arb.out
cat remainder_arb.out
( for d in $T7/repaired/verify $T7/verify; do for c in 80 30; do $PY -I dstar_arb.py $d 7.0 $c; done; done ) > dstar_tf7.out
cat dstar_tf7.out
( cd ../proof-tvc && $PY ../verify-tvc-arb/scaling.py ) > scaling.out   # the same theorems for the corrected vehicle (math/06 Lemma S)
cat scaling.out
