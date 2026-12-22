"""Flights behind the two papers, as JSON for the 3D viewer (format: sim/viewer/README.md in the lander repository).

  inair        algorithm paper: CoP-SOCP against SCvx on in-air case 7, the case with the largest miss for both
  slow_hop     algorithm paper: pad hop case 5 with every solver time multiplied by 4
  witness      impossibility paper, Fig. 1: two landings and the average of the two, which the engine cannot fly
  hop_ring     impossibility paper, hop-ring figure: straight up at 6.44 m/s, landings 2 m away, none on the pad

The closed-loop flights include the solvers' real run times, so run this on an idle machine: a busy one makes SCvx land
worse than in the paper's tables. The flights are checked against those tables before anything is written.

Usage: OMP_NUM_THREADS=1 .venv/bin/python scripts/export_replays.py [name ...]   -> ../simulations/<name>.json
"""
import json
import os
import sys
import warnings
from dataclasses import replace

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
sys.path.insert(0, HERE)
warnings.filterwarnings('ignore')

from gtpl_guidance.dynamics import deriv
from gtpl_guidance.guidance import PlannerS, PlannerF, min_tf_3dof, min_tf_F
from gtpl_guidance.lcvx3dof import solve_3dof_relaxation
from gtpl_guidance.params import G0, default_config, default_vehicle
from gtpl_guidance.reference_nlp import guess_from_3dof, solve_reference
from gtpl_guidance.rotations import R_to_quat, gimbal_dir, quat_mul, quat_to_R
from gtpl_guidance.sim6dof import simulate
from run_mc_flat import SIM, _stored
from run_montecarlo import TF_MARGIN, draw_case

OUT = os.path.join(HERE, '..', '..', 'simulations')
ROW_S = 0.04
VEH = default_vehicle()


def track(name, t, p, v, q, f, m, ok, text, *, wind=None, plans=(), phases=(), miss=0.0, speed=0.0, tilt=0.0):
    """q is scalar-first like the rest of this package; the file has x, y, z, w."""
    flat = lambda a, d: np.round(np.asarray(a, float), d).ravel().tolist()
    wind = np.zeros((len(t), 2)) if wind is None else np.tile(wind[:2], (len(t), 1))
    return dict(name=name, t=flat(t, 3), p=flat(p, 4), v=flat(v, 3), q=flat(np.asarray(q)[:, [1, 2, 3, 0]], 5), f=flat(f, 2),
                m=flat(m, 3), wind=flat(wind, 2), phases=[list(x) for x in phases],
                plans=[[round(float(a), 3), flat(b, 3)] for a, b in plans],
                result=dict(ok=ok, text=text, miss_m=round(miss, 4), speed_mps=round(speed, 3), tilt_deg=round(tilt, 2)))


