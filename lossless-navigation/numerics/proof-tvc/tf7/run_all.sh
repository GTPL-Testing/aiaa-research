#!/bin/sh
# [tf7] Reproduce the TVC-7 certificate (tf=7 s, s*=0.5 s, tilt cap 80 and 30 deg, Nf=2100, rho=(0.1,45)).
# PY = venv with numpy scipy mpmath python-flint casadi cvxpy clarabel.  Run from numerics/proof-tvc/tf7.
set -e
PY=${PY:-python}; export OMP_NUM_THREADS=1
for c in 80 30; do
  $PY -I build_fd.py 7.0 $c 2100                                  # fine stage data, G_w(float), moment term (proof-tvc code)
  $PY -I lmi_opt.py fd_7.0_${c}_2100.npz 1e-5 lam_7.0_${c}.npz      # multiplier generator: dissipation-LMI SDP (not the proof)
  $PY -I check_lam.py fd_7.0_${c}_2100.npz lam_7.0_${c}.npz arb    # float recursion + proof-tvc's Arb recursion
done
cd verify      # verify-tvc scripts, copied unchanged except relative paths and the ARBPREC knob
for c in 80 30; do
  $PY -I dump_mine.py ../fd_7.0_${c}_2100.npz ../lam_7.0_${c}.npz 7 $c
  $PY -I loc_check2.py 7.0 0.5 $c                > loc_7_$c.out
  TF=7 CAP=$c ARBPREC=640 $PY -I riccati_exact.py > riccati_exact_7_$c.out     # exact stage data, Arb recursion, floors, V
done
TF=7 SS=1/2 $PY -I witness_check.py cone 1        > witness_7.out               # rigorous G_w (ordinary bang-bang) + 6DOF sim
for c in 80 30; do TF=7.0 CAP=$c $PY -I moment_check2.py > moment_7_$c.out; done # rigorous moment term + FINAL margin + d*
grep FINAL moment_7_*.out
