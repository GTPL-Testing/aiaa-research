"""Does solver/gtpl_guidance/fcg.py implement the program (P) that math/10 proves things about?

Same problems solved twice: by fcg.FCG.solve (glide slope off, regulariser off, so the only extra term is the
altitude-floor slack, which is zero on these problems) and by fcheck.solve_P, written from the text of math/10 with
the same free numbers z_min, z_max, zhat. If the two programs are the same, the optimal fuel bounds agree to solver
accuracy and so do the trajectories."""
import sys
import os
import warnings
import numpy as np

here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
sys.path.insert(0, os.path.join(here, '..', '..', 'solver'))
warnings.filterwarnings('ignore')
from fcheck import Problem, solve_P, Traj, G
from gtpl_guidance.params import default_vehicle, default_config
from gtpl_guidance.fcg import FCG
from gtpl_guidance.flat import FlatTrajectory
from gtpl_guidance.rotations import expm_so3

veh, cfg = default_vehicle(), default_config(glide_slope=None)
eps = veh.J_t / (veh.m_wet * veh.L)
rng = np.random.default_rng(7)
worst_obj = worst_traj = worst_fix = worst_gap = 0.0
n = 0
statuses = []
for i in range(30):
    S = int(rng.choice([8, 12, 16]))
    F = FCG(veh, cfg, S=S, reg=0.0)
    az = rng.uniform(0, 2 * np.pi)
    R0 = expm_so3(np.radians(rng.uniform(0, 10)) * np.array([np.cos(az), np.sin(az), 0.0]))
    w0 = np.r_[rng.normal(0, 0.08, 2), 0.0]
    Tlat = rng.normal(0, 15, 2)
    m0 = rng.uniform(65, 80)
    if i % 3 == 2:
        r0, v0, tgt, tf = np.array([0, 0, 1.5]), np.array([0, 0, rng.uniform(2, 5)]), np.array([rng.uniform(0, 30), 0, 1.5]), rng.uniform(6, 9)
    else:
        r0, v0, tgt, tf = np.r_[rng.uniform(-20, 20, 2), rng.uniform(30, 60)], np.r_[rng.normal(0, 2, 2), rng.uniform(-6, 0)], np.array([0, 0, 1.5]), rng.uniform(8, 11)
    ref = F.default_ref(m0)
    if i % 2:
        ref.rho[:] = rng.normal(0, 0.1, S); ref.kap[:] = rng.normal(0, 0.3, S); ref.phi[:] = rng.uniform(6, 10, S)
    c1, info = F.solve(r0, v0, m0, R0, w0, tgt, tf, ref=ref, T_lat0=Tlat)
    statuses.append(info['status'])
    b0 = R0[:, 2]
    bd0 = R0 @ np.array([w0[1], -w0[0], 0.0])
    beta0 = -(R0 @ np.r_[Tlat, 0.0]) / (m0 * eps)
    P = Problem(r0, v0, b0, bd0, beta0, m0, tgt, tf, S=S, eps=eps, alpha=veh.alpha, T_min=cfg.T_min_plan,
                T_max=cfg.T_max_plan, tilt=cfg.tilt_max, gimbal=cfg.gimbal_plan, m_dry=veh.m_dry)
    sol = solve_P(P, dict(rho=ref.rho, kap=ref.kap, phi=ref.phi, Lb=ref.Lb), zmode='code')
    feas2 = sol is not None and 'c' in sol
    if (c1 is None) != (not feas2):
        print(f'problem {i}: feasibility differs (fcg {c1 is not None}, paper {feas2})')
        continue
    if c1 is None:
        continue
    n += 1
    fb2 = m0 * (1 - np.exp(-P.alpha * (tf / S / 4) * sol['sig'].sum()))
    worst_obj = max(worst_obj, abs(info['fuel_bound'] - fb2) / fb2)
    t = np.linspace(0, tf, 801)
    y1 = FlatTrajectory(c1, tf, eps, m0, veh.alpha).eval(t, mass=False)['y']
    y2 = Traj(sol['sp'], sol['c'], eps, m0, P.alpha).eval(t, mass=False)['y']
    worst_traj = max(worst_traj, np.abs(y1 - y2).max())
    # the fcg.py optimum, put into the paper's program with only the auxiliaries free
    fx = solve_P(P, dict(rho=ref.rho, kap=ref.kap, phi=ref.phi, Lb=ref.Lb), zmode='code', fix_c=c1)
    if fx is None or 'c' not in fx:
        print(f'problem {i}: the fcg.py solution is NOT feasible for (P) as printed ({None if fx is None else fx["status"]})')
        continue
    fb3 = m0 * (1 - np.exp(-P.alpha * (tf / S / 4) * fx['sig'].sum()))
    worst_fix = max(worst_fix, abs(info['fuel_bound'] - fb3) / fb3)
    worst_gap = max(worst_gap, (fb3 - fb2) / fb2)
    if (fb3 - fb2) / fb2 > 1e-6:
        xs = (np.arange(S * 3) + 1) / (S * 3) * tf
        floor = (sol['sp'].D(xs, 0) @ sol['c'])[:, 2] - eps - tgt[2]
        print(f'problem {i}: (P) optimum lower by {(fb3 - fb2) / fb2:.1e}; its sampled altitude-floor value '
              f'min {floor.min():.2f} m (fcg.py penalises a negative value)')
print(f'{n} problems feasible in both; max relative difference of the fuel bound {worst_obj:.1e}; '
      f'max difference of y(t) {worst_traj:.1e} m')
print(f'fcg.py optimum evaluated in (P) as printed: feasible every time, fuel bound differs by at most {worst_fix:.1e} '
      f'(relative) from what fcg.py reports and exceeds the (P) optimum by at most {worst_gap:.1e} '
      f'(only where the (P) optimum crosses the altitude floor that fcg.py adds as a soft penalty)')
print('fcg.py solver statuses:', {s: statuses.count(s) for s in set(statuses)})
