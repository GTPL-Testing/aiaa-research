"""Flight-time margin of planner F over a whole region of initial states (the descent of a 50 m hop).

The region is split into boxes. For each box C, with the vehicle upright and not rotating at hand-over:
  * t_hi(C): one final time at which program F is feasible (with zero state-constraint slack) at every vertex of C.
    F's constraints are jointly convex in the initial position/velocity and the spline coefficients, so F is then
    feasible, and its plan flyable by Theorem F, from EVERY state in C.
  * t_lo(C): one multiplier proves that no flight of duration t_lo leaves any vertex of C and lands; its margin is
    affine in the initial state, so this holds for every state in C, and by the hover argument for every shorter flight.
So for every initial state in C, F lands in t_hi(C) and the shortest possible landing takes longer than t_lo(C):
F's flight time exceeds the true minimum by less than t_hi(C) - t_lo(C).

The problem is invariant under rotation about the vertical through the pad and under reflection, so states are taken
with horizontal offset along +x (rho >= 0, y = 0) and lateral velocity vy >= 0.

Usage: OMP_NUM_THREADS=1 .venv/bin/python scripts/certify_envelope.py [m0 ...]  -> results/envelope_cert.json
"""
import itertools
import json
import os
import sys
import time
import warnings
from multiprocessing import Pool

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))
warnings.filterwarnings('ignore')

from gtpl_guidance.params import default_vehicle, default_config
from gtpl_guidance.fuelbound import Limits, region_min_tf_lower_bound, hover_extends
from gtpl_guidance.fcg import FCG

TARGET = np.array([0, 0, 1.5])
HERE = os.path.dirname(__file__)
# (rho, z, vx, vy, vz) break points
GRID = dict(rho=[0, 5, 10, 15, 20], z=[40, 45, 50, 55, 60], vx=[-3, 0, 3], vy=[0, 3], vz=[-6, -3, 0])
STEP = 0.05
SLACK_TOL = 1e-6


def vertex_state(v):
    rho, z, vx, vy, vz = v
    return np.array([rho, 0.0, z]), np.array([vx, vy, vz])


def f_feasible(F, m0, v, tf):
    r0, v0 = vertex_state(v)
    c, info = F.solve(r0, v0, m0, np.eye(3), np.zeros(3), TARGET, tf)
    return c is not None and info['status'] == 'optimal' and info['slack'] <= SLACK_TOL


def run_cell(args):
    m0, lo_corner, hi_corner = args
    veh, cfg = default_vehicle(), default_config()
    F = FCG(veh, cfg, S=16)
    lim = Limits.planning_rigid(veh, cfg, m0, F.eps)
    verts = [tuple(c) for c in itertools.product(*zip(lo_corner, hi_corner))]
    verts = sorted(set(verts))
    t0 = time.time()
    t_lo, lam = region_min_tf_lower_bound([vertex_state(v) for v in verts], TARGET, np.zeros(3), lim, lo=2.0, hi=12.0,
                                          tol=0.01)
    t1 = time.time()
    tf, order, t_hi, solves = np.ceil(t_lo / STEP) * STEP, list(verts), None, 0
    while tf < 20.0:
        ok = True
        for k, v in enumerate(order):
            solves += 1
            if not f_feasible(F, m0, v, tf):
                order.insert(0, order.pop(k))          # check the hardest vertex first next time
                ok = False
                break
        if ok:
            t_hi = float(tf)
            break
        tf += STEP
    return dict(m0=m0, lo=list(lo_corner), hi=list(hi_corner), n_vertices=len(verts), t_lo=t_lo,
                lam=None if lam is None else lam.tolist(), t_hi=t_hi,
                margin=None if t_hi is None else t_hi - t_lo, wall_lo=t1 - t0, wall_hi=time.time() - t1, solves=solves)


def main():
    masses = [float(a) for a in sys.argv[1:]] or [80.0, 77.0]
    veh, cfg = default_vehicle(), default_config()
    for m0 in masses:
        assert hover_extends(Limits.planning(veh, cfg, m0), veh.m_dry)
    keys = list(GRID)
    cells = []
    for m0 in masses:
        for idx in itertools.product(*[range(len(GRID[k]) - 1) for k in keys]):
            lo = tuple(GRID[k][i] for k, i in zip(keys, idx))
            hi = tuple(GRID[k][i + 1] for k, i in zip(keys, idx))
            cells.append((m0, lo, hi))
    out = dict(grid=GRID, keys=keys, step=STEP, slack_tol=SLACK_TOL, masses=masses, cells=[])
    path = os.path.join(HERE, '..', 'results', 'envelope_cert.json')
    with Pool(4) as pool:
        for rec in pool.imap_unordered(run_cell, cells):
            out['cells'].append(rec)
            print(f"m0 {rec['m0']:.0f} {rec['lo']} -> {rec['hi']}: t_lo {rec['t_lo']:.3f} t_hi {rec['t_hi']} "
                  f"margin {rec['margin']} [{rec['wall_lo']:.0f}+{rec['wall_hi']:.0f} s, {rec['solves']} solves]", flush=True)
            with open(path, 'w') as f:
                json.dump(out, f, indent=1)
    m = [c['margin'] for c in out['cells'] if c['margin'] is not None]
    print(f"{len(m)}/{len(out['cells'])} cells certified; margin max {max(m):.3f} s, median {np.median(m):.3f} s")


if __name__ == '__main__':
    main()
