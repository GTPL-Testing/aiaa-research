"""[verify-tvc-arb] Rigorous (Arb ball / exact rational) recomputation of the localization Lemma 4.0 with bootstrap
(math/06 §4.0, §5.6-5.7), and check that the step tables CONSUMED by the certificates (phicells, vcells and the
info (E0, c_abs, lat_fac) -> Pen_max) dominate the rigorous bounds on every cell.

Same lemma and same inequalities as proof-tvc/localize.py, evaluated with outward rounding:
  * all constants exact rationals (m=79.88, rho1=400, rho2=1000, Jt=63.6, L=0.589, Ja=3.74, tau_r=3, theta_g=0.15),
    delta = pi/12 (cone) or arccos(cos^2(pi/12)) (Cardan box corner), Arb at 160 bits;
  * every bound is formed as an Arb ball of the exact formula and then replaced by the exact dyadic UPPER endpoint
    (Fraction); min/max of bounds are taken on those upper endpoints;
  * bounds are formed directly for each table cell [s_i, s_i+1] (ds = tf/20000) as a sup over the cell, using
    monotonicity (Y(s) and the early bound are increasing; Agmon on [lo, tf] bounds v, |h| on the whole cell; crude
    bounds via min(hi, tf-lo)); the cell that contains s* is the max of the early bound at s* and the late bound on
    [s*, hi]; tilt integrals are sums of the rigorous cell sups times cell lengths;
  * E0 in closed form (exact integral); the R1 gyro term integrated exactly with sin x <= x - x^3/6 + x^5/120 on
    [0, r] and sin(cap) on [r, s*];
  * v(s*) <= min(vE(s*), min_x vE(x) + K2 (s*-x)) over x on a grid below s* (v is K2-Lipschitz); env VSS_LIP=0
    disables this refinement (then v(s*) <= vE(s*) only);
  * Ybar(x) = dp*min(eta,x) + PenE/(cE(s*-x+eta)) at a (float-chosen, then exact) near-optimal eta, or dp*x;
    any eta >= 0 is valid;
  * bootstrap: pass k+1 uses as tilt cap the rigorous upper bound phimax_k (min with the class cap); the final bound
    is the cellwise MIN over all passes (each pass is valid for every competitor with gain >= 0);
  * Pen_max (Lemma 4.7) = (xi/(cE (1-c_abs)) + zeta lat_fac) E0 with cE = cos(min(K2 s*^2/2, class cap)) as in the
    consumers; checked: Pen_max(table info) >= min over passes of the rigorous Pen_max, and stored Penmax >= it too.
usage: loc_arb.py CASE [CASE ...] | all
"""
import sys, os, time
from fractions import Fraction as Fr
import numpy as np
from flint import arb, ctx
ctx.prec = 160
HERE = os.path.dirname(os.path.abspath(__file__)); NUM = os.path.dirname(HERE)

def A(q): q = Fr(q); return arb(q.numerator) / arb(q.denominator)
def me2q(a): mm, ee = a.man_exp(); return Fr(int(mm)) * (Fr(2) ** int(ee))
def up(x): assert x.is_finite(); return me2q(x.mid()) + me2q(x.rad())
def lo_(x): assert x.is_finite(); return me2q(x.mid()) - me2q(x.rad())

m, rho1, rho2, Jt, L, Ja, taur, thg = A(Fr(7988, 100)), A(400), A(1000), A(Fr(636, 10)), A(Fr(589, 1000)), A(Fr(374, 100)), A(3), A(Fr(15, 100))
a1, a2 = rho1 / m, rho2 / m
eps = Jt / (m * L)
PI = arb.pi(); HALFPI_LO = lo_(PI / 2)

