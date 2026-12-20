"""Lemma 4 of math/10: the five pointwise bounds (B1)-(B5), attacked by global optimisation.

Each bound is written as a ratio LHS/RHS that the lemma says is at most 1. The auxiliaries are set to the smallest
values the lemma allows (q = |x|^2/p, G = |u'' - 2 rho u' - kappa u - k e3| + s|k| + q, s = sin(tilt),
sigma from s_f = |u|), which is where a counterexample would have to live. Every other quantity is free over a wide
box: |u| over four decades, tilt up to 89.9 deg, u' and u'' over five decades, any rho, kappa, k, L_b in (0, p],
any phi. b', P b'' come from the jet-arithmetic flat map of fcheck.py, not from the formulas used in the proof.

Search: scipy differential_evolution (several seeds) followed by Nelder-Mead, plus 200000 random draws.
A maximum that reaches 1 to many digits but not above shows the bound is tight and the search was able to find its
edge; a maximum above 1 + 1e-9 would be a counterexample.
"""
import sys
import os
import numpy as np
from scipy.optimize import differential_evolution, minimize

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fcheck import flat, E3

EPS = 1.3497


def unpack(z):
    lf, tilt, az, lu1, d1a, d1b, lu2, d2a, d2b, rho, kap, kk, lam, phr = z
    f = 10**lf
    b = np.array([np.sin(tilt) * np.cos(az), np.sin(tilt) * np.sin(az), np.cos(tilt)])
    sph = lambda a, c: np.array([np.sin(a) * np.cos(c), np.sin(a) * np.sin(c), np.cos(a)])
    u = f * b
    u1 = 10**lu1 * sph(d1a, d1b)
    u2 = 10**lu2 * sph(d2a, d2b)
    p = u[2]
    return u, u1, u2, p, f, np.sin(tilt), rho, 3 * kap, kk * f, lam * p, phr * p


def ratios(z):
    u, u1, u2, p, f, s, rho, kap, k, Lb, phi = unpack(z)
    F = flat(u[None], u1[None], u2[None], EPS)
    bd, Pb, tau = F['bd'][0], F['Pbdd'][0], F['tau'][0]
    x = u1 - rho * u
    q = (x @ x) / p
    Gv = np.linalg.norm(u2 - 2 * rho * u1 - kap * u - k * E3) + s * abs(k) + q
    sig = np.hypot(f + EPS * q / Lb, EPS * Gv / Lb)
    nb = np.linalg.norm(bd)
    return dict(B1=f * nb / np.linalg.norm(x), B2=f * nb**2 / q, B3=f * np.linalg.norm(Pb) / Gv,
                B4lo=p / tau, B4hi=tau / sig, B5=(2 * phi * p - phi**2) / f**2)


lo = [-1, 0, 0, -3, 0, 0, -3, 0, 0, -3, -3, -3, 1e-3, -5]
hi = [3, np.radians(89.9), 2 * np.pi, 2, np.pi, 2 * np.pi, 2, np.pi, 2 * np.pi, 3, 3, 3, 1.0, 5]
bounds = list(zip(lo, hi))
rng = np.random.default_rng(4)
best = {}
Z = rng.uniform(lo, hi, size=(200000, len(lo)))
for z in Z:
    for kname, v in ratios(z).items():
        if np.isfinite(v) and v > best.get(kname, (-np.inf,))[0]:
            best[kname] = (v, z)
print('random draws (200000):', {k: f'{v[0]:.12f}' for k, v in best.items()})
for kname in ('B1', 'B2', 'B3', 'B4lo', 'B4hi', 'B5'):
    obj = lambda z, kname=kname: -np.nan_to_num(ratios(np.clip(z, lo, hi))[kname], nan=-1e3)
    for seed in range(4):
        r = differential_evolution(obj, bounds, seed=seed, maxiter=300, popsize=30, tol=1e-12, polish=False)
        r2 = minimize(obj, r.x, method='Nelder-Mead', options=dict(xatol=1e-12, fatol=1e-15, maxiter=20000))
        for rr in (r, r2):
            if -rr.fun > best[kname][0]:
                best[kname] = (-rr.fun, np.clip(rr.x, lo, hi))
    v, z = best[kname]
    deg = np.degrees(z[1])
    print(f'{kname:5s} max LHS/RHS = {v:.12f}   (tilt {deg:5.1f} deg)   {"COUNTEREXAMPLE" if v > 1 + 1e-9 else "holds"}')
