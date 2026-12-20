"""Continuous-time certificates on the 8 in-air scenarios: a lower bound on the fuel of ANY flight at the open-loop
comparison's final time, and a lower bound on the flight time of ANY flight, under the planners' limits and under the
actuators' physical limits. Compared with the planners' fuel and minimum final times in results/openloop_flat.json.

Usage: OMP_NUM_THREADS=1 .venv/bin/python scripts/certify_bounds.py  -> results/bounds_cert.json
"""
import json
import os
import sys
import time
import warnings

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))
warnings.filterwarnings('ignore')

from gtpl_guidance.params import default_vehicle, default_config
from gtpl_guidance.fuelbound import Limits, fuel_lower_bound, min_tf_lower_bound

TARGET = np.array([0, 0, 1.5])
M0 = 80.0
HERE = os.path.dirname(__file__)


def main():
    veh, cfg = default_vehicle(), default_config()
    stored = json.load(open(os.path.join(HERE, '..', 'results', 'openloop_flat.json')))
    limits = dict(planning=Limits.planning(veh, cfg, M0), physical=Limits.physical(veh, cfg, M0))
    out = dict(limits={k: dict(T_lo=v.T_lo, T_hi=v.T_hi, cone_deg=float(np.degrees(v.cone))) for k, v in limits.items()},
               cases=[])
    for row in stored:
        a = row['tfB+0.5']
        tf = a['F1']['tf']
        rec = dict(name=row['name'], r0=row['r0'], v0=row['v0'], tf=tf,
                   fuel=dict(zoh3=a['LB']['fuel'], B=a['B']['fuel'], S=a['S']['fuel'], F1=a['F1']['fuel'], F=a['F']['fuel']),
                   tmin=dict(zoh3_noncone=row['tf3'], B=row['tfB'], F=row['tfF']))
        for name, lim in limits.items():
            t0 = time.time()
            fb = fuel_lower_bound(tf, row['r0'], row['v0'], TARGET, np.zeros(3), lim)
            t1 = time.time()
            tl, ok = min_tf_lower_bound(row['r0'], row['v0'], TARGET, np.zeros(3), lim, lo=2.0, grid=0.01)
            rec[name] = dict(fuel=fb.fuel, dv=fb.dv, fuel_moment=fb.fuel_moment, dv_moment=fb.dv_moment,
                             lam=fb.lam.tolist(), fuel_wall=t1 - t0, tmin=tl, tmin_grid_certified=ok,
                             tmin_wall=time.time() - t1)
        out['cases'].append(rec)
        p = rec['planning']
        print(f"{row['name'][:3]} tf {tf:.2f}: cert {p['fuel']:.4f} (moment {p['fuel_moment']:.4f}, zoh3 {a['LB']['fuel']:.4f}) "
              f"F1 {a['F1']['fuel']:.4f} gap {100 * (a['F1']['fuel'] / p['fuel'] - 1):.2f} % | "
              f"tmin cert {p['tmin']:.3f} ({rec['physical']['tmin']:.3f} physical) B {row['tfB']:.3f} F {row['tfF']:.3f}", flush=True)
        with open(os.path.join(HERE, '..', 'results', 'bounds_cert.json'), 'w') as f:
            json.dump(out, f, indent=1)


if __name__ == '__main__':
    main()