def run(tf_q, ss_q, gim, roll, ccap_deg, table, xi_q, zeta_q, npass=8):
    t0 = time.time()
    tf_q, ss_q = Fr(tf_q), Fr(ss_q)
    de = PI / 12 if gim == 'cone' else ((PI / 12).cos() ** 2).acos()
    K1, K2 = a1 * de.sin() / eps, a2 * de.sin() / eps
    beta, dp = de.tan() / eps, a2 - a1 * de.cos()
    tf, ss = A(tf_q), A(ss_q)
    n = 20000; ds_q = tf_q / n
    th = np.load(table)
    pc, vc = th['phicells'], th['vcells']
    assert len(pc) == n and len(vc) == n and abs(float(th['ds']) - float(ds_q)) < 1e-15, "table grid mismatch"
    cls_capU = None if ccap_deg is None else up(A(ccap_deg) * PI / 180)
    def phib0U(lo, hi, capU):        # sup over [lo,hi] of min(K2 min(s,tf-s)^2/2, cap)
        mm = max(min(hi, tf_q - lo), Fr(0))
        u = up(K2 * A(mm) ** 2 / 2)
        return u if capU is None else min(u, capU)
    best_v = [None] * n; best_p = [None] * n; Penmax_rig = None; log = []
    capU = cls_capU
    pE0 = up(K2 * ss ** 2 / 2)
    cEc = A(pE0 if cls_capU is None else min(pE0, cls_capU)).cos()
    for it in range(npass):
        p_mid = phib0U(tf_q / 2, tf_q / 2, capU)
        assert p_mid < HALFPI_LO, "(A1) b_z > 0 not guaranteed"
        c0 = A(p_mid).cos(); cE = A(phib0U(ss_q, ss_q, capU)).cos()
        A1 = a1 * de.cos() / (1 + cE); B1 = eps / cE ** 2
        base_abs = (B1 * beta ** 2 * dp * ss ** 2 / 2 + A1 * beta ** 2 * dp * ss ** 4 / 2) / cE
        kf = 0.1; bf = float(base_abs.mid())
        if (1 + 1 / kf) * bf > 0.5:
            assert bf < 0.5; kf = 1 / (0.5 / bf - 1) * (1 + 1e-9)
        kap = A(Fr(kf))
        c_abs = (1 + 1 / kap) * base_abs; assert up(c_abs) < Fr(9, 10)
        E0 = A1 * (1 + kap) * K1 ** 2 / 4 * ss ** 6 / 30 + B1 * (1 + kap) * K1 ** 2 * ss ** 4 / 12
        lat = arb(1)
        if roll:
            C = eps * (Ja / Jt) * (taur / Ja)
            cgmax = C * tf
            gam = A(Fr(float(((eps * c0) / (a2 / 2)).sqrt().mid())))
            assert up(cgmax * gam / 2 - thg * a2 / 2) < 0 and up(cgmax / (2 * gam) - thg * eps * c0) < 0, "gyro absorption fails"
            r_q = ss_q if capU is None else min(ss_q, Fr(float(((2 * A(capU) / K2).sqrt()).mid())))
            def Ipow(p, a, b):  # int_a^b (ss - s) s^p ds, exact
                return A(ss_q * (b ** (p + 1) - a ** (p + 1)) / (p + 1) - (b ** (p + 2) - a ** (p + 2)) / (p + 2))
            k2h = K2 / 2      # integrand C (ss-s) s * sin(phib0) * K2 s,  sin x <= x - x^3/6 + x^5/120, x = k2h s^2
            Ig = k2h * Ipow(4, Fr(0), r_q) - k2h ** 3 / 6 * Ipow(8, Fr(0), r_q) + k2h ** 5 / 120 * Ipow(12, Fr(0), r_q)
            if r_q < ss_q: Ig = Ig + A(capU).sin() * Ipow(2, r_q, ss_q)
            E0 = E0 + C * K2 * Ig
            lat = 1 / (1 - thg)
        PenE = E0 / (1 - c_abs)
        LhW, LvW, LqW = 2 * E0 / a2 * lat, E0 / (eps * c0) * lat, 2 * a2 * E0 / c0 ** 2 * lat
        Penmax = (A(xi_q) / (cEc * (1 - c_abs)) + A(zeta_q) * lat) * E0
        Penmax_rig = up(Penmax) if Penmax_rig is None else min(Penmax_rig, up(Penmax))
        PenEc = PenE / cE; etaopt = float((PenEc / dp).sqrt().mid())
        def Ybar(x_q):               # rigorous upper bound of Y(x) = int_0^x Delta p
            d_q = ss_q - x_q
            cands = [up(dp * A(x_q))]
            eta = Fr(min(max(etaopt - float(d_q), 0.0), float(x_q)))
            if d_q + eta == 0: eta = min(Fr(1, 10**12), x_q)
            if d_q + eta > 0:
                cands.append(up(dp * A(min(eta, x_q)) + PenEc / A(d_q + eta)))
            return min(cands)
        def vE(x_q):                 # early speed bound at x (increasing in x)
            return min(up(K2 * A(x_q)), up(K1 * A(x_q) + beta * A(Ybar(x_q))))
        v = [None] * n; p = [None] * n
        intv = arb(0); i = 0
        while (i + 1) * ds_q <= ss_q:
            hi = (i + 1) * ds_q
            v[i] = vE(hi); intv = intv + A(v[i]) * A(ds_q)
            p[i] = min(up(intv), phib0U(i * ds_q, hi, capU)); i += 1
        vss = vE(ss_q)
        if os.environ.get("VSS_LIP", "1") == "1":
            # v is K2-Lipschitz: v(s*) <= vE(x) + K2 (s* - x) for every x <= s*  (x on the early table grid and finer)
            xs = sorted({ss_q - k * ds_q / 8 for k in range(1, 81)} | {(i - k) * ds_q for k in range(0, 10) if i - k > 0})
            vss = min([vss] + [up(A(vE(x)) + K2 * A(ss_q - x)) for x in xs if 0 < x < ss_q])
        phiss = min(up(intv + A(vss) * A(ss_q - i * ds_q)), phib0U(ss_q, ss_q, capU))
        sinphiss = up(A(phiss).sin()) if phiss < HALFPI_LO else Fr(1)
        istr = i if i * ds_q < ss_q else None
        intL = arb(0)
        for j in range(i, n):
            hi = (j + 1) * ds_q; lo = max(j * ds_q, ss_q)
            sig = lo - ss_q; ln = tf_q - lo
            cv = [up(K2 * A(max(min(hi, tf_q - lo), Fr(0)))), up(A(vss) + K2 * A(hi - ss_q))]
            if sig > 0 and ln > 0:
                Iv = LvW / A(sig); Ivd = LqW / (eps ** 2 * A(sig))
                cv.append(up((Iv / A(ln) + 2 * (Iv * Ivd).sqrt()).sqrt()))
            vl = min(cv)
            intL = intL + A(vl) * A(hi - lo)
            pb = phib0U(lo, hi, capU)
            ch = [Fr(1), up(A(sinphiss) + intL)]
            if pb < HALFPI_LO: ch.append(up(A(pb).sin()))
            if sig > 0 and ln > 0:
                Ih = LhW / A(sig); Ihd = LvW / A(sig)
                ch.append(up((Ih / A(ln) + 2 * (Ih * Ihd).sqrt()).sqrt()))
            hb = min(ch)
            pl = up(A(hb).asin()) if hb < 1 else up(PI / 2)
            pl = min(pl, pb)
            if j == istr: vl = max(vl, vss); pl = max(pl, phiss)
            v[j] = vl; p[j] = pl
        phimax = max(p); vmax = max(v)
        for jj in range(n):
            best_v[jj] = v[jj] if best_v[jj] is None else min(best_v[jj], v[jj])
            best_p[jj] = p[jj] if best_p[jj] is None else min(best_p[jj], p[jj])
        log.append(f"    pass {it}: cap_in={'none' if capU is None else f'{float(capU):.6f}'}  E0<={float(up(E0)):.6e}  c_abs<={float(up(c_abs)):.6f}  "
                   f"vmax<={float(vmax):.5f}  phimax<={float(phimax):.6f}  Penmax<={float(up(Penmax)):.6e}")
        newcap = phimax if capU is None else min(phimax, capU)
        if capU is not None and newcap > capU - Fr(1, 10**9): break
        capU = newcap
    # ---- comparison with the consumed tables (exact rationals) ----
    dv = [Fr(float(vc[jj])) - best_v[jj] for jj in range(n)]; dpp = [Fr(float(pc[jj])) - best_p[jj] for jj in range(n)]
    badv = [jj for jj in range(n) if dv[jj] < 0]; badp = [jj for jj in range(n) if dpp[jj] < 0]
    jv = min(range(n), key=lambda jj: dv[jj]); jp = min(range(n), key=lambda jj: dpp[jj])
    E0t, cabst, latt = [A(Fr(float(x))) for x in th['info']]
    Pt = (A(xi_q) / (cEc * (1 - cabst)) + A(zeta_q) * latt) * E0t
    okP = lo_(Pt) >= Penmax_rig
    okPs = ('Penmax' not in th.files) or Fr(float(th['Penmax'])) >= Penmax_rig
    ok = (not badv) and (not badp) and okP and okPs
    out = [f"  table {os.path.relpath(table, NUM)}"] + log + [
        f"  v  : min_cells (table - rigorous) = {float(dv[jv]):.4e}  (cell {jv}, s in [{float(jv*ds_q):.5f},{float((jv+1)*ds_q):.5f}]: table {vc[jv]:.10f}, rigorous <= {float(best_v[jv]):.10f}); failing cells: {len(badv)}/{n}",
        f"  phi: min_cells (table - rigorous) = {float(dpp[jp]):.4e}  (cell {jp}, s in [{float(jp*ds_q):.5f},{float((jp+1)*ds_q):.5f}]: table {pc[jp]:.10f}, rigorous <= {float(best_p[jp]):.10f}); failing cells: {len(badp)}/{n}",
        f"  Pen_max: from table info >= {float(lo_(Pt)):.6e}, stored {float(th['Penmax']) if 'Penmax' in th.files else float('nan'):.6e}, rigorous <= {float(Penmax_rig):.6e}  -> {'ok' if okP and okPs else 'FAIL'}",
    ]
    if badv: out.append("  failing v cells (first 10): " + ", ".join(f"{jj}: table {vc[jj]:.12g} < rig {float(best_v[jj]):.12g}" for jj in badv[:10]))
    if badp: out.append("  failing phi cells (first 10): " + ", ".join(f"{jj}: table {pc[jj]:.12g} < rig {float(best_p[jj]):.12g}" for jj in badp[:10]))
    out.append(f"  RESULT: {'PASS' if ok else 'FAIL'}   [{time.time()-t0:.0f}s]")
    if os.environ.get("DUMP_RIG"):     # rigorous tables, rounded UP to float (np.nextafter), for building repaired tables
        vr = np.array([np.nextafter(float(x), np.inf) for x in best_v]); pr = np.array([np.nextafter(float(x), np.inf) for x in best_p])
        np.savez(os.environ["DUMP_RIG"], vrig=vr, prig=pr, Penmax_rig=np.nextafter(float(Penmax_rig), np.inf), ds=float(ds_q))
    return ok, "\n".join(out)

