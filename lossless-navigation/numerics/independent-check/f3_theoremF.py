"""Lemmas 3, 5, 6 and Theorem F end to end, on the program (P) as printed in math/10 (fcheck.solve_P).

For every feasible solve:
  * Lemma 3: boundary residuals at t = 0 and t = t_f from the jet flat map;
  * Lemma 5: every row (R1)-(R7) at every instant, with the auxiliaries interpolated by the cubic Bernstein weights;
  * Lemma 4 at the instant (B2, B3, B4), Lemma 6 brackets z_lo,s <= ln m(t) <= z_up,s, true mass by adaptive
    integration;
  * conclusion 3: throttle, gimbal cone and tilt, in physical units;
  * conclusion 4: m(t_f) >= m0 exp(-alpha (h/4) sum sigma) >= m_dry;
  * open-loop replay of (M1)-(M3) with body-frame commands (fcheck.integrate_model): landing error.
Minima are over a 200-per-span grid plus a bounded scalar search around each span's worst point.

Problem families (the ones most likely to break a restriction):
  A  in-air descents, wide initial data (tilt to 18 deg, body rate, gimbal already deflected), default references
  B  the same data, adversarial random references (any sign of rho, kappa; phi and L_b far from p)
  C  family A at the minimum final time found by bisection (constraints active)
  D  pad hops of 0 to 50 m at the minimum final time
  E  wider limits (tilt 45-70 deg, gimbal 20 deg, throttle 150-1500 N), other eps, at minimum final time
"""
import sys
import os
import json
import time
import warnings
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
warnings.filterwarnings('ignore')
from fcheck import Problem, solve_P, default_refs, worst_margins, boundary_residuals, integrate_model, Traj, G, E3

rng = np.random.default_rng(2027)
TOL = 1e-6       # a margin below -TOL (relative to the scale of the row) counts as a violation


def rot(axis_angle):
    th = np.linalg.norm(axis_angle)
    if th == 0:
        return np.eye(3)
    k = axis_angle / th
    K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    return np.eye(3) + np.sin(th) * K + (1 - np.cos(th)) * K @ K


def initial_attitude(max_tilt_deg, rate_sd, tlat_sd, eps, m0):
    az = rng.uniform(0, 2 * np.pi)
    R0 = rot(np.radians(rng.uniform(0, max_tilt_deg)) * np.array([np.cos(az), np.sin(az), 0]))
    b0 = R0[:, 2]
    w = rng.normal(0, rate_sd, 3)
    bd0 = np.cross(w, b0)
    bd0 -= (bd0 @ b0) * b0
    Tl = R0 @ np.r_[rng.normal(0, tlat_sd, 2), 0.0]
    beta0 = -Tl / (m0 * eps)
    return b0, bd0, beta0, R0


def descent(**lim):
    eps = lim.get('eps', 1.3497)
    m0 = rng.uniform(62, 80)
    b0, bd0, beta0, R0 = initial_attitude(18, 0.12, 30, eps, m0)
    r0 = np.r_[rng.uniform(-40, 40, 2), rng.uniform(20, 80)]
    v0 = np.r_[rng.normal(0, 4, 2), rng.uniform(-10, 0)]
    return Problem(r0, v0, b0, bd0, beta0, m0, [0, 0, 1.5], rng.uniform(7, 12), S=int(rng.choice([8, 12, 16])), **lim), R0


def hop(d):
    az = rng.uniform(0, 2 * np.pi)
    v0 = np.array([0, 0, rng.uniform(0, 6)])
    P = Problem([0, 0, 1.5], v0, E3, np.zeros(3), np.zeros(3), rng.uniform(70, 80),
                [d * np.cos(az), d * np.sin(az), 1.5], 10.0, S=16)
    return P, np.eye(3)


def adversarial_refs(P):
    S = P.S
    p0 = P.T_min / P.m0
    P.tf *= 1.3                                   # extra time so that a good share of the bad references stay feasible
    return dict(rho=rng.normal(0, 0.4, S), kap=rng.normal(0, 1.5, S), phi=rng.uniform(0.4, 1.6, S) * G,
                Lb=rng.uniform(0.3, 1.0, S) * p0)


def min_tf(P, lo=0.5, hi=None, iters=9, refs=None):
    """Bisection on t_f for the smallest feasible final time; returns the solution there (or None)."""
    hi = hi or P.tf
    P.tf = hi
    s = solve_P(P, refs)
    if s is None or 'c' not in s:
        for hi2 in (hi * 1.5, hi * 2.5):
            P.tf = hi2
            s = solve_P(P, refs)
            if s is not None and 'c' in s:
                hi = hi2
                break
        else:
            return None
    best = (hi, s)
    for _ in range(iters):
        mid = 0.5 * (lo + hi)
        P.tf = mid
        s = solve_P(P, refs)
        if s is not None and 'c' in s:
            hi, best = mid, (mid, s)
        else:
            lo = mid
    P.tf = best[0]
    return best[1]


