"""[tf7] Multiplier generator (NOT part of the proof): solve the discrete dissipation-inequality SDP
   min  h * sum_k lam_k Nb2_k
   s.t. lam_lb <= lam <= max(lam_ub, lam_lb),  P_N = -terminal,
        H_k(lam_k, P_{k+1}) - blkdiag(P_k, 0) <= -delta * diag(0,0,0,0,h,h^3/12)   (6x6, k = 0..N-1)
with H_k = E^T S~_k(lam_k) E + T_k^T P_{k+1} T_k exactly as in riccati_cert.riccati_check.  Any feasible (lam, P) makes the
Riccati recursion pass (P_k dominates the Riccati value matrix by induction).  The resulting lam is then checked by the
float recursion and (separately) by the Arb pipeline.
usage: lmi_opt.py FD.npz DELTA OUT.npz"""
import os, sys, time
os.environ.setdefault("OMP_NUM_THREADS", "1")
import numpy as np, cvxpy as cp
fd = np.load(sys.argv[1]); delta = float(sys.argv[2]); out = sys.argv[3]
S, Lk, g0, gw, Ml = fd['S'], fd['Lk'], fd['g0'], fd['gw'], fd['Mlate']
h = float(fd['h']); Nf = int(fd['Nf']); term = fd['terminal']
lb = fd['lam_lb']; ub = np.maximum(fd['lam_ub'], fd['lam_lb']); Nb2 = fd['Nb2']
# congruence scaling of u=(a,b) so the uu-block is O(1)
su = np.array([1/np.sqrt(h), 1/np.sqrt(h**3/12)])
Dg = np.diag([1, 1, 1, 1, su[0], su[1]])
lam = cp.Variable(Nf)
Pv = [cp.Variable((4, 4), symmetric=True) for _ in range(Nf)] + [None]
cons = [lam >= lb, lam <= ub]
idx = [0, 1, 4, 5]
t0 = time.time()
for k in range(Nf):
    E = np.zeros((4, 6)); E[range(4), idx] = 1
    T = np.zeros((4, 6)); T[0] = [1, h, 0, 0, h**2/2, -h**3/12]; T[1] = [0, 1, 0, 0, h, 0]; T[2, 2] = 1; T[3, 3] = 1
    T[2, idx] += g0[k]; T[3, idx] += gw[k]
    Wd = np.diag([0, 0, h, h**3/12])
    S0 = E.T@(S[k] - Ml[k]*Wd)@E; S1 = E.T@(Lk[k] - Wd)@E
    S0 = Dg@S0@Dg; S1 = Dg@S1@Dg; Ts = T@Dg
    Pn = -term if k == Nf-1 else Pv[k+1]
    M = S0 + lam[k]*S1 + Ts.T@Pn@Ts
    Z = np.zeros((4, 2)); 
    M = M - cp.bmat([[Pv[k], Z], [Z.T, np.zeros((2, 2))]]) + delta*np.diag([0, 0, 0, 0, 1, 1])
    cons.append(0.5*(M+M.T) << 0)
pr = cp.Problem(cp.Minimize(h*Nb2@lam), cons)
print(f"built in {time.time()-t0:.0f}s", flush=True)
pr.solve(solver='CLARABEL', verbose=bool(os.environ.get("VERB")), max_iter=400)
print(pr.status, f"obj {pr.value:.6e}  [{time.time()-t0:.0f}s]", flush=True)
np.savez(out, lam=np.clip(lam.value, lb, ub), obj=pr.value, delta=delta)
