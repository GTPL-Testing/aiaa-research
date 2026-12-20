"""
Evaluation Metrics Engine for Cooperative Navigation Experiments.

Computes all research metrics required by the experimental procedure:
  1. Localization Accuracy:
     - Instantaneous 3D error ||p_true(t) - p_est(t)||_2
     - 3D RMSE, Mean Error, Standard Deviation
     - Separate Horizontal (XY) RMSE and Vertical (Z) RMSE (to measure Z-axis dilution)
  2. Navigation & Landing Accuracy:
     - Final distance from target landing pad ||p_true(t_end) - p_target||_2
     - Binary landing success (whether final position is within landing pad radius)
  3. Estimator Uncertainty & Consistency:
     - Mean trace of 3x3 position covariance Tr(Sigma_pp)
     - 3-sigma envelope consistency percentage
     - Average Normalized Estimation Error Squared (ANEES) to detect data incest / overconfidence
  4. Recovery Time:
     - Time [s] required for localization error to drop back below threshold `error_threshold_m`
       after a camera link restoration or intermittent GNSS pulse.
"""

from __future__ import annotations

from dataclasses import asdict, dataclass
from typing import Any, Dict, List, Optional, Tuple
import numpy as np


@dataclass
class TimeStepSample:
    timestamp_s: float
    true_xyz_m: np.ndarray          # shape (3,)
    est_xyz_m: np.ndarray           # shape (3,)
    pos_cov_3x3: np.ndarray         # shape (3, 3)


@dataclass
class AgentEvaluationMetrics:
    agent_id: str
    num_samples: int
    rmse_3d_m: float
    rmse_xy_m: float
    rmse_z_m: float
    mean_error_3d_m: float
    std_error_3d_m: float
    max_error_3d_m: float
    mean_cov_trace_m2: float
    mean_nees_3d: float
    within_3sigma_ratio: float
    final_distance_to_target_m: float
    landed_within_pad: bool
    recovery_times_s: List[float]
    mean_recovery_time_s: Optional[float]

    def to_dict(self) -> Dict[str, Any]:
        return asdict(self)


def compute_agent_metrics(
    agent_id: str,
    samples: List[TimeStepSample],
    target_landing_xyz: np.ndarray,
    landing_pad_radius_m: float = 0.35,
    sensor_restoration_times_s: Optional[List[float]] = None,
    recovery_error_threshold_m: float = 0.35,
) -> AgentEvaluationMetrics:
    """
    Compute full localization, navigation, uncertainty, and recovery metrics for one drone.
    """
    if not samples:
        return AgentEvaluationMetrics(
            agent_id=agent_id,
            num_samples=0,
            rmse_3d_m=float("nan"),
            rmse_xy_m=float("nan"),
            rmse_z_m=float("nan"),
            mean_error_3d_m=float("nan"),
            std_error_3d_m=float("nan"),
            max_error_3d_m=float("nan"),
            mean_cov_trace_m2=float("nan"),
            mean_nees_3d=float("nan"),
            within_3sigma_ratio=float("nan"),
            final_distance_to_target_m=float("nan"),
            landed_within_pad=False,
            recovery_times_s=[],
            mean_recovery_time_s=None,
        )

    samples_sorted = sorted(samples, key=lambda s: s.timestamp_s)
    errs_vec = np.array([s.est_xyz_m - s.true_xyz_m for s in samples_sorted], dtype=np.float64)
    errs_3d = np.linalg.norm(errs_vec, axis=1)
    errs_xy = np.linalg.norm(errs_vec[:, :2], axis=1)
    errs_z = np.abs(errs_vec[:, 2])

    rmse_3d = float(np.sqrt(np.mean(errs_3d ** 2)))
    rmse_xy = float(np.sqrt(np.mean(errs_xy ** 2)))
    rmse_z = float(np.sqrt(np.mean(errs_z ** 2)))
    mean_err = float(np.mean(errs_3d))
    std_err = float(np.std(errs_3d))
    max_err = float(np.max(errs_3d))

    # Covariance trace, NEES, and 3-sigma consistency
    traces: List[float] = []
    nees_list: List[float] = []
    in_3sigma_count = 0

    for idx, s in enumerate(samples_sorted):
        cov = np.asarray(s.pos_cov_3x3, dtype=np.float64).reshape(3, 3)
        traces.append(float(np.trace(cov)))
        e = errs_vec[idx]
        # Regularize covariance slightly if singular
        cov_reg = cov + 1e-9 * np.eye(3)
        try:
            inv_cov = np.linalg.inv(cov_reg)
            nees = float(e.T @ inv_cov @ e)
        except np.linalg.LinAlgError:
            nees = float("nan")
        if not np.isnan(nees):
            nees_list.append(nees)

        # Check component-wise 3-sigma bound
        diag_std = np.sqrt(np.maximum(1e-12, np.diag(cov)))
        if np.all(np.abs(e) <= 3.0 * diag_std):
            in_3sigma_count += 1

    mean_trace = float(np.mean(traces)) if traces else float("nan")
    mean_nees = float(np.mean(nees_list)) if nees_list else float("nan")
    within_3sigma = float(in_3sigma_count) / float(len(samples_sorted))

    # Final landing navigation accuracy (horizontal + 3D distance to target pad at final timestamp)
    final_true_xyz = samples_sorted[-1].true_xyz_m
    target_xyz = np.asarray(target_landing_xyz, dtype=np.float64)
    final_horiz_dist = float(np.linalg.norm(final_true_xyz[:2] - target_xyz[:2]))
    landed_ok = bool(
        final_horiz_dist <= landing_pad_radius_m and abs(final_true_xyz[2] - target_xyz[2]) <= 0.30
    )

    # Sensor / GNSS restoration recovery times
    recovery_times: List[float] = []
    if sensor_restoration_times_s:
        times = np.array([s.timestamp_s for s in samples_sorted], dtype=np.float64)
        for t_restore in sensor_restoration_times_s:
            post_mask = np.where(times >= t_restore)[0]
            if len(post_mask) == 0:
                continue
            recovered_idx = None
            for i in post_mask:
                if errs_3d[i] <= recovery_error_threshold_m:
                    recovered_idx = i
                    break
            if recovered_idx is not None:
                recovery_times.append(float(times[recovered_idx] - t_restore))

    mean_recovery = float(np.mean(recovery_times)) if recovery_times else None

    return AgentEvaluationMetrics(
        agent_id=agent_id,
        num_samples=len(samples_sorted),
        rmse_3d_m=rmse_3d,
        rmse_xy_m=rmse_xy,
        rmse_z_m=rmse_z,
        mean_error_3d_m=mean_err,
        std_error_3d_m=std_err,
        max_error_3d_m=max_err,
        mean_cov_trace_m2=mean_trace,
        mean_nees_3d=mean_nees,
        within_3sigma_ratio=within_3sigma,
        final_distance_to_target_m=final_horiz_dist,
        landed_within_pad=landed_ok,
        recovery_times_s=recovery_times,
        mean_recovery_time_s=mean_recovery,
    )
