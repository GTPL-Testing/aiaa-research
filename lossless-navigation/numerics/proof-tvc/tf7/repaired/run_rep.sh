#!/bin/sh
# [tf7/repaired] TVC-7 certificate on localization tables that dominate the rigorous Arb bounds (verify-tvc-arb/loc_arb.py).
# The original tf7 tables (localize.py) fall 1.234e-4 short of the rigorous speed bound at one cell (1667, s in
# [0.58345,0.58380]); here the consumed tables are max(localize table, rigorous table). Run from numerics/proof-tvc/tf7/repaired.
set -e
PY=${PY:-python}; export OMP_NUM_THREADS=1
for c in 80 30; do
  (cd ../../../verify-tvc-arb && DUMP_RIG=../proof-tvc/tf7/repaired/rig_tables_7.0_$c.npz $PY -I loc_arb.py tf7_cap$c > /dev/null)
  $PY -I build_fd_rep.py $c
  $PY -I ../lmi_opt.py fd_7.0_${c}_2100_rep.npz 1e-5 lam_7.0_${c}_rep.npz
  $PY -I ../check_lam.py fd_7.0_${c}_2100_rep.npz lam_7.0_${c}_rep.npz arb
done
cd verify
for c in 80 30; do
  $PY -I dump_mine.py ../fd_7.0_${c}_2100_rep.npz ../lam_7.0_${c}_rep.npz 7 $c
  $PY -I loc_check2.py 7.0 0.5 $c > loc_7_$c.out
  TF=7 CAP=$c ARBPREC=640 $PY -I riccati_exact.py > riccati_exact_7_$c.out
done
TF=7 SS=1/2 $PY -I witness_check.py cone 1 > witness_7.out
for c in 80 30; do TF=7.0 CAP=$c $PY -I moment_check2.py > moment_7_$c.out; done
grep FINAL moment_7_*.out
cd ../../../../verify-tvc-arb
$PY -I loc_arb.py tf7rep_cap80 tf7rep_cap30 | grep "RESULT\|v  :"
for c in 80 30; do $PY -I remainder_arb.py ../proof-tvc/tf7/repaired/verify/theirs_riccati_7.0_$c.npz 7 $c; $PY -I dstar_arb.py ../proof-tvc/tf7/repaired/verify 7.0 $c; done