VT = os.path.join(NUM, "verify-tvc"); T7 = os.path.join(NUM, "proof-tvc", "tf7", "verify"); T7R = os.path.join(NUM, "proof-tvc", "tf7", "repaired", "verify")
F10, F15 = Fr(1, 10), Fr(15, 100)
CASES = {   # name: (tf, s*, gimbal, roll, class cap deg, consumed table, xi, zeta)
    "tf1_cone_R0_N120": (1, Fr(1, 4), 'cone', False, None, os.path.join(VT, "theirs_cone_120_roll0.npz"), F10, F10),
    "tf1_cone_R0_N60":  (1, Fr(1, 4), 'cone', False, None, os.path.join(VT, "theirs_cone_60_roll0.npz"), F10, F10),
    "tf1_box_R0_N60":   (1, Fr(1, 4), 'box', False, None, os.path.join(VT, "theirs_box_60_roll0.npz"), F10, F10),
    "tf1_cone_R1_N120": (1, Fr(1, 4), 'cone', True, None, os.path.join(VT, "theirs_cone_120_roll1.npz"), F10, F10),
    "tf2_none":   (2, Fr(1, 2), 'cone', False, None, os.path.join(VT, "theirs_riccati_2.0_none.npz"), F15, F15),
    "tf3_cap80":  (3, Fr(1, 2), 'cone', False, 80, os.path.join(VT, "theirs_riccati_3.0_80.npz"), F15, F15),
    "tf3_cap30":  (3, Fr(1, 2), 'cone', False, 30, os.path.join(VT, "theirs_riccati_3.0_30.npz"), F15, F15),
    "tf5_cap80":  (5, Fr(1, 2), 'cone', False, 80, os.path.join(VT, "theirs_riccati_5.0_80.npz"), F15, F15),
    "tf5_cap30":  (5, Fr(1, 2), 'cone', False, 30, os.path.join(VT, "theirs_riccati_5.0_30.npz"), F15, F15),
    "tf7_cap80":  (7, Fr(1, 2), 'cone', False, 80, os.path.join(T7, "theirs_riccati_7.0_80.npz"), F15, F15),
    "tf7_cap30":  (7, Fr(1, 2), 'cone', False, 30, os.path.join(T7, "theirs_riccati_7.0_30.npz"), F15, F15),
    "tf7rep_cap80":  (7, Fr(1, 2), 'cone', False, 80, os.path.join(T7R, "theirs_riccati_7.0_80.npz"), F15, F15),
    "tf7rep_cap30":  (7, Fr(1, 2), 'cone', False, 30, os.path.join(T7R, "theirs_riccati_7.0_30.npz"), F15, F15),
}
if __name__ == "__main__":
    names = [c for c in CASES if 'rep' not in c] if sys.argv[1] == 'all' else sys.argv[1:]
    for nm in names:
        ok, txt = run(*CASES[nm]); print(f"[{nm}]\n{txt}", flush=True)
