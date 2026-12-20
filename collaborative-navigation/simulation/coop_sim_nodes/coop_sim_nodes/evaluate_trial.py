"""
CLI & Post-Processing Evaluator (`evaluate_trial.py`)

Reads a recorded trial CSV + metadata JSON from `ground_truth_logger.py`, computes all
experimental metrics (3D/XY/Z RMSE, final landing distance & landing success, covariance
trace, NEES consistency, and sensor recovery time), prints a formatted summary table,
and writes `<trial>_metrics.json`.
"""

from __future__ import annotations

import argparse
import csv
import json
import os
from typing import Dict, List
import numpy as np

from coop_sim_nodes.core.metrics_evaluator import TimeStepSample, compute_agent_metrics


def evaluate_csv_trial(csv_path: str, meta_path: str = "") -> Dict[str, dict]:
    if not meta_path:
        base, _ = os.path.splitext(csv_path)
        candidate = f"{base}_meta.json"
        if os.path.exists(candidate):
            meta_path = candidate

    meta = {}
    if meta_path and os.path.exists(meta_path):
        with open(meta_path, "r", encoding="utf-8") as f:
            meta = json.load(f)

    samples_by_agent: Dict[str, List[TimeStepSample]] = {}
    with open(csv_path, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            aid = row["agent_id"]
            t_s = float(row["timestamp_s"])
            true_xyz = np.array(
                [float(row["true_x"]), float(row["true_y"]), float(row["true_z"])],
                dtype=np.float64,
            )
            est_xyz = np.array(
                [float(row["est_x"]), float(row["est_y"]), float(row["est_z"])],
                dtype=np.float64,
            )
            cov3 = np.array(
                [
                    [float(row["cov_xx"]), float(row["cov_xy"]), float(row["cov_xz"])],
                    [float(row["cov_yx"]), float(row["cov_yy"]), float(row["cov_yz"])],
                    [float(row["cov_zx"]), float(row["cov_zy"]), float(row["cov_zz"])],
                ],
                dtype=np.float64,
            )
            samples_by_agent.setdefault(aid, []).append(
                TimeStepSample(
                    timestamp_s=t_s,
                    true_xyz_m=true_xyz,
                    est_xyz_m=est_xyz,
                    pos_cov_3x3=cov3,
                )
            )

    target_pads = meta.get(
        "target_landing_pads",
        {"r1": [-1.2, 1.8, 0.0], "r2": [-1.2, -1.8, 0.0], "r3": [1.5, 0.0, 0.0]},
    )
    pad_radii = meta.get("landing_pad_radii", {"r1": 0.35, "r2": 0.35, "r3": 0.35})
    restoration_times = meta.get("sensor_restoration_times_s", [])

    results: Dict[str, dict] = {}
    for aid, samples in sorted(samples_by_agent.items()):
        target_xyz = np.asarray(target_pads.get(aid, [0.0, 0.0, 0.0]), dtype=np.float64)
        pad_r = float(pad_radii.get(aid, 0.35))
        m = compute_agent_metrics(
            agent_id=aid,
            samples=samples,
            target_landing_xyz=target_xyz,
            landing_pad_radius_m=pad_r,
            sensor_restoration_times_s=restoration_times,
        )
        results[aid] = m.to_dict()

    out_path = f"{os.path.splitext(csv_path)[0]}_metrics.json"
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(results, f, indent=2)

    return results


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Evaluate Cooperative Navigation simulation trial logs."
    )
    parser.add_argument("csv_path", help="Path to recorded trial CSV file")
    parser.add_argument("--meta", default="", help="Optional path to trial _meta.json file")
    args = parser.parse_args()

    results = evaluate_csv_trial(args.csv_path, args.meta)
    print("\n=== Cooperative Navigation Trial Evaluation Summary ===")
    for aid, m in results.items():
        print(
            f"[{aid.upper()}] 3D RMSE: {m['rmse_3d_m']:.3f} m "
            f"(XY: {m['rmse_xy_m']:.3f} m, Z: {m['rmse_z_m']:.3f} m) | "
            f"Final Landing Dist: {m['final_distance_to_target_m']:.3f} m "
            f"(Landed: {m['landed_within_pad']}) | "
            f"Mean Cov Trace: {m['mean_cov_trace_m2']:.4f} m^2 | "
            f"ANEES: {m['mean_nees_3d']:.2f} | "
            f"3-Sigma Consistency: {100.0 * m['within_3sigma_ratio']:.1f}%"
        )


if __name__ == "__main__":
    main()
