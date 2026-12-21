"""[tf7] Write theirs_riccati_{TF}_{CAP}.npz (format of verify-tvc/dump_riccati.py) from tf7/fd_*.npz + a multiplier file,
so that the verify-tvc scripts (copied here unchanged except paths/precision) re-check it.
usage: dump_mine.py FD.npz LAM.npz TF CAP"""
import sys, numpy as np
fd = np.load(sys.argv[1]); lam = np.load(sys.argv[2])['lam']
np.savez(f"theirs_riccati_{float(sys.argv[3])}_{sys.argv[4]}.npz", lam=lam, S=fd['S'], Lk=fd['Lk'], g0=fd['g0'], gw=fd['gw'],
         Mlate=fd['Mlate'], lam_lb=fd['lam_lb'], lam_ub=fd['lam_ub'], Nb2=fd['Nb2'], terminal=fd['terminal'],
         phicells=fd['phicells'], vcells=fd['vcells'], ds=fd['ds'], info=fd['info'], moment=fd['mt'], Penmax=fd['Penmax'], par=fd['par'])
print("dumped", sys.argv[3], sys.argv[4], "moment", float(fd['mt']))
