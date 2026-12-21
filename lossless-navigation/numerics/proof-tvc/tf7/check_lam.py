"""[tf7] Float Riccati check (riccati_cert.riccati_check) + optional Arb re-run (riccati_cert.exact_riccati) of a multiplier.
usage: check_lam.py FD.npz LAM.npz [arb]"""
import os, sys
os.environ.setdefault("OMP_NUM_THREADS", "1")
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE))
import numpy as np, riccati_cert as R
fd = dict(np.load(sys.argv[1])); fd['Nf'] = int(fd['Nf']); fd['h'] = float(fd['h'])
lam = np.load(sys.argv[2])['lam']
lb, ub = fd['lam_lb'], np.maximum(fd['lam_ub'], fd['lam_lb'])
print("bounds ok:", bool(np.all(lam >= lb) and np.all(lam <= ub)))
ok, worst, k = R.riccati_check(fd, lam)
U = fd['h']*np.sum(lam*fd['Nb2']) + float(fd['mt']); G = float(fd['G'])
print(f"float recursion ok={ok} worst scaled pivot {worst:.3e} (fail cell {k});  V={U-float(fd['mt']):.6e}  U={U:.6e}  G_w={G:.6e}  margin={(G-U)/G*100:.3f}%")
if len(sys.argv) > 3:
    okx, kx = R.exact_riccati(fd, lam); print("Arb (proof-tvc exact_riccati):", "PASS" if okx else f"FAIL at {kx}")
