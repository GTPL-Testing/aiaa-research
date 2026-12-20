"""Lemmas 1 and 2 of math/10: the centre-of-percussion identity, and the flat map solves (M1)-(M3).

Lemma 1: random rigid-body states and ARBITRARY thrust vectors (not flat-map ones), mass and lever arm random,
J_t = eps m L. y'' is computed from (M1), (M2) and b'' = w' x b + w x (w x b), and compared with the lemma.

Lemma 2: random quintic splines (u_z kept positive), thrust from the jet-arithmetic flat map, (M1)-(M3) integrated in
world-frame vector form with J_t(m) = eps m L(m) and a lever arm that varies with mass. The CG must stay on
y - eps b and the mass must follow the flat map. Control run: the same thrust with J_t frozen (CoP violated) must
NOT follow the plan, which shows the integration can see an error of the size that matters.
"""
import sys
import os
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fcheck import G, E3, Spline, Traj, integrate_model

rng = np.random.default_rng(11)
EPS = 1.3497
ALPHA = 1 / (180 * G)

# ------------------------------------------------------------------ Lemma 1
worst1 = worst1b = 0.0
for _ in range(20000):
    b = rng.normal(size=3)
    b /= np.linalg.norm(b)                                       # any direction, also upside down
    w = rng.normal(size=3) * 10**rng.uniform(-3, 1)
    w -= (w @ b) * b                                             # zero roll rate
    T = rng.normal(size=3) * 10**rng.uniform(1, 4)
    m, L = rng.uniform(1, 200), rng.uniform(0.05, 3)
    J = EPS * m * L
    rdd = T / m - G * E3
    wd = np.cross(-L * b, T) / J
    bdd = np.cross(wd, b) + np.cross(w, np.cross(w, b))
    ydd = rdd + EPS * bdd
    Ta = T @ b
    Tp = T - Ta * b
    lhs = (Ta / m - EPS * (w @ w)) * b - G * E3
    Pbdd = bdd - (b @ bdd) * b
    scale = np.linalg.norm(T) / m + G + EPS * (w @ w)
    worst1 = max(worst1, np.linalg.norm(ydd - lhs) / scale)
    worst1b = max(worst1b, np.linalg.norm(Tp + m * EPS * Pbdd) / (np.linalg.norm(T) + 1e-300))
print(f"Lemma 1, 20000 random states and thrusts: max rel. error y'' {worst1:.1e}, T_perp {worst1b:.1e}")

# ------------------------------------------------------------------ Lemma 2
def random_traj(S, tf, accel):
    """Smooth descent y = (0, 0, 50 - 5 t) plus a random spline perturbation with y'' of size ~accel m/s^2."""
    sp = Spline(S, tf)
    tt = np.linspace(0, tf, 20 * S)
    base = np.linalg.lstsq(sp.D(tt, 0), np.c_[0 * tt, 0 * tt, 50 - 5 * tt], rcond=None)[0]
    for _ in range(200):
        c = base + rng.normal(size=(sp.n, 3)) * accel * (tf / S)**2 / 4
        tr = Traj(sp, c, EPS, 80.0, ALPHA)
        tq = np.linspace(0, tf, 400)
        if tr.jets(tq)[2][:, 2].min() > 2.0:
            return tr
    return None


Lfun = lambda m: 0.589 * (m / 80.0)**0.7                       # lever arm that moves with mass
worst = dict(r=0, b=0, m=0)
ctrl = 0.0
n_ok = 0
for i in range(12):
    S = int(rng.choice([4, 8, 16]))
    tf = rng.uniform(3, 9)
    tr = random_traj(S, tf, accel=rng.uniform(0.5, 4))
    if tr is None:
        continue
    n_ok += 1
    t, X = integrate_model(tr, Lfun, n_out=200)
    e = tr.eval(t)
    worst['r'] = max(worst['r'], np.abs(X[:, 0:3] - e['r']).max())
    worst['b'] = max(worst['b'], np.abs(X[:, [8, 11, 14]] - e['b']).max())
    worst['m'] = max(worst['m'], np.abs(X[:, 18] - e['m']).max())
    if n_ok <= 4:
        J0 = EPS * 80.0 * Lfun(80.0)
        t2, X2 = integrate_model(tr, Lfun, J_override=J0, n_out=200)
        ctrl = max(ctrl, np.abs(X2[:, 0:3] - tr.eval(t2)['r']).max())
print(f"Lemma 2, {n_ok} random splines (S in 4..16, tf 3-9 s, L(m) varying): max |r - (y - eps b)| = {worst['r']:.1e} m,"
      f" max |b - b_flat| = {worst['b']:.1e}, max |m - m_flat| = {worst['m']:.1e} kg")
print(f"Control (J_t frozen, CoP violated), same integrator: max CG deviation {ctrl:.2e} m")
