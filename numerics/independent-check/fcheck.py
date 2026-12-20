"""Independent machinery for checking Theorem F (math/10-landing-proof.md).

Written from the text of math/10 alone. Nothing here imports solver/gtpl_guidance: the spline, the flat map, the
rigid-body model and the convex program (P) are re-implemented, so that a shared bug cannot hide a failure.

  * spline      clamped uniform quintic B-spline in physical time (scipy BSpline)
  * flat map    b, b', b'' by truncated Taylor-series arithmetic on u = y'' + g e3 (not by the closed-form
                expressions of the proof), then a, l, tau as in (FLAT MAP)
  * model       (M1)-(M3) in world-frame vector form: state (r, v, b, w, m), J_t(m) = eps m L(m)
  * program     (P) exactly as printed: Bezier tuples built from end-point values and slopes, rows (BC1)-(BC5),
                (R1)-(R7), objective (h/4) sum sigma
"""
import numpy as np
import cvxpy as cp
from scipy.interpolate import BSpline
from scipy.integrate import solve_ivp
from scipy.optimize import minimize_scalar

G = 9.80665
E3 = np.array([0.0, 0.0, 1.0])
DEG = 5


# ------------------------------------------------------------------------------------------------ spline
class Spline:
    def __init__(self, S, tf):
        self.S, self.tf, self.h = S, float(tf), tf / S
        self.n = S + DEG
        self.knots = np.r_[np.zeros(DEG), np.linspace(0, tf, S + 1), np.full(DEG, tf)]
        base = BSpline(self.knots, np.eye(self.n), DEG)
        self.der = [base] + [base.derivative(d) for d in range(1, DEG + 1)]
        self.ts = np.linspace(0, tf, S + 1)

    def D(self, t, d):
        return self.der[d](np.clip(np.atleast_1d(np.asarray(t, float)), 0, self.tf))

    def span_of(self, t):
        return np.clip((np.asarray(t) / self.h).astype(int), 0, self.S - 1)


def bezier_tuples(sp):
    """Linear maps (4S, n) giving the cubic Bezier control points of y'', y''', y'''' on every span.

    For a polynomial p of degree <= 3 on [ta, tb] (h = tb - ta) the cubic control points are
    p(ta), p(ta) + h p'(ta)/3, p(tb) - h p'(tb)/3, p(tb). y''''' is constant on a span, so it is evaluated at the
    midpoint, which avoids the one-sided value at a knot."""
    S, h = sp.S, sp.h
    out = []
    for d in (2, 3, 4):
        M = np.zeros((4 * S, sp.n))
        for s in range(S):
            ta, tb, tm = sp.ts[s], sp.ts[s + 1], 0.5 * (sp.ts[s] + sp.ts[s + 1])
            pa, pb = sp.D(ta, d)[0], sp.D(tb, d)[0]
            if d < 4:
                da, db = sp.D(ta, d + 1)[0], sp.D(tb, d + 1)[0]
            else:
                da = db = sp.D(tm, d + 1)[0]
            M[4 * s:4 * s + 4] = [pa, pa + h * da / 3, pb - h * db / 3, pb]
        out.append(M)
    return out


def bern3(x):
    x = np.asarray(x, float)
    return np.stack([(1 - x)**3, 3 * x * (1 - x)**2, 3 * x**2 * (1 - x), x**3], axis=-1)


# ------------------------------------------------------------------------------------------------ flat map
def jet_axis(u, u1, u2):
    """b, b', b'' of b = u/|u| by Taylor-series arithmetic. u, u1, u2: (K,3). Returns three (K,3) arrays."""
    c0, c1, c2 = u, u1, 0.5 * u2                                  # Taylor coefficients of u(t + s)
    N0 = np.sum(c0 * c0, 1)
    N1 = 2 * np.sum(c0 * c1, 1)
    N2 = 2 * np.sum(c0 * c2, 1) + np.sum(c1 * c1, 1)
    s0 = np.sqrt(N0)
    s1 = N1 / (2 * s0)
    s2 = (N2 - s1 * s1) / (2 * s0)
    r0 = 1 / s0
    r1 = -s1 * r0 / s0
    r2 = -(s1 * r1 + s2 * r0) / s0
    b0 = c0 * r0[:, None]
    b1 = c0 * r1[:, None] + c1 * r0[:, None]
    b2 = c0 * r2[:, None] + c1 * r1[:, None] + c2 * r0[:, None]
    return b0, b1, 2 * b2