SCALE = dict(R1=G, R2=G, R3a=G, R3b=G * G, R4=10 * G, R5=G, R6=G, R7lo=G, R7hi=G, B2=G, B3=10 * G, B4lo=G, B4hi=G,
             zlo=1.0, zhi=1.0, Tmin=1000.0, Tmax=1000.0, gimbal=1.0, tilt=1.0)


def audit(P, sol, R0):
    w = worst_margins(P, sol, per_span=200)
    rel = {k: v[0] / SCALE[k] for k, v in w.items()}
    bc = boundary_residuals(P, sol)
    tr = sol['traj']
    mf = tr.logmass(np.array([P.tf]))[0]
    fuel_ok = np.exp(mf) >= P.m0 * np.exp(-P.alpha * (P.tf / P.S / 4) * sol['sig'].sum()) - 1e-9
    dry_ok = np.exp(mf) >= P.m_dry - 1e-9
    t, X = integrate_model(tr, lambda m: 0.589, n_out=10, R0=R0)
    rep_r = float(np.linalg.norm(X[-1, 0:3] - P.rT))
    rep_v = float(np.linalg.norm(X[-1, 3:6]))
    rep_tilt = float(np.degrees(np.arccos(min(1.0, X[-1, 14]))))
    return dict(tf=P.tf, S=P.S, status=sol['status'], solver_viol=sol['viol'], worst=rel,
                worst_key=min(rel, key=rel.get), worst_val=min(rel.values()),
                bc=max(bc.values()), fuel_ok=bool(fuel_ok), dry_ok=bool(dry_ok),
                replay_r=rep_r, replay_v=rep_v, replay_tilt_deg=rep_tilt)


def run_family(name, n, make, refs_fn=None, at_min_tf=False):
    recs, infeas = [], 0
    t0 = time.time()
    for i in range(n):
        P, R0 = make()
        refs = refs_fn(P) if refs_fn else None
        sol = min_tf(P, refs=refs) if at_min_tf else solve_P(P, refs)
        if sol is None or 'c' not in sol:
            infeas += 1
            continue
        recs.append(audit(P, sol, R0))
    bad = [r for r in recs if r['worst_val'] < -TOL or r['bc'] > 1e-8 or not r['fuel_ok'] or not r['dry_ok']]
    if recs:
        wv = min(recs, key=lambda r: r['worst_val'])
        print(f"{name}: {len(recs)} feasible, {infeas} infeasible, {len(bad)} with a violation; "
              f"smallest relative margin {wv['worst_val']:.1e} ({wv['worst_key']}), max solver residual "
              f"{max(r['solver_viol'] for r in recs):.1e}, max boundary residual {max(r['bc'] for r in recs):.1e}, "
              f"max replay miss {max(r['replay_r'] for r in recs):.1e} m / {max(r['replay_v'] for r in recs):.1e} m/s, "
              f"inaccurate solves {sum(r['status'] != 'optimal' for r in recs)}  [{time.time() - t0:.0f} s]", flush=True)
    else:
        print(f"{name}: no feasible solve ({infeas} infeasible)", flush=True)
    return dict(name=name, n=n, infeasible=infeas, violations=len(bad), records=recs)


if __name__ == '__main__':
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 20
    out = []
    out.append(run_family('A descents, default refs', n, descent))
    out.append(run_family('B descents, adversarial refs', 2 * n, descent, refs_fn=adversarial_refs))
    out.append(run_family('C descents at minimum t_f', n, descent, at_min_tf=True))
    ds = iter(np.r_[0, 5, 10, 20, 30, 40, 50, rng.uniform(0, 50, max(0, n - 7))])
    out.append(run_family('D pad hops 0-50 m at minimum t_f', n, lambda: hop(next(ds)), at_min_tf=True))

    def wide():
        lim = dict(tilt=np.radians(rng.choice([45, 60, 70])), gimbal=np.radians(20), T_min=150.0, T_max=1500.0,
                   eps=float(rng.uniform(0.4, 3.0)))
        return descent(**lim)
    out.append(run_family('E wide limits at minimum t_f', n, wide, at_min_tf=True))
    out.append(run_family('E wide limits, adversarial refs', n, wide, refs_fn=adversarial_refs))
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'f3_out.json'), 'w') as fh:
        json.dump(out, fh, indent=1, default=float)