def write(name, target, tracks, thrust=(400.0, 1000.0)):
    data = dict(format=1, vehicle='monarch', source=f'scripts/export_replays.py {name}', com_height=VEH.land_height,
                thrust_min=thrust[0], thrust_max=thrust[1], gimbal_deg=15.0, target=[round(float(c), 4) for c in target[:2]],
                tracks=tracks)
    path = os.path.join(OUT, f'{name}.json')
    with open(path, 'w') as fh:
        json.dump(data, fh, separators=(',', ':'))
    print('wrote', os.path.normpath(path), os.path.getsize(path) // 1000, 'kB')


# ------------------------------------------------------------------ algorithm paper: closed-loop flights
def closed_loop(scenario, case, method, name):
    cfg = default_config(glide_slope=None) if scenario == 'hop' else default_config()
    r0, v0, R0, w0, m0, target, opts = draw_case(scenario, case)
    if method.startswith('S'):
        planner = PlannerS(VEH, cfg, target, _stored(scenario)[case][0] + TF_MARGIN)
    else:
        tf3 = min_tf_3dof(r0, v0, m0, target, VEH, cfg)
        planner = PlannerF(VEH, cfg, target, min_tf_F(r0, v0, m0, R0, w0, target, VEH, cfg, lo=tf3) + 0.25)
    opts = replace(opts, log=True, **SIM[method])
    plans = []

    def recording(t, x, prev, act):
        ref, info = planner(t, x, prev, act)
        if ref is not None:
            in_use = t + (opts.latency_scale * (info.get(opts.latency_key) or 0.0) if plans else 0.0)
            plans.append((in_use, [ref.at(s)['r'] for s in np.linspace(t, ref.tf_abs, 40)]))
        return ref, info

    x0 = np.concatenate([r0, v0, R_to_quat(R0), w0, [m0]])
    out = simulate(x0, target, recording, VEH, opts)
    log = out['log'][::2]
    if log[-1][0] < out['log'][-1][0]:
        log = np.vstack([log, out['log'][-1]])
    f = [T * gimbal_dir(th, ph) for th, ph, T in log[:, 15:18]]
    first = np.concatenate([[0.0], x0, [0.0, 0.0, m0 * G0, 0.0]])
    log, f = np.vstack([first, log]), np.vstack([[0.0, 0.0, m0 * G0], f])

    paper = next(r for r in json.load(open(os.path.join(HERE, '..', 'results', f'mc_{scenario}_flat.json')))
                 if r['case'] == case and r['method'] == method)
    print(f"{scenario} {case} {method}: {out['speed']:.2f} m/s, {out['pos_err']:.3f} m, {out['tilt_deg']:.1f} deg "
          f"(paper's run: {paper['speed']:.2f}, {paper['pos_err']:.3f}, {paper['tilt_deg']:.1f})")
    if out['success'] != paper['success'] or abs(out['speed'] - paper['speed']) > 0.15 or abs(out['pos_err'] - paper['pos_err']) > 0.1:
        raise SystemExit('This flight does not match the paper\'s table. Is the machine busy?')
    verdict = 'lands within the limits' if out['success'] else 'touches down outside the limits (1 m/s and 5°)'
    return target, track(name, log[:, 0], log[:, 1:4], log[:, 4:7], log[:, 7:11], f, log[:, 14], out['success'], verdict,
                         wind=opts.wind, plans=plans, miss=out['pos_err'], speed=out['speed'], tilt=out['tilt_deg'])


def inair():
    target, a = closed_loop('inair', 7, 'F10plainown', 'CoP-SOCP')
    _, b = closed_loop('inair', 7, 'Slat', 'SCvx')
    write('inair', target, [a, b])


def slow_hop():
    target, a = closed_loop('hop', 5, 'F5x4plainown', 'CoP-SOCP')
    _, b = closed_loop('hop', 5, 'Slat4', 'SCvx')
    write('slow_hop', target, [a, b])


# ------------------------------------------------------------------ impossibility paper
def witness():
    """Fig. 1 at 80 kg (so 5 and 12.5 m/s^2 are 400 and 1000 N), returned upright after the dive as in the theorem's
    upright-touchdown variant. The thrust direction is ideal: it swings instantly at the end of the dive."""
    mass, g, delta, omega, a_min, a_max, tf = 80.0, 9.81, np.radians(15.0), 0.4, 5.0, 12.5, 4.0
    s = delta / omega
    fine = np.linspace(0.0, tf, 40001)
    dive = fine < s
    angle = np.where(dive, delta + omega * fine, 0.0)
    a = np.where(dive, a_min, a_max)
    acc = np.stack([a * np.sin(angle), a * np.cos(angle) - g], axis=1)
    back = lambda y: np.vstack([-np.cumsum((0.5 * (y[1:] + y[:-1]) * (fine[1] - fine[0]))[::-1], axis=0)[::-1], np.zeros(2)])
    v = back(acc)
    r = back(v)
    tilt = np.where(dive, omega * fine, np.maximum(2 * delta - omega * fine, 0.0))
    rows = np.unique(np.concatenate([np.arange(0, len(fine), 400), [np.searchsorted(fine, s) - 1, np.searchsorted(fine, s)]]))
    n, t = len(rows), fine[rows]

    def flight(name, sign):
        rel = angle[rows] - tilt[rows]
        f = mass * a[rows, None] * np.stack([sign * np.sin(rel), 0 * rel, np.cos(rel)], axis=1)
        q = np.stack([np.cos(tilt[rows] / 2), 0 * t, sign * np.sin(tilt[rows] / 2), 0 * t], axis=1)
        p = np.stack([sign * r[rows, 0], 0 * t, r[rows, 1] + VEH.land_height], axis=1)
        vel = np.stack([sign * v[rows, 0], 0 * t, v[rows, 1]], axis=1)
        return track(name, t, p, vel, q, f, np.full(n, mass), True, 'lands at rest on the pad', phases=[(0, 'Dive'), (s, 'Brake')])

    f = mass * np.stack([0 * t, 0 * t, acc[rows, 1] + g], axis=1)
    middle = track('Average of the two', t, np.stack([0 * t, 0 * t, r[rows, 1] + VEH.land_height], axis=1),
                   np.stack([0 * t, 0 * t, v[rows, 1]], axis=1), np.tile([1.0, 0, 0, 0], (n, 1)), f, np.full(n, mass), False,
                   f'cannot be flown: it needs {f[:, 2].min():.0f} N and the engine\'s minimum is 400 N', phases=[(0, 'Dive'), (s, 'Brake')])
    write('witness', [0, 0], [flight('Landing', 1), flight('Mirror image', -1), middle])


def hop_ring():
    v0z, d, tf = 6.44, 2.0, 4.0
    cfg = default_config(glide_slope=None)
    r0, v0 = np.array([0, 0, 1.5]), np.array([0, 0, v0z])
    audit = json.load(open(os.path.join(HERE, '..', 'results', 'audit_hop_ring.json')))
    assert [r['D_feasible'] for r in audit if r['v0z'] == v0z] == [False, True, True, True]

    away = solve_3dof_relaxation(r0, v0, 80.0, np.array([d, 0, 1.5]), tf, VEH, cfg)
    best = solve_reference(r0, v0, 80.0, np.eye(3), np.zeros(3), np.array([d, 0, 1.5]), tf, VEH, cfg,
                           [('3dof',) + guess_from_3dof(away, cfg.N, 80.0)], max_iter=800)['best']
    # fly the solution's node thrusts through the rigid body, so the rows between nodes are real too
    J, L = VEH.inertia_lever(80.0)
    h, sub = tf / cfg.N, 60
    x, rows = best['X'][0].copy(), []
    for k in range(cfg.N):
        roll_torque = VEH.J_z * (best['X'][k + 1][12] - best['X'][k][12]) / h     # the solver uses the RCS too
        for j in range(sub):
            T = lambda l: (1 - l) * best['T'][k] + l * best['T'][k + 1]
            if j % 20 == 0:
                rows.append((k * h + j * h / sub, x.copy(), T(j / sub)))
            dt = h / sub
            f = lambda xx, l: deriv(xx, T(l), roll_torque, J, VEH.J_z, L, VEH.alpha)
            k1 = f(x, j / sub); k2 = f(x + dt / 2 * k1, (j + .5) / sub); k3 = f(x + dt / 2 * k2, (j + .5) / sub); k4 = f(x + dt * k3, (j + 1) / sub)
            x = x + dt / 6 * (k1 + 2 * k2 + 2 * k3 + k4)
    rows.append((tf, x.copy(), best['T'][-1]))
    end = np.linalg.norm(x[:3] - [d, 0, 1.5])
    print(f'hop ring: replayed plan ends {end:.4f} m from its target at {np.linalg.norm(x[3:6]):.4f} m/s')
    assert end < 0.02
    t = np.array([a for a, _, _ in rows]); X = np.array([b for _, b, _ in rows]); F = np.array([c for _, _, c in rows])

    tracks = []
    for i in range(4):   # the model is unchanged by a quarter turn about the vertical, so one solution gives four
        c, s_ = [(1, 0), (0, 1), (-1, 0), (0, -1)][i]
        Q = np.array([[c, -s_, 0], [s_, c, 0], [0, 0, 1.0]])
        turn = R_to_quat(Q)
        q = [quat_mul(quat_mul(turn, xx), turn * [1, -1, -1, -1]) for xx in X[:, 6:10]]
        tracks.append(track(f'Landing {i + 1}', t, X[:, :3] @ Q.T, X[:, 3:6] @ Q.T, q, F @ Q.T, X[:, 13], True,
                            f'lands {d:.0f} m from where it took off'))
    # what the 3-DOF relaxation calls optimal for landing back on the pad
    p3 = solve_3dof_relaxation(r0, v0, 80.0, r0, tf, VEH, cfg)
    norm = np.linalg.norm(p3.T, axis=1)
    k = np.minimum(np.searchsorted(p3.t, t, side='right') - 1, len(norm) - 1)
    vel = np.stack([np.interp(t, p3.t, p3.v[:, i]) for i in range(3)], axis=1)
    dt = (t - p3.t[k])[:, None]
    pos = p3.r[k] + dt * p3.v[k] + 0.5 * dt**2 * (p3.v[k + 1] - p3.v[k]) / (p3.t[1] - p3.t[0])
    print('relaxation thrust range', norm.min(), norm.max(), 'max sideways', np.abs(p3.T[:, :2]).max())
    tracks.append(track('Straight back down', t, pos, vel, np.tile([1.0, 0, 0, 0], (len(t), 1)), np.stack([0 * t, 0 * t, norm[k]], axis=1),
                        np.interp(t, p3.t, p3.m), False,
                        f'cannot be flown: the relaxation uses {norm.min():.0f} N and the planned minimum is {cfg.T_min_plan:.0f} N'))
    write('hop_ring', [0, 0], tracks, thrust=(cfg.T_min_plan, cfg.T_max_plan))


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    everything = dict(inair=inair, slow_hop=slow_hop, witness=witness, hop_ring=hop_ring)
    for wanted in sys.argv[1:] or everything:
        everything[wanted]()
