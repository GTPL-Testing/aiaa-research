# 7 s gimbal-only certificate

Cite the certificate in `repaired/`. It uses the multipliers from `lmi_opt.py` (a dissipation-inequality SDP on the fine
recursion) and localization tables that pass the rigorous interval-arithmetic check of `../../verify-tvc-arb/loc_arb.py`.

| cap | U_tot | G_w | margin | d* |
|---|---|---|---|---|
| 80 deg | ≤ 1.292152e-3 | ≥ 1.364465e-3 | 5.30% | ≥ 6.11e-5 m |
| 30 deg | ≤ 1.292222e-3 | ≥ 1.364465e-3 | 5.29% | ≥ 6.11e-5 m |

The files at this level (`fd_7.0_*`, `lam_7.0_*`, `verify/`) are the first 7 s run. Its localization tables fail the
rigorous check at one cell (math/06 §6), so it is superseded; it is kept because `repaired/` reuses its scripts.

Reproduce (Python with numpy, scipy, mpmath, python-flint, casadi, cvxpy, clarabel; about 2 minutes each):

```bash
cd repaired && PY=python ./run_rep.sh
cd ../../../verify-tvc-arb && PY=python ./run_all.sh
```