def flat(u, u1, u2, eps):
    b, bd, bdd = jet_axis(u, u1, u2)
    Pbdd = bdd - np.sum(b * bdd, 1)[:, None] * b
    f = np.linalg.norm(u, axis=1)
    a = f + eps * np.sum(bd * bd, 1)
    l = -eps * Pbdd
    tau = np.sqrt(a * a + np.sum(l * l, 1))
    return dict(f=f, b=b, bd=bd, bdd=bdd, Pbdd=Pbdd, a=a, l=l, tau=tau)


class Traj:
    """Spline coefficients c (n,3) on [0, tf] with everything the flat map gives, and the true mass."""

    def __init__(self, sp, c, eps, m0, alpha):
        self.sp, self.c, self.eps, self.m0, self.alpha = sp, np.asarray(c, float), eps, m0, alpha
        self._mass = None

    def jets(self, t):
        sp, c = self.sp, self.c
        y, y1, y2, y3, y4 = (sp.D(t, d) @ c for d in range(5))
        return y, y1, y2 + G * E3, y3, y4

    def eval(self, t, mass=True):
        t = np.atleast_1d(np.asarray(t, float))
        y, y1, u, u1, u2 = self.jets(t)
        F = flat(u, u1, u2, self.eps)
        F.update(t=t, y=y, y1=y1, u=u, u1=u1, u2=u2, r=y - self.eps * F['b'], v=y1 - self.eps * F['bd'])
        if mass:
            z = self.logmass(t)
            F['z'] = z
            F['m'] = np.exp(z)
            F['T'] = F['m'] * F['tau']
        return F

    def logmass(self, t):
        """ln m(t) from z' = -alpha tau, adaptive integration restarted at every knot."""
        if self._mass is None:
            sols, z = [], np.log(self.m0)
            for ta, tb in zip(self.sp.ts[:-1], self.sp.ts[1:]):
                fn = lambda tt, zz: [-self.alpha * self.eval(np.array([tt]), mass=False)['tau'][0]]
                so = solve_ivp(fn, (ta, tb), [z], method='DOP853', rtol=1e-13, atol=1e-14, dense_output=True)
                sols.append(so.sol)
                z = so.y[0, -1]
            self._mass = sols
        t = np.atleast_1d(t)
        k = self.sp.span_of(t)
        return np.array([self._mass[kk](tt)[0] for kk, tt in zip(k, t)])


# ------------------------------------------------------------------------------------------------ model (M1)-(M3)
def hat(w):
    return np.array([[0, -w[2], w[1]], [w[2], 0, -w[0]], [-w[1], w[0], 0]])


def frame_from_axis(b):
    x = np.cross([0.3, 0.9, 0.1], b)
    x /= np.linalg.norm(x)
    return np.column_stack([x, np.cross(b, x), b])


