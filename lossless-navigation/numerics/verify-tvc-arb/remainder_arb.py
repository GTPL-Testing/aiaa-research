"""[verify-tvc-arb] W3, rigorous: Lemma 4.6' remainder constants c_loc,k of the Riccati certificates with the true sup
over each sub-cell (|w| at the sub-cell endpoints; all other coefficients are constant on a sub-cell by construction)
and the max over sub-cells taken on exact UPPER endpoints (verify-tvc/riccati_exact.py picks the max by ball midpoint),
then the floor condition  lam_k + Mlate_k > c_loc,k + c_g  decided in exact rationals on every cell, plus
0 <= lam <= lam_max and the absorption condition (i).  Same formulas/parameters as riccati_exact.py.
(TVC-1, tf=1: verify-tvc/exact_cert.py already takes the max on upper endpoints (key=highq), so it is rigorous there.)
usage: remainder_arb.py THEIRS_NPZ TF CAP"""
import sys
from fractions import Fraction as Fr
import numpy as np
from flint import arb, ctx
ctx.prec = 200
th = np.load(sys.argv[1]); tf_q = Fr(sys.argv[2]); CAP = sys.argv[3]
def A(q): q = Fr(q); return arb(q.numerator) / arb(q.denominator)
def Q(x): return Fr(float(x))
def me2q(a): mm, ee = a.man_exp(); return Fr(int(mm)) * (Fr(2) ** int(ee))
def up(x): return me2q(x.mid()) + me2q(x.rad())
def lowq(x): return me2q(x.mid()) - me2q(x.rad())
m_q, rho1_q, rho2_q, Jt_q, L_q = Fr(7988, 100), Fr(400), Fr(1000), Fr(636, 10), Fr(589, 1000)
ss_q = Fr(1, 2); Nf = int(300 * tf_q)
zeta_q = xi_q = Fr(15, 100); kap_q = Fr(3, 100); lam_max_q = Fr(1, 100)
tau_q, taup_q, taurho_q, rho0_q, rhow_q = Fr(3, 100), Fr(1, 100), Fr(1, 5), Fr(1, 10), Fr(45)
eta1_q = Fr(1, 15); nsub = 3; r_theta = 0.2
m, Jt, L = A(m_q), A(Jt_q), A(L_q); a1, a2 = A(rho1_q / m_q), A(rho2_q / m_q); eps = Jt / (m * L)
de = arb.pi() / 12; K1 = a1 * de.sin() / eps
zeta, xi, kap, lam_max, tau, taup, taurho, rho0, rhow = map(A, (zeta_q, xi_q, kap_q, lam_max_q, tau_q, taup_q, taurho_q, rho0_q, rhow_q))
h_q = tf_q / Nf; h = A(h_q); kss = int(ss_q / h_q); ss, tf = A(ss_q), A(tf_q)
kappa_D = 2 * K1 * de.tan() / eps + (a2 - a1 * de.cos()) * de.tan() ** 2 / eps ** 2
pc, vc, dsf = th['phicells'], th['vcells'], float(th['ds'])
assert len(th['lam']) == Nf
def cellmax(cells, lo, hi):
    i0 = max(int(np.floor(lo / dsf)) - 1, 0); i1 = min(int(np.ceil(hi / dsf)) + 1, len(cells)); return float(np.max(cells[i0:i1]))
def theta_of(vb):
    er = 2 * float(eps.mid()) ** 2 * vb ** 4 / float(a2.mid()) ** 2
    return 1e-3 if er <= 0 else float(np.clip(1 / (1 + r_theta / er), 1e-3, 0.9))
cg = up((1 / taurho - 1) * (rho0 * a2 ** 2 + rhow * (a2 * A(max(ss_q, tf_q - ss_q))) ** 2) * h ** 4 * tf / 64)
dq = h_q / nsub; twopi = 2 * arb.pi()
worst = None; nbad = 0; ok_ub = True; ok_abs = True; maxrel = 0.0
for k in range(Nf):
    tk = k * h_q; cv = cx = cLm = Fr(0); c2min = None; phmax = Fr(0)
    for j in range(nsub):
        lo_q = tk + j * dq; hi_q = lo_q + dq
        phq = Q(cellmax(pc, float(lo_q), float(hi_q))); vbf = cellmax(vc, float(lo_q), float(hi_q))
        ph, vb = A(phq), A(Q(vbf)); phmax = max(phmax, phq); cph = ph.cos(); early = hi_q <= ss_q
        cL = 2 * (1 + 1 / kap) * vb ** 4
        wsup = A(max(abs(lo_q - ss_q), abs(hi_q - ss_q)))          # sup of |w| on the sub-cell (linear => endpoint)
        if early:
            Ax = a1 * de.cos() / (1 + cph); Bv = eps / cph ** 2; fr = 1 + 1 / tau
        else:
            tt = A(Q(theta_of(vbf)))
            A2e = a2 / 2 - (1 / tt - 1) * eps ** 2 * 2 * vb ** 4 / (2 * a2)
            Ax = (1 - zeta) * A2e; Bv = (1 - zeta) * eps * cph; fr = 1 / taup - 1
            assert lowq(Ax) > 0 and lowq(Bv) > 0
            c2 = lowq((1 - zeta) * A(lo_q - ss_q) * (1 - tt) * eps ** 2 * cph ** 2 / (2 * a2))
            c2min = c2 if c2min is None else min(c2min, c2)
        cv = max(cv, up(fr * Bv * wsup)); cx = max(cx, up(fr * Ax * wsup)); cLm = max(cLm, up(cL))
    cloc = up(A(cv) * (h / twopi) ** 2 + A(cx) * h ** 4 / (4 * arb.pi() ** 2) + (1 + 1 / tau) * lam_max * A(cLm) * h ** 4 / (4 * arb.pi() ** 2))
    t = th['Mlate'][k]
    Ml = (max(min(c2min, Q(t) - Fr(1, 10**15)) if t > 0 else Fr(0), Fr(0)) if k >= kss else Fr(0)) if c2min is not None else Fr(0)
    lam = Q(th['lam'][k])
    slack = lam + Ml - cloc - cg
    if slack <= 0: nbad += 1
    worst = slack if worst is None or slack < worst else worst
    if not (0 <= lam <= lam_max_q): ok_ub = False
    if (k + 1) * h_q <= ss_q - eta1_q:
        if not up(A(lam) * (1 + kap) * kappa_D - (1 - xi) * A(ss_q - h_q * (k + 1)) * A(phmax).cos()) < 0: ok_abs = False
print(f"[{sys.argv[1].split('/')[-1]}] Nf={Nf}: floors lam+Mlate > c_loc+c_g (exact, sup-based): {'PASS' if nbad == 0 else f'FAIL on {nbad} cells'};"
      f" worst slack {float(worst):.4e};  0<=lam<=lam_max: {ok_ub};  absorption (i): {ok_abs}")
