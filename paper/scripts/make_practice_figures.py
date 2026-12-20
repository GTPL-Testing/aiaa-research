"""Figures for Sec. 'Implications for guidance' of the comprehensive paper.

Reads solver/results/*.json and writes paper/figures/openloop_fuel.png and paper/figures/mc_flat_touchdown.png.
Usage (from the repository root): python paper/scripts/make_practice_figures.py
"""
import json
import os

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.join(HERE, '..', '..', 'solver', 'results')
OUT = os.path.join(HERE, '..', 'figures')
INK, INK2, MUTED, GRID, AXIS, SURF = '#0b0b0b', '#52514e', '#898781', '#e1e0d9', '#c3c2b7', '#fcfcfb'
SCVX, IPOPT, COP = '#2a78d6', '#eda100', '#1baf7a'


def style(ax):
    ax.set_facecolor(SURF)
    ax.grid(True, which='major', color=GRID, lw=0.8, zorder=0)
    ax.tick_params(colors=MUTED, labelsize=9, length=0)
    for s in ('top', 'right', 'left'):
        ax.spines[s].set_visible(False)
    ax.spines['bottom'].set_color(AXIS)


def load(name):
    return json.load(open(os.path.join(RES, name)))


def openloop():
    """Fuel above the 3-DOF lower bound, per in-air scenario, at the reference final time + 0.5 s."""
    scvx, flat = load('openloop_scvx.json'), load('openloop_flat.json')
    names, rows = [], []
    for a, b in zip(scvx, flat):
        x = b['tfB+0.5']
        lb = x['LB']['fuel']
        names.append(a['name'].split()[0])
        rows.append([100 * (x['S']['fuel'] - lb) / lb, 100 * (a['tfB+0.5']['D'] - lb) / lb, 100 * (x['F']['fuel'] - lb) / lb])
    rows = np.array(rows)
    fig, ax = plt.subplots(figsize=(7.5, 3.0), facecolor=SURF)
    style(ax)
    xs = np.arange(len(names))
    w = 0.26
    for j, (lab, col) in enumerate((('SCvx', SCVX), ('IPOPT, best of multistart', IPOPT), ('CoP-SOCP (one SOCP)', COP))):
        ax.bar(xs + (j - 1) * w, rows[:, j], w * 0.9, color=col, label=lab, zorder=3)
    ax.set_xticks(xs, names)
    ax.set_ylabel('fuel above 3-DOF lower bound [%]', color=INK2, fontsize=9.5)
    ax.legend(ncol=3, frameon=False, loc='upper left', bbox_to_anchor=(0, 1.16), fontsize=8.5, labelcolor=INK2)
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, 'openloop_fuel.png'), dpi=170, facecolor=SURF)


def touchdown():
    """Closed-loop touchdowns with each plan applied after its solver time."""
    series = (('Slat', 'SCvx', SCVX, 'o'), ('F10plainown', 'CoP-SOCP, 10 Hz', COP, '^'))
    fig, axes = plt.subplots(1, 2, figsize=(10.5, 4.4), sharey=True, facecolor=SURF)
    for ax, (scen, title) in zip(axes, (('inair', 'In-air descents (40 cases)'), ('hop', 'Pad hops (30 cases)'))):
        d = load(f'mc_{scen}_flat.json')
        style(ax)
        for key, name, col, mk in series:
            rr = [r for r in d if r['method'] == key and 'failed' not in r]
            x = np.maximum([100 * r['pos_err'] for r in rr], 0.02)
            y = [r['speed'] for r in rr]
            ax.scatter(x, y, s=34, marker=mk, color=col, edgecolor=SURF, linewidth=0.8, zorder=3,
                       label=f'{name}: median {np.median(x):.1f} cm, {np.median(y):.2f} m/s')
            ax.plot([np.median(x)] * 2, [0, 1.0], color=col, lw=1.2, alpha=0.55, zorder=2)
        ax.axhline(1.0, color=AXIS, lw=1, ls=(0, (4, 3)), zorder=1)
        ax.text(55, 1.03, 'success limit 1 m/s', fontsize=8, color=MUTED, va='bottom', ha='right')
        ax.legend(loc='upper left', frameon=False, fontsize=8.5, labelcolor=INK2, handletextpad=0.3, borderaxespad=0.2)
        ax.set_xscale('log')
        ax.set_xlim(0.018, 60)
        ax.set_ylim(0, 2.0)
        ax.set_xticks([0.1, 1, 10])
        ax.set_xticklabels(['0.1', '1', '10'])
        ax.set_xlabel('lateral error at touchdown [cm]', color=INK2, fontsize=9.5)
        ax.set_title(title, color=INK, fontsize=10.5, loc='left', pad=8)
    axes[0].set_ylabel('touchdown speed [m/s]', color=INK2, fontsize=9.5)
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, 'mc_flat_touchdown.png'), dpi=170, facecolor=SURF)


if __name__ == '__main__':
    openloop()
    touchdown()
