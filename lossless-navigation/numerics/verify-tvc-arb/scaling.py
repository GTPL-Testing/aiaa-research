"""Transfer of the gimbal-only certificates (math/06) to a vehicle with another centre-of-percussion offset.

With constant mass, held roll and unlimited gimbal rate, the model depends on the body only through eps = J_t/(m L):
    y'' = (T_a/m - eps |b'|^2) b - g0 e_z,   T_perp/m = -eps P_b b'',   r = y - eps b.
If (r, b, T, mu)(t) is a trajectory for eps, then r'(t) = lam r(t/c), b'(t) = b(t/c), T'(t) = T(t/c), mu'(t) = mu(t/c),
with c = sqrt(lam), is a trajectory for eps' = lam eps: accelerations, thrust, gimbal angle, tilt and r_z/|r_h| are
unchanged, lengths scale by lam, times by c, velocities by c. So F'(c t_f) = {(lam r0, c v0) : (r0, v0) in F(t_f)}, a
linear image: one is convex iff the other is. For lam <= 1, |(lam dr, c dv)| >= lam |(dr, dv)|, so a certified distance
d from the midpoint to F(t_f) gives the distance lam d for F'(c t_f). The argument is exact; nothing is re-certified.

This script prints the transferred values (rounded so that they stay valid lower bounds) and checks the scaling
numerically: the gain of each stored witness, recomputed from scratch with eps' at the scaled times, is lam times the
original. Run from numerics/proof-tvc:  python ../verify-tvc-arb/scaling.py
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'proof-tvc'))
from witness_nl import gtpl, segments_bangbang, evaluate_segments

OLD = dict(Jt=63.6, L=0.589)        # constants every stored certificate was computed with (m = 79.88 kg)
NEW = dict(Jt=25.10, L=0.580)       # mass properties of the simulator at the same mass (context/vehicle.md section 1)
# (t_f, s*, certified distance): math/06 table 3, 5.7, 5.8, 5.9, section 6; the distances are rounded down
CERT = ((1.0, 0.25, 9.6e-6), (2.0, 0.5, 9.2e-5), (3.0, 0.5, 4.78e-5), (5.0, 0.5, 2.3e-6), (7.0, 0.5, 6.1e-5))

P, Q = gtpl(**OLD), gtpl(**NEW)
lam = Q['eps'] / P['eps']; c = np.sqrt(lam)
print(f"eps {P['eps']:.5f} -> {Q['eps']:.5f} m, lam = {lam:.5f}, c = {c:.5f}")
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'proof-tvc')
for tf, ss, d in CERT:
    n = np.load(os.path.join(here, f'witness_cone_{tf}_{ss}.npy'))
    G = evaluate_segments(P, tf, ss, segments_bangbang(P, tf, ss, n))['G']
    G2 = evaluate_segments(Q, c * tf, c * ss, segments_bangbang(Q, c * tf, c * ss, n / lam))['G']
    print(f"t_f {tf:.0f} -> {c * tf:.4f} s, s* {ss} -> {c * ss:.4f} s, distance {d:.1e} -> {np.floor(lam * d * 10**np.ceil(1 - np.log10(lam * d))) / 10**np.ceil(1 - np.log10(lam * d)):.1e} m, "
          f"witness gain {G:.6e} -> {G2:.6e}, ratio/lam - 1 = {G2 / G / lam - 1:+.1e}")
    assert abs(G2 / G / lam - 1) < 1e-5
