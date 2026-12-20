"""
Synthetic Visual Measurement Pipeline for the Cooperative Navigation Simulator.

Computes 3D camera frustum visibility, inter-agent line-of-sight occlusion, and
realistic bearing/range noise for:
  - Smartphones (P1..P6) observing R1 and R2
  - Drones R1 and R2 (Raspberry Pi Camera Module 3 Wide, 120 deg diagonal FOV) observing R3
"""

from __future__ import annotations

from dataclasses import dataclass
import math
from typing import Any, Dict, List, Optional, Tuple
import numpy as np

from coop_sim_nodes.core.math_utils import (
    is_segment_occluded_by_sphere,
    perturb_unit_bearing,
    transform_world_to_camera_optical,
)
from coop_sim_nodes.core.yaml_loader import load_yaml_file


@dataclass
class AgentPose6DoF:
    agent_id: str
    pos_w: np.ndarray       # shape (3,), [x, y, z] in world ENU frame
    rot_w_b: np.ndarray     # shape (3, 3), rotation matrix from body FLU to world ENU


@dataclass
class CameraSpec:
    horizontal_fov_rad: float
    vertical_fov_rad: float
    min_range_m: float
    max_range_m: float
    mount_xyz_m: np.ndarray
    mount_rpy_rad: Tuple[float, float, float]
    bearing_base_noise_rad: float
    bearing_dist_scale_rad_per_m: float
    range_from_apparent_size: bool
    range_base_noise_m: float
    range_dist_scale_m_per_m: float


@dataclass
class SyntheticVisualDetection:
    timestamp_s: float
    observer_id: str
    target_id: str
    bearing_camera_frame: np.ndarray     # shape (3,), unit vector in RDF optical frame
    uv_normalized: Tuple[float, float]   # (bx/bz, by/bz)
    has_range: bool
    range_m: float
    bearing_cov_3x3: np.ndarray          # shape (3, 3)
    range_var: float
    mount_xyz_m: np.ndarray
    mount_rpy_rad: Tuple[float, float, float]
    observer_pos_w: np.ndarray
    observer_rot_w_b: np.ndarray


