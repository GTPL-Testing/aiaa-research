"""
3D geometry, frame transformation, frustum projection, and line-of-sight occlusion utilities
for the Cooperative Navigation Gazebo Simulator.
"""

from __future__ import annotations

import math
from typing import Tuple
import numpy as np


def rpy_to_matrix(roll: float, pitch: float, yaw: float) -> np.ndarray:
    """Convert Euler angles (roll, pitch, yaw in radians, extrinsic XYZ / intrinsic ZYX) to 3x3 R."""
    cr, sr = math.cos(roll), math.sin(roll)
    cp, sp = math.cos(pitch), math.sin(pitch)
    cy, sy = math.cos(yaw), math.sin(yaw)

    return np.array(
        [
            [cy * cp, cy * sp * sr - sy * cr, cy * sp * cr + sy * sr],
            [sy * cp, sy * sp * sr + cy * cr, sy * sp * cr - cy * sr],
            [-sp, cp * sr, cp * cr],
        ],
        dtype=np.float64,
    )


def quat_to_matrix(qx: float, qy: float, qz: float, qw: float) -> np.ndarray:
    """Convert quaternion (x, y, z, w) to 3x3 rotation matrix."""
    norm = math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw)
    if norm < 1e-12:
        return np.eye(3, dtype=np.float64)
    x, y, z, w = qx / norm, qy / norm, qz / norm, qw / norm

    return np.array(
        [
            [1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y - z * w), 2.0 * (x * z + y * w)],
            [2.0 * (x * y + z * w), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z - x * w)],
            [2.0 * (x * z - y * w), 2.0 * (y * z + x * w), 1.0 - 2.0 * (x * x + y * y)],
        ],
        dtype=np.float64,
    )


def yaw_to_quat(yaw: float) -> Tuple[float, float, float, float]:
    """Convert planar yaw angle [rad] to quaternion (qx, qy, qz, qw)."""
    half = 0.5 * yaw
    return (0.0, 0.0, math.sin(half), math.cos(half))


def wrap_angle_pi(angle_rad: float) -> float:
    """Wrap angle in radians to [-pi, pi]."""
    return (angle_rad + math.pi) % (2.0 * math.pi) - math.pi


def body_to_optical_rotation() -> np.ndarray:
    """
    Standard transform from FLU camera body link (+X forward, +Y left, +Z up)
    to RDF camera optical frame (+Z forward along optical axis, +X right, +Y down).
    p_optical = R_opt_from_flu @ p_flu
    """
    return np.array(
        [
            [0.0, -1.0, 0.0],
            [0.0, 0.0, -1.0],
            [1.0, 0.0, 0.0],
        ],
        dtype=np.float64,
    )


def transform_world_to_camera_optical(
    target_pos_w: np.ndarray,
    observer_pos_w: np.ndarray,
    observer_rot_w_b: np.ndarray,
    mount_xyz_b: np.ndarray,
    mount_rpy_rad: Tuple[float, float, float],
) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """
    Transform a 3D target point in world coordinates into the observer's camera optical frame
    (+Z forward, +X right, +Y down).

    Returns:
      - p_optical: 3D position [xc, yc, zc] of target in camera optical frame
      - cam_pos_w: 3D position of camera optical center in world frame
      - r_w_opt: 3x3 rotation matrix from camera optical frame to world frame
    """
    r_b_mount = rpy_to_matrix(*mount_rpy_rad)
    # R_opt_from_mount maps FLU mount vector to RDF optical vector, so R_mount_from_opt = R_opt_from_mount.T
    r_opt_from_flu = body_to_optical_rotation()
    r_b_opt = r_b_mount @ r_opt_from_flu.T

    cam_pos_w = observer_pos_w + observer_rot_w_b @ mount_xyz_b
    r_w_opt = observer_rot_w_b @ r_b_opt

    rel_w = target_pos_w - cam_pos_w
    p_optical = r_w_opt.T @ rel_w
    return p_optical, cam_pos_w, r_w_opt


def is_segment_occluded_by_sphere(
    p_start: np.ndarray,
    p_end: np.ndarray,
    sphere_center: np.ndarray,
    sphere_radius: float,
) -> bool:
    """
    Return True if the line segment from p_start to p_end intersects a sphere of radius
    sphere_radius centered at sphere_center.
    """
    seg = p_end - p_start
    seg_len_sq = float(np.dot(seg, seg))
    if seg_len_sq < 1e-12:
        return False

    t = float(np.dot(sphere_center - p_start, seg)) / seg_len_sq
    if t <= 0.02 or t >= 0.98:
        # Ignore endpoints very close to observer or target
        return False

    closest = p_start + t * seg
    dist_sq = float(np.dot(sphere_center - closest, sphere_center - closest))
    return dist_sq < (sphere_radius * sphere_radius)


def perturb_unit_bearing(
    true_unit_bearing: np.ndarray,
    sigma_rad: float,
    rng: np.random.Generator,
) -> Tuple[np.ndarray, np.ndarray]:
    """
    Perturb a 3D unit bearing vector on S^2 with isotropic tangent-plane Gaussian angular noise
    of standard deviation sigma_rad, and return (noisy_unit_bearing, cov_3x3).
    """
    b = true_unit_bearing / np.linalg.norm(true_unit_bearing)

    # Construct orthonormal tangent basis (e1, e2) perpendicular to b
    ref = np.array([1.0, 0.0, 0.0]) if abs(b[0]) < 0.9 else np.array([0.0, 1.0, 0.0])
    e1 = np.cross(b, ref)
    e1 /= np.linalg.norm(e1)
    e2 = np.cross(b, e1)

    d_theta1 = rng.normal(0.0, sigma_rad)
    d_theta2 = rng.normal(0.0, sigma_rad)

    perturbed = b + d_theta1 * e1 + d_theta2 * e2
    perturbed /= np.linalg.norm(perturbed)

    # First-order 3x3 covariance on tangent plane + small regularization along b for positive-definiteness
    var = sigma_rad * sigma_rad
    cov_3x3 = var * (np.outer(e1, e1) + np.outer(e2, e2)) + (0.01 * var) * np.outer(b, b)
    return perturbed, cov_3x3