def integrate_model(tr, Lfun, J_override=None, rtol=1e-12, atol=1e-13, n_out=50, R0=None):
    """Open-loop replay of (M1)-(M3) with BODY-frame thrust commands, as a vehicle would receive them.

    State: r, v, rotation R (9, body->world, b = R e3), world angular velocity w, mass m, and the plan's own body
    frame Rp (9), transported along the flat b with zero roll (Rp' = [b x b'] Rp). The command is
    T_body(t) = Rp(t)^T m(t) (a b + l)(t); the vehicle applies R T_body. J_t = eps m L(m) unless J_override."""
    e0 = tr.eval(np.array([0.0]))
    b0 = e0['b'][0]
    R0 = frame_from_axis(b0) if R0 is None else R0

    def f(t, X):
        r, v, R, w, m, Rp = X[0:3], X[3:6], X[6:15].reshape(3, 3), X[15:18], X[18], X[19:28].reshape(3, 3)
        e = tr.eval(np.array([t]))
        wp = np.cross(e['b'][0], e['bd'][0])
        Tb = Rp.T @ (e['m'][0] * (e['a'][0] * e['b'][0] + e['l'][0]))
        T = R @ Tb
        b = R[:, 2]
        L = Lfun(m)
        J = tr.eps * m * L if J_override is None else J_override
        return np.r_[v, T / m - G * E3, (hat(w) @ R).ravel(), np.cross(-L * b, T) / J, -tr.alpha * np.linalg.norm(Tb),
                     (hat(wp) @ Rp).ravel()]
    X = np.r_[e0['r'][0], e0['v'][0], R0.ravel(), np.cross(b0, e0['bd'][0]), tr.m0, R0.ravel()]
    ts, Xs = [], []
    for ta, tb in zip(tr.sp.ts[:-1], tr.sp.ts[1:]):
        so = solve_ivp(f, (ta, tb), X, method='DOP853', rtol=rtol, atol=atol,
                       t_eval=np.linspace(ta, tb, max(2, n_out // tr.sp.S + 1)))
        ts.append(so.t)
        Xs.append(so.y.T)
        X = so.y[:, -1]
    return np.concatenate(ts), np.concatenate(Xs)


# ------------------------------------------------------------------------------------------------ program (P)
class Problem:
    def __init__(self, r0, v0, b0, bd0, beta0, m0, rT, tf, S=16, eps=1.3497, alpha=1 / (180 * G),
                 T_min=440.0, T_max=920.0, tilt=np.radians(20), gimbal=np.radians(10), m_dry=55.88):
        self.__dict__.update(locals())
        del self.__dict__['self']
        for k in ('r0', 'v0', 'b0', 'bd0', 'beta0', 'rT'):
            setattr(self, k, np.asarray(getattr(self, k), float))


def default_refs(P):
    S = P.S
    return dict(rho=np.zeros(S), kap=np.zeros(S), phi=np.full(S, 7.5), Lb=np.full(S, P.T_min / P.m0))


def z_numbers(P, sp, mode='own'):
    """The free numbers z_min,s < z_max,s and zhat_s of (R7)."""
    ts = sp.ts
    if mode == 'code':      # the choice of solver/gtpl_guidance/fcg.py, for the code-versus-paper comparison
        zmin = np.log(np.maximum(P.m0 - P.alpha * P.T_max * 1.02 * ts[1:], 0.5 * P.m_dry))
        zmax = np.log(P.m0 - P.alpha * P.T_min * 0.98 * ts[1:])
        zhat = np.log(P.m0 - P.alpha * P.m0 * G * ts[:-1])
    else:                   # a different, also legitimate, choice
        zmin = np.log(np.maximum(P.m0 - P.alpha * P.T_max * 1.1 * ts[1:], P.m_dry * 0.9))
        zmax = np.log(P.m0 - P.alpha * P.T_min * 0.9 * ts[1:])
        zhat = np.log(P.m0 - P.alpha * 0.5 * (P.T_min + P.T_max) * ts[:-1])
    return zmin, zmax, zhat


def solve_P(P, refs=None, zmode='own', solver=cp.CLARABEL, fix_c=None):
    refs = refs or default_refs(P)
    S, eps, alpha = P.S, P.eps, P.alpha
    sp = Spline(S, P.tf)
    h = sp.h
    A2, A3, A4 = bezier_tuples(sp)
    c = cp.Variable((sp.n, 3))
    gz = np.tile(G * E3, (4 * S, 1))
    U, U1, U2 = A2 @ c + gz, A3 @ c, A4 @ c
    p = U[:, 2]
    rep = lambda z: np.repeat(np.asarray(z, float), 4)
    rho, kap, phi, Lb = (rep(refs[k]) for k in ('rho', 'kap', 'phi', 'Lb'))
    e1, q, k, g2, sf, sig = (cp.Variable(4 * S) for _ in range(6))
    s, td = np.sin(P.tilt), np.tan(P.gimbal)
    cons = []
    # (R1)-(R6), one row per control tuple
    cons += [cp.norm(U[:, :2], axis=1) <= np.tan(P.tilt) * p]
    cons += [p >= Lb]
    cons += [cp.norm(U1 - cp.multiply(rho[:, None], U), axis=1) <= e1]
    cons += [cp.norm(cp.vstack([2 * e1, q - p]), axis=0) <= q + p]
    Wk = U2 - cp.multiply(2 * rho[:, None], U1) - cp.multiply(kap[:, None], U) - cp.reshape(k, (4 * S, 1), order='C') @ E3[None, :]
    cons += [cp.norm(Wk, axis=1) + s * cp.abs(k) <= g2]
    Gv = g2 + q
    cons += [eps * Gv <= td * (2 * cp.multiply(phi, p) - phi**2)]
    cons += [cp.norm(U, axis=1) <= sf]
    cons += [cp.norm(cp.vstack([sf + eps * cp.multiply(q, 1 / Lb), eps * cp.multiply(Gv, 1 / Lb)]), axis=0) <= sig]
    # (R7)
    z0 = np.log(P.m0)
    y1z = sp.D(sp.ts, 1) @ c[:, 2]
    z_up = z0 - alpha * (y1z[:-1] - y1z[0] + G * sp.ts[:-1])
    z_lo = z0 - alpha * (h / 4) * (np.kron(np.tril(np.ones((S, S))), np.ones((1, 4))) @ sig)
    zmin, zmax, zhat = z_numbers(P, sp, zmode)
    slope = (np.exp(-zmax) - np.exp(-zmin)) / (zmax - zmin)
    chord = np.exp(-zmin) + cp.multiply(slope, z_lo - zmin)
    tang = cp.multiply(np.exp(-zhat), 1 - (z_up - zhat))
    R = np.kron(np.eye(S), np.ones((4, 1)))
    cons += [z_lo >= zmin, z_lo <= zmax, z_lo[S - 1] >= np.log(P.m_dry)]
    cons += [p >= P.T_min * (R @ chord), sig <= P.T_max * (R @ tang)]
    # (BC1)-(BC5)
    y = lambda tt, d: sp.D(tt, d)[0] @ c
    u0, u10, u20 = y(0, 2) + G * E3, y(0, 3), y(0, 4)
    f0, f0p = P.b0 @ u0, P.b0 @ u10
    cons += [y(0, 0) == P.r0 + eps * P.b0, y(0, 1) == P.v0 + eps * P.bd0,
             u0 == f0 * P.b0,
             u10 - f0p * P.b0 == f0 * P.bd0,
             u20 - (P.b0 @ u20) * P.b0 == f0 * P.beta0 + 2 * f0p * P.bd0]
    tf = P.tf
    cons += [y(tf, 0) == P.rT + eps * E3, y(tf, 1) == 0, y(tf, 2)[:2] == 0, y(tf, 3)[:2] == 0, y(tf, 4)[:2] == 0]
    if fix_c is not None:                     # evaluate (P) at a given trajectory: only the auxiliaries are free
        cons += [c == fix_c]
    prob = cp.Problem(cp.Minimize((h / 4) * cp.sum(sig)), cons)
    try:
        prob.solve(solver=solver)
    except cp.error.SolverError:
        return None
    if prob.status not in ('optimal', 'optimal_inaccurate'):
        return dict(status=prob.status)
    out = dict(status=prob.status, obj=prob.value, sp=sp, c=c.value, refs=refs, zmin=zmin, zmax=zmax, zhat=zhat,
               A=(A2, A3, A4))
    for nm, v in (('e1', e1), ('q', q), ('k', k), ('g2', g2), ('sf', sf), ('sig', sig)):
        out[nm] = v.value
    out['z_up'] = z_up.value
    out['z_lo'] = z_lo.value
    out['viol'] = max(float(np.max(cc.violation())) for cc in cons)
    return out


# ------------------------------------------------------------------------------------------------ audit
def margins(P, sol, t):
    """Every inequality of Lemmas 4-6 and Theorem F at times t (positive = satisfied). Returns dict of arrays."""
    sp, eps = sol['sp'], P.eps
    tr = Traj(sp, sol['c'], eps, P.m0, P.alpha) if 'traj' not in sol else sol['traj']
    sol['traj'] = tr
    e = tr.eval(t)
    sidx = sp.span_of(t)
    x = (t - sp.ts[sidx]) / sp.h
    B = bern3(x)                                                   # (K,4)
    aux = {nm: np.sum(B * sol[nm].reshape(sp.S, 4)[sidx], 1) for nm in ('e1', 'q', 'k', 'g2', 'sf', 'sig')}
    rf = {nm: np.asarray(sol['refs'][nm])[sidx] for nm in ('rho', 'kap', 'phi', 'Lb')}
    u, u1, u2 = e['u'], e['u1'], e['u2']
    p, f = u[:, 2], e['f']
    s, td = np.sin(P.tilt), np.tan(P.gimbal)
    xv = u1 - rf['rho'][:, None] * u
    W = u2 - 2 * rf['rho'][:, None] * u1 - rf['kap'][:, None] * u - aux['k'][:, None] * E3
    Gt = aux['g2'] + aux['q']
    w2 = np.sum(e['bd']**2, 1)
    nPb = np.linalg.norm(e['Pbdd'], axis=1)
    zmin, zmax, zhat = sol['zmin'], sol['zmax'], sol['zhat']
    zl, zu = sol['z_lo'][sidx], sol['z_up'][sidx]
    chord = np.exp(-zmin[sidx]) + (np.exp(-zmax[sidx]) - np.exp(-zmin[sidx])) / (zmax[sidx] - zmin[sidx]) * (zl - zmin[sidx])
    tang = np.exp(-zhat[sidx]) * (1 - (zu - zhat[sidx]))
    out = dict(
        # rows (R1)-(R7) at the instant, with the interpolated auxiliaries (Lemma 5)
        R1=np.tan(P.tilt) * p - np.linalg.norm(u[:, :2], axis=1),
        R2=p - rf['Lb'],
        R3a=aux['e1'] - np.linalg.norm(xv, axis=1),
        R3b=aux['q'] * p - aux['e1']**2,
        R4=aux['g2'] - np.linalg.norm(W, axis=1) - s * np.abs(aux['k']),
        R5=td * (2 * rf['phi'] * p - rf['phi']**2) - eps * Gt,
        R6=aux['sig'] - np.hypot(np.linalg.norm(u, axis=1) + eps * aux['q'] / rf['Lb'], eps * Gt / rf['Lb']),
        R7lo=p - P.T_min * chord,
        R7hi=P.T_max * tang - aux['sig'],
        # Lemma 4 at the instant
        B2=aux['q'] - f * w2,
        B3=Gt - f * nPb,
        B4lo=e['tau'] - p,
        B4hi=aux['sig'] - e['tau'],
        # Lemma 6
        zlo=e['z'] - zl,
        zhi=zu - e['z'],
        # Theorem F, conclusion 3 (in physical units: N, tangent, rad)
        Tmin=e['T'] - P.T_min,
        Tmax=P.T_max - e['T'],
        gimbal=td - np.linalg.norm(e['l'], axis=1) / e['a'],
        tilt=P.tilt - np.arccos(np.clip(e['b'][:, 2], -1, 1)),
    )
    return out


def worst_margins(P, sol, per_span=200, refine=True):
    """Minimum of every margin over [0, tf]: dense grid, then bounded scalar refinement around each span's minimum."""
    sp = sol['sp']
    t = np.unique(np.r_[np.linspace(0, P.tf, sp.S * per_span + 1), sp.ts])
    M = margins(P, sol, t)
    worst = {}
    for key, vals in M.items():
        i = int(np.argmin(vals))
        best_v, best_t = float(vals[i]), float(t[i])
        if refine:
            for s in range(sp.S):
                sel = (t >= sp.ts[s]) & (t <= sp.ts[s + 1])
                j = np.flatnonzero(sel)[np.argmin(vals[sel])]
                lo, hi = t[max(j - 1, 0)], t[min(j + 1, len(t) - 1)]
                lo, hi = max(lo, sp.ts[s]), min(hi, sp.ts[s + 1])
                if hi <= lo:
                    continue
                r = minimize_scalar(lambda tt: margins(P, sol, np.array([tt]))[key][0], bounds=(lo, hi),
                                    method='bounded', options=dict(xatol=1e-10))
                if r.fun < best_v:
                    best_v, best_t = float(r.fun), float(r.x)
        worst[key] = (best_v, best_t)
    return worst


def boundary_residuals(P, sol):
    tr = sol['traj'] if 'traj' in sol else Traj(sol['sp'], sol['c'], P.eps, P.m0, P.alpha)
    e0, e1 = tr.eval(np.array([0.0]), mass=False), tr.eval(np.array([P.tf]), mass=False)
    m0 = P.m0
    return dict(
        r0=np.linalg.norm(e0['r'][0] - P.r0), v0=np.linalg.norm(e0['v'][0] - P.v0),
        b0=np.linalg.norm(e0['b'][0] - P.b0), bd0=np.linalg.norm(e0['bd'][0] - P.bd0),
        Tlat0=np.linalg.norm(m0 * e0['l'][0] + m0 * P.eps * P.beta0) / m0,
        rT=np.linalg.norm(e1['r'][0] - P.rT), vT=np.linalg.norm(e1['v'][0]),
        bT=np.linalg.norm(e1['b'][0] - E3), bdT=np.linalg.norm(e1['bd'][0]), lT=np.linalg.norm(e1['l'][0]))