class SyntheticVisionPipeline:
    """
    Evaluates camera frustum visibility, line-of-sight occlusion, and measurement noise
    for all active observer->target links.
    """

    def __init__(self, hardware_specs: Dict[str, Any], seed: int = 42) -> None:
        self._rng = np.random.default_rng(seed)

        drone_hw = hardware_specs.get("drone_hardware", {})
        self.drone_collision_radius_m = float(
            drone_hw.get("frame", {}).get("collision_radius_m", 0.30)
        )

        # Drone onboard camera (Raspberry Pi Camera Module 3 Wide)
        d_cam = drone_hw.get("onboard_camera", {})
        d_rpy_deg = d_cam.get("mount_rpy_deg", [0.0, 5.0, 0.0])
        self.drone_cam_spec = CameraSpec(
            horizontal_fov_rad=math.radians(float(d_cam.get("horizontal_fov_deg", 102.0))),
            vertical_fov_rad=math.radians(float(d_cam.get("vertical_fov_deg", 67.0))),
            min_range_m=float(d_cam.get("min_range_m", 0.40)),
            max_range_m=float(d_cam.get("max_range_m", 25.0)),
            mount_xyz_m=np.asarray(d_cam.get("mount_xyz_m", [0.10, 0.0, -0.02]), dtype=np.float64),
            mount_rpy_rad=(
                math.radians(float(d_rpy_deg[0])),
                math.radians(float(d_rpy_deg[1])),
                math.radians(float(d_rpy_deg[2])),
            ),
            bearing_base_noise_rad=float(d_cam.get("bearing_base_noise_rad", 0.0035)),
            bearing_dist_scale_rad_per_m=float(d_cam.get("bearing_dist_scale_rad_per_m", 0.0004)),
            range_from_apparent_size=bool(d_cam.get("range_from_apparent_size", True)),
            range_base_noise_m=float(d_cam.get("range_base_noise_m", 0.08)),
            range_dist_scale_m_per_m=float(d_cam.get("range_dist_scale_m_per_m", 0.025)),
        )

        # Smartphone ground camera
        phone_hw = hardware_specs.get("smartphone_ground_agent", {})
        p_cam = phone_hw.get("camera", {})
        pitch_up_deg = float(p_cam.get("default_pitch_up_deg", 40.0))
        # In FLU body frame (+X forward, +Y left, +Z up), pitching the nose UP is a negative rotation around +Y
        self.phone_cam_spec = CameraSpec(
            horizontal_fov_rad=math.radians(float(p_cam.get("horizontal_fov_deg", 78.0))),
            vertical_fov_rad=math.radians(float(p_cam.get("vertical_fov_deg", 60.0))),
            min_range_m=float(p_cam.get("min_range_m", 0.50)),
            max_range_m=float(p_cam.get("max_range_m", 30.0)),
            mount_xyz_m=np.asarray(p_cam.get("mount_xyz_m", [0.0, 0.0, 0.25]), dtype=np.float64),
            mount_rpy_rad=(0.0, -math.radians(pitch_up_deg), 0.0),
            bearing_base_noise_rad=float(p_cam.get("bearing_base_noise_rad", 0.0030)),
            bearing_dist_scale_rad_per_m=float(p_cam.get("bearing_dist_scale_rad_per_m", 0.00035)),
            range_from_apparent_size=bool(p_cam.get("range_from_apparent_size", True)),
            range_base_noise_m=float(p_cam.get("range_base_noise_m", 0.06)),
            range_dist_scale_m_per_m=float(p_cam.get("range_dist_scale_m_per_m", 0.020)),
        )

    @classmethod
    def from_yaml_file(cls, path: str, seed: int = 42) -> "SyntheticVisionPipeline":
        specs = load_yaml_file(path)
        return cls(specs, seed=seed)

    def get_camera_spec(self, observer_id: str) -> CameraSpec:
        if observer_id.lower().startswith("p"):
            return self.phone_cam_spec
        return self.drone_cam_spec

    def check_and_generate_detection(
        self,
        timestamp_s: float,
        observer: AgentPose6DoF,
        target: AgentPose6DoF,
        all_agents: Dict[str, AgentPose6DoF],
        add_noise: bool = True,
    ) -> Optional[SyntheticVisualDetection]:
        """
        Check if `target` is inside `observer`'s camera frustum and unoccluded by other agents.
        If visible, return a `SyntheticVisualDetection` with realistic noise and covariance.
        """
        spec = self.get_camera_spec(observer.agent_id)

        p_opt, cam_pos_w, _ = transform_world_to_camera_optical(
            target_pos_w=target.pos_w,
            observer_pos_w=observer.pos_w,
            observer_rot_w_b=observer.rot_w_b,
            mount_xyz_b=spec.mount_xyz_m,
            mount_rpy_rad=spec.mount_rpy_rad,
        )

        xc, yc, zc = float(p_opt[0]), float(p_opt[1]), float(p_opt[2])

        # 1. Target must be in front of camera (+Z optical axis) and within range bounds
        true_range = float(np.linalg.norm(p_opt))
        if zc <= 0.05 or true_range < spec.min_range_m or true_range > spec.max_range_m:
            return None

        # 2. Check horizontal and vertical FOV frustum angles
        horiz_angle = abs(math.atan2(xc, zc))
        vert_angle = abs(math.atan2(yc, zc))
        if (
            horiz_angle > 0.5 * spec.horizontal_fov_rad
            or vert_angle > 0.5 * spec.vertical_fov_rad
        ):
            return None

        # 3. Line-of-Sight occlusion check against any third agent in the scene
        for other_id, other_pose in all_agents.items():
            if other_id in (observer.agent_id, target.agent_id):
                continue
            if is_segment_occluded_by_sphere(
                p_start=cam_pos_w,
                p_end=target.pos_w,
                sphere_center=other_pose.pos_w,
                sphere_radius=self.drone_collision_radius_m,
            ):
                return None

        # 4. Compute bearing & optional range with distance-dependent sensor noise
        true_unit_bearing = p_opt / true_range
        sigma_bearing = spec.bearing_base_noise_rad + spec.bearing_dist_scale_rad_per_m * true_range
        sigma_range = spec.range_base_noise_m + spec.range_dist_scale_m_per_m * true_range

        if add_noise:
            noisy_bearing, bearing_cov = perturb_unit_bearing(
                true_unit_bearing, sigma_bearing, self._rng
            )
            noisy_range = max(0.05, true_range + float(self._rng.normal(0.0, sigma_range)))
        else:
            noisy_bearing = true_unit_bearing
            bearing_cov = (sigma_bearing ** 2) * np.eye(3, dtype=np.float64)
            noisy_range = true_range

        bz = max(1e-6, float(noisy_bearing[2]))
        uv_norm = (float(noisy_bearing[0]) / bz, float(noisy_bearing[1]) / bz)

        return SyntheticVisualDetection(
            timestamp_s=timestamp_s,
            observer_id=observer.agent_id,
            target_id=target.agent_id,
            bearing_camera_frame=noisy_bearing,
            uv_normalized=uv_norm,
            has_range=spec.range_from_apparent_size,
            range_m=noisy_range if spec.range_from_apparent_size else 0.0,
            bearing_cov_3x3=bearing_cov,
            range_var=(sigma_range ** 2) if spec.range_from_apparent_size else 0.0,
            mount_xyz_m=spec.mount_xyz_m,
            mount_rpy_rad=spec.mount_rpy_rad,
            observer_pos_w=observer.pos_w.copy(),
            observer_rot_w_b=observer.rot_w_b.copy(),
        )
