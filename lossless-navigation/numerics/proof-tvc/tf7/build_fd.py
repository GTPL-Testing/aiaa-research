"""[tf7] Build the fine Riccati data (riccati_cert.fine_data) for tf, s*=0.5, cap, Nf, with the TVC-2/3/5 parameters
(zeta=xi=0.15, kap=0.03, lam_max=0.01, eta1=1/15, rho=(0.1,45), rhoc=0.1), plus G_w and the moment term.
usage: build_fd.py TF CAP NF [RHO0:RHOW]   -> tf7/fd_{TF}_{CAP}_{NF}.npz"""
import os, sys
os.environ.setdefault("OMP_NUM_THREADS", "1"); os.environ["FASTL"] = "1"
HERE = os.path.dirname(os.path.abspath(__file__)); PT = os.path.dirname(HERE)
sys.path.insert(0, PT); os.chdir(PT)
import numpy as np, certificate2 as C2, riccati_cert as R
from witness_nl import gtpl, segments_bangbang, evaluate_segments
from localize import localize
tf = float(sys.argv[1]); capS = sys.argv[2]; Nf = int(sys.argv[3]); ss = 0.5
rho = tuple(float(y) for y in (sys.argv[4] if len(sys.argv) > 4 else "0.1:45").split(':'))
cap = None if capS == 'none' else np.deg2rad(float(capS))
P = gtpl(); par = dict(C2.PAR); par.update(tau=0.03, zeta=0.15, xi=0.15, lam_max=0.01, kap=0.03, cap=cap)
par['eta1_time'] = float(os.environ.get('ETA1', 1/15))
vf, pf, info, _ = localize(P, tf, ss, cap=cap)
print("localization", {k: round(float(v), 5) for k, v in info.items()})
FD = R.fine_data(P, tf, ss, Nf, par, (vf, pf), rho, 0.1)
D = C2.setup(P, tf, ss, int(round(10*tf)), par, loc=(vf, pf))
cE = np.cos(min(D['K2']*ss**2/2, cap if cap else np.pi))
D['Penmax'] = (par['xi']/(cE*(1-info['c_abs'])) + par['zeta']*info['lat_fac'])*info['E0']
mt = C2.moment_term(D, rho)
wf = os.environ.get("WITNESS", f"witness_cone_{tf}_{ss}.npy")
G = evaluate_segments(P, tf, ss, segments_bangbang(P, tf, ss, np.load(wf)))['G']
print(f"moment term {mt:.6e}  G_w {G:.6e}  Penmax {D['Penmax']:.4e}")
out = os.path.join(HERE, f"fd_{tf}_{capS}_{Nf}" + (f"_{rho[0]}_{rho[1]}" if len(sys.argv) > 4 else "") + ".npz")
np.savez(out, S=FD['S'], Lk=FD['Lk'], g0=FD['g0'], gw=FD['gw'], Mlate=FD['Mlate'], lam_lb=FD['lam_lb'],
         lam_ub=FD['lam_ub'], Nb2=FD['Nb2'], terminal=FD['terminal'], h=FD['h'], Nf=Nf, mt=mt, G=G, rho=rho,
         phicells=pf.cells, vcells=vf.cells, ds=vf.ds,
         info=np.array([info['E0'], info['c_abs'], info['lat_fac']]), Penmax=D['Penmax'], par=str(par))
print("saved", out)
