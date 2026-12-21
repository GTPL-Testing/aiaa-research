"""[tf7/repaired] As tf7/build_fd.py, but the localization step tables are replaced cellwise by
max(localize.py table, rigorous Arb table from verify-tvc-arb/loc_arb.py (DUMP_RIG)), so that the consumed tables
dominate the rigorous Lemma 4.0 bounds on every cell (the original tf=7 tables fail at one cell, see loc_arb output).
usage: build_fd_rep.py CAP   -> fd_7.0_{CAP}_2100_rep.npz"""
import os, sys
os.environ.setdefault("OMP_NUM_THREADS", "1"); os.environ["FASTL"] = "1"
HERE = os.path.dirname(os.path.abspath(__file__)); PT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, PT); os.chdir(PT)
import numpy as np, certificate2 as C2, riccati_cert as R
from witness_nl import gtpl, segments_bangbang, evaluate_segments
from localize import localize
tf, Nf, ss, rho = 7.0, 2100, 0.5, (0.1, 45.0); capS = sys.argv[1]; cap = np.deg2rad(float(capS))
P = gtpl(); par = dict(C2.PAR); par.update(tau=0.03, zeta=0.15, xi=0.15, lam_max=0.01, kap=0.03, cap=cap)
par['eta1_time'] = 1/15
vf0, pf0, info, _ = localize(P, tf, ss, cap=cap)
rg = np.load(os.path.join(HERE, f"rig_tables_7.0_{capS}.npz"))
assert abs(rg['ds'] - vf0.ds) < 1e-15
vcell = np.maximum(vf0.cells, rg['vrig']); pcell = np.maximum(pf0.cells, rg['prig'])
print(f"cells raised: v {int(np.sum(rg['vrig'] > vf0.cells))}, phi {int(np.sum(rg['prig'] > pf0.cells))}; max raise v {np.max(vcell-vf0.cells):.3e}")
dsg = vf0.ds
def stepfun(cellvals):      # identical to localize.stepfun
    def f(x):
        x = np.asarray(x, dtype=float)
        i = np.clip(np.floor(x/dsg).astype(int), 0, len(cellvals)-1)
        j = np.clip(np.ceil(x/dsg).astype(int)-1, 0, len(cellvals)-1)
        return np.maximum(cellvals[i], cellvals[j])
    return f
vf = stepfun(vcell); pf = stepfun(pcell); vf.cells = vcell; pf.cells = pcell; vf.ds = pf.ds = dsg
FD = R.fine_data(P, tf, ss, Nf, par, (vf, pf), rho, 0.1)
D = C2.setup(P, tf, ss, int(round(10*tf)), par, loc=(vf, pf))
cE = np.cos(min(D['K2']*ss**2/2, cap))
D['Penmax'] = (par['xi']/(cE*(1-info['c_abs'])) + par['zeta']*info['lat_fac'])*info['E0']
mt = C2.moment_term(D, rho)
G = evaluate_segments(P, tf, ss, segments_bangbang(P, tf, ss, np.load(f"witness_cone_{tf}_{ss}.npy")))['G']
print(f"moment term {mt:.6e}  G_w {G:.6e}  Penmax {D['Penmax']:.4e}")
np.savez(os.path.join(HERE, f"fd_7.0_{capS}_2100_rep.npz"), S=FD['S'], Lk=FD['Lk'], g0=FD['g0'], gw=FD['gw'], Mlate=FD['Mlate'],
         lam_lb=FD['lam_lb'], lam_ub=FD['lam_ub'], Nb2=FD['Nb2'], terminal=FD['terminal'], h=FD['h'], Nf=Nf, mt=mt, G=G, rho=rho,
         phicells=pcell, vcells=vcell, ds=dsg, info=np.array([info['E0'], info['c_abs'], info['lat_fac']]), Penmax=D['Penmax'], par=str(par))
