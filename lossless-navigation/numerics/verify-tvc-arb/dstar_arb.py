"""[verify-tvc-arb] Rigorous lower bound on dist(theta_m, F) (math/06 §4.9, TVC-1q) for a Riccati certificate:
find d with   G_w,lo - d sqrt(1+s*^2)  >  V_up + T_up(d),
T(d) = rho0 (d + M0 + mu0(Pen))^2 + rhow (d(1+s*) + Mw + cw Pen)^2 - Pen  maximized over 0 <= Pen <= Pen_max,
bounded in Arb exactly as the rigorous part of verify-tvc/moment_check2.py (piecewise LP-dual for mu0, convexity in
Pen => interval endpoints), now with the d-shifted moments (the float part of moment_check2 is not used).
A single d satisfying the inequality proves dist >= d (if theta in F with |theta-theta_m| <= d, the inequality would
be reversed).  The largest such d on a bisection grid is reported; every reported d is checked in Arb.
Inputs (all produced by the rigorous pipeline): theirs_riccati_{TF}_{CAP}.npz (tables validated by loc_arb.py),
riccati_exact_{TF}_{CAP}.npy (Arb upper bound of V_lambda), witness_ordinary_cone_M1_tf{TF}.npz (Arb lower bound of G_w).
usage: dstar_arb.py DIR TF CAP"""
import sys, os
from fractions import Fraction as Fr
import numpy as np
from flint import arb, ctx
ctx.prec = 128
D_, TF, CAP = sys.argv[1], float(sys.argv[2]), sys.argv[3]
th = np.load(os.path.join(D_, f"theirs_riccati_{TF}_{CAP}.npz"))
ex = np.load(os.path.join(D_, f"riccati_exact_{TF}_{CAP}.npy")); wz = np.load(os.path.join(D_, f"witness_ordinary_cone_M1_tf{TF}.npz"))
assert ex[1] == 1 and ex[2] == 1 and ex[3] == 1, "Riccati/floor/bound checks did not all pass"
def A(x): return arb(Fr(float(x)).numerator) / arb(Fr(float(x)).denominator) if not isinstance(x, Fr) else arb(x.numerator) / arb(x.denominator)
def me2q(a): mm, ee = a.man_exp(); return Fr(int(mm)) * (Fr(2) ** int(ee))
def up(x): return me2q(x.mid()) + me2q(x.rad())
def lo(x): return me2q(x.mid()) - me2q(x.rad())
Vup = Fr(float(np.nextafter(ex[0], np.inf))); Glo = Fr(float(np.nextafter(float(wz['Glo']), -np.inf)))
rho0, rhow = Fr(1, 10), Fr(45); xi = zeta = Fr(15, 100); ss = Fr(1, 2)
pc, vc, ds = th['phicells'], th['vcells'], float(th['ds']); n = len(pc)
lo_s = np.arange(n)*ds; hi_s = lo_s + ds
E = hi_s <= float(ss) + 1e-15
wmax = np.maximum(np.abs(lo_s-0.5), np.abs(hi_s-0.5)); wmin = np.where((lo_s < 0.5) & (hi_s > 0.5), 0, np.minimum(np.abs(lo_s-0.5), np.abs(hi_s-0.5)))
m, Jt, L = A(Fr(7988, 100)), A(Fr(636, 10)), A(Fr(589, 1000))
a1, a2 = A(Fr(400))/m, A(Fr(1000))/m; eps = Jt/(m*L); de = arb.pi()/12; K2 = a2*de.sin()/eps
dsA = A(ds); pcA = [A(x) for x in pc]; vcA = [A(x) for x in vc]; sph = [x.sin() for x in pcA]
M0 = sum((sph[i]*eps*vcA[i]**2 for i in range(n) if E[i]), arb(0))*dsA
Mw = sum((A(wmax[i])*sph[i]*eps*vcA[i]**2 for i in range(n) if E[i]), arb(0))*dsA
Dmax = a2 - a1*de.cos() + eps*A(max(vc))**2
om = [(A(xi) if E[i] else A(zeta))*pcA[i].cos() for i in range(n)]
cw = A(max(up(sph[i]/om[i]) for i in range(n)))
g = [sph[i]*Dmax*dsA for i in range(n)]; c = [om[i]*A(wmin[i])*Dmax*dsA for i in range(n)]
E0t, cabst, latt = [A(x) for x in th['info']]
capU = up(A(Fr(int(CAP)))*arb.pi()/180) if CAP != 'none' else None
pE = up(K2*A(ss)**2/2); cEc = A(pE if capU is None else min(pE, capU)).cos()
Penmax = up((A(xi)/(cEc*(1-cabst)) + A(zeta)*latt)*E0t)
# greedy order (float) only to choose dual multipliers y; any y >= 0 is valid
gf = np.array([float(x.mid()) for x in g]); cf = np.array([float(x.mid()) for x in c])
idx = np.where(cf > 0)[0]; order = idx[np.argsort(-(gf[idx]/cf[idx]))]; cumP = np.concatenate([[0], np.cumsum(cf[order])])
grid = [Fr(0)] + [Fr(float(x)) for x in np.geomspace(1e-10, float(Penmax), 60)[:-1]] + [Penmax]
duals = []
for Pa, Pb in zip(grid[:-1], grid[1:]):
    j = min(np.searchsorted(cumP, float(Pb), side='right') - 1, len(order) - 1); y = Fr(gf[order[j]]/cf[order[j]])
    yA = A(y); R = arb(0)
    for gi, ci in zip(g, c):
        t = gi - yA*ci
        if up(t) > 0: R += A(up(t))
    duals.append((Pa, Pb, yA, R))
sq = up((1 + A(ss)**2).sqrt())
def Tup(d):
    dA = A(d); best = None
    for Pa, Pb, yA, R in duals:
        for P in (Pa, Pb):
            PA = A(P)
            T = A(rho0)*(dA + M0 + R + yA*PA)**2 + A(rhow)*(dA*(1+A(ss)) + Mw + cw*PA)**2 - PA
            best = up(T) if best is None else max(best, up(T))
    return best
def ok(d): return Glo - d*sq > Vup + Tup(d)
T0 = Tup(Fr(0))
print(f"[TF={TF} CAP={CAP}] V<= {float(Vup):.9e}  moment term T(0) <= {float(T0):.6e}  U<= {float(Vup+T0):.9e}  G_w>= {float(Glo):.9e}  margin>= {float(Glo-Vup-T0):.4e} ({float((Glo-Vup-T0)/Glo)*100:.3f}%)  Penmax={float(Penmax):.5e}")
assert ok(Fr(0))
lo_d, hi_d = Fr(0), Fr(1, 1000)
for _ in range(40):
    mid = (lo_d + hi_d)/2
    if ok(mid): lo_d = mid
    else: hi_d = mid
dq = Fr(float(lo_d)).limit_denominator(10**12)
while not ok(dq): dq = dq*Fr(999999, 1000000)
print(f"  rigorous: dist(theta_m, F^cap) >= d = {float(dq):.6e} m   (checked in Arb: G_lo - d sqrt(1+s*^2) - V_up - T_up(d) = {float(Glo - dq*sq - Vup - Tup(dq)):.3e} > 0)")
