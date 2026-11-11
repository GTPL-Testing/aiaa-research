"""
Mission Script Engine for the Cooperative Navigation Simulator.

Executes declarative Mission Scripts (`config/mission_scripts/*.yaml`):
  - Computes smartphone circular ring formations (n phones at radius r, angle i * 2*pi/n)
    and interpolates dynamic ground repositioning trajectories (`ring_translation_keyframes`)
  - Steps through aerial drone action sequences (`takeoff`, `hover`, `up`, `down`, `left`,
    `right`, `forward`, `backward`, `move_to`, `external_control`, `land`)
"""

from __future__ import annotations

from dataclasses import dataclass
import math
from typing import Any, Dict, List, Optional, Tuple
import numpy as np

from coop_sim_nodes.core.math_utils import wrap_angle_pi
from coop_sim_nodes.core.yaml_loader import load_yaml_file


@dataclass
class PhoneTargetState:
    phone_id: str
    target_xy_m: np.ndarray     # shape (2,), desired ground position [x, y]
    target_yaw_rad: float       # desired heading in world ENU frame
    vel_xy_m_s: np.ndarray      # shape (2,), feedforward planar velocity [vx, vy]
    assigned_drone_id: str


@dataclass
class DroneSetpointState:
    drone_id: str
    flight_phase: str           # "IDLE", "TAKEOFF", "MISSION_SEQUENCE", "EXTERNAL_CONTROL", "LANDING", "LANDED"
    armed: bool
    target_xyz_m: np.ndarray    # shape (3,), desired position [x, y, z] in world ENU
    target_yaw_rad: float
    accepts_external_setpoints: bool


class MissionEngine:
    """
    Parses and evaluates a Mission Script (`config/mission_scripts/*.yaml`) over simulation time.
    """

    def __init__(self, config_dict: Dict[str, Any]) -> None:
        self.config = config_dict
        self.mission_name: str = config_dict.get("mission_name", "unnamed_mission")

        # Phone formation config
        self.phone_cfg: Dict[str, Any] = config_dict.get("phone_formation", {})
        self.num_phones: int = int(self.phone_cfg.get("num_phones", 6))
        self.base_center_xy = np.asarray(
            self.phone_cfg.get("center_xy_m", [0.0, 0.0]), dtype=np.float64
        )
        self.base_radius_m: float = float(self.phone_cfg.get("radius_m", 6.0))
        self.inward_facing: bool = bool(self.phone_cfg.get("inward_facing", True))
        self.camera_pitch_up_deg: float = float(self.phone_cfg.get("camera_pitch_up_deg", 40.0))
        self.ring_keyframes: List[Dict[str, Any]] = self.phone_cfg.get(
            "ring_translation_keyframes", []
        )
        self.phone_assignments: Dict[str, Dict[str, Any]] = self.phone_cfg.get(
            "assignments", {}
        )

        # Precompute compiled drone action timelines
        self.drones_cfg: Dict[str, Dict[str, Any]] = config_dict.get("drones", {})
        self._compiled_timelines: Dict[str, List[Dict[str, Any]]] = {}
        self.target_landing_pads: Dict[str, np.ndarray] = {}
        self.landing_pad_radii: Dict[str, float] = {}

        for drone_id, dcfg in self.drones_cfg.items():
            self._compiled_timelines[drone_id] = self._compile_drone_actions(dcfg)
            self.target_landing_pads[drone_id] = np.asarray(
                dcfg.get("target_landing_xyz", [0.0, 0.0, 0.0]), dtype=np.float64
            )
            self.landing_pad_radii[drone_id] = float(dcfg.get("landing_pad_radius_m", 0.35))

    @classmethod
    def from_yaml_file(cls, path: str) -> "MissionEngine":
        data = load_yaml_file(path)
        return cls(data)

    @staticmethod
    def compute_ring_poses(
        num_phones: int,
        center_xy: np.ndarray,
        radius_m: float,
        inward_facing: bool = True,
    ) -> List[Tuple[str, np.ndarray, float]]:
        """
        Compute circular ring positions and yaw angles for `num_phones` smartphones:
          theta_i = i * 2*pi / n
          pos_i = center + radius * [cos(theta_i), sin(theta_i)]
          yaw_i = wrap_angle_pi(theta_i + pi) if inward_facing else theta_i
        """
        results: List[Tuple[str, np.ndarray, float]] = []
        for i in range(num_phones):
            phone_id = f"p{i + 1}"
            theta = i * (2.0 * math.pi / max(1, num_phones))
            xy = np.array(
                [
                    float(center_xy[0]) + radius_m * math.cos(theta),
                    float(center_xy[1]) + radius_m * math.sin(theta),
                ],
                dtype=np.float64,
            )
            yaw = wrap_angle_pi(theta + math.pi) if inward_facing else wrap_angle_pi(theta)
            results.append((phone_id, xy, yaw))
        return results

    def _interpolate_ring_center_and_vel(
        self, time_s: float
    ) -> Tuple[np.ndarray, float, np.ndarray]:
        """Return (center_xy, radius_m, center_vel_xy) at `time_s`."""
        if not self.ring_keyframes:
            return self.base_center_xy.copy(), self.base_radius_m, np.zeros(2, dtype=np.float64)

        kfs = sorted(self.ring_keyframes, key=lambda k: float(k["t_s"]))
        if time_s <= float(kfs[0]["t_s"]):
            c = np.asarray(kfs[0]["center_xy_m"], dtype=np.float64)
            r = float(kfs[0].get("radius_m", self.base_radius_m))
            return c, r, np.zeros(2, dtype=np.float64)

        for idx in range(len(kfs) - 1):
            t0 = float(kfs[idx]["t_s"])
            t1 = float(kfs[idx + 1]["t_s"])
            if t0 <= time_s <= t1:
                c0 = np.asarray(kfs[idx]["center_xy_m"], dtype=np.float64)
                c1 = np.asarray(kfs[idx + 1]["center_xy_m"], dtype=np.float64)
                r0 = float(kfs[idx].get("radius_m", self.base_radius_m))
                r1 = float(kfs[idx + 1].get("radius_m", self.base_radius_m))
                dt = max(1e-6, t1 - t0)
                alpha = (time_s - t0) / dt
                center = c0 + alpha * (c1 - c0)
                radius = r0 + alpha * (r1 - r0)
                vel = (c1 - c0) / dt
                return center, radius, vel

        c_last = np.asarray(kfs[-1]["center_xy_m"], dtype=np.float64)
        r_last = float(kfs[-1].get("radius_m", self.base_radius_m))
        return c_last, r_last, np.zeros(2, dtype=np.float64)

    def get_phone_targets(
        self,
        time_s: float,
        drone_positions_xy: Optional[Dict[str, np.ndarray]] = None,
    ) -> Dict[str, PhoneTargetState]:
        """
        Evaluate desired ground position, velocity, and aiming yaw for all smartphones at `time_s`.
        If `drone_positions_xy` contains the phone's assigned target drone, the phone's yaw is
        continuously aimed toward that drone; otherwise it points toward the ring center.
        """
        center_xy, radius_m, center_vel_xy = self._interpolate_ring_center_and_vel(time_s)
        ring_poses = self.compute_ring_poses(
            self.num_phones, center_xy, radius_m, self.inward_facing
        )

        states: Dict[str, PhoneTargetState] = {}
        for phone_id, xy, default_yaw in ring_poses:
            assign = self.phone_assignments.get(phone_id, {})
            target_drone = str(assign.get("target", ""))
            yaw = default_yaw
            if drone_positions_xy and target_drone in drone_positions_xy:
                d_xy = drone_positions_xy[target_drone]
                dx = float(d_xy[0] - xy[0])
                dy = float(d_xy[1] - xy[1])
                if math.hypot(dx, dy) > 0.15:
                    yaw = math.atan2(dy, dx)

            states[phone_id] = PhoneTargetState(
                phone_id=phone_id,
                target_xy_m=xy,
                target_yaw_rad=yaw,
                vel_xy_m_s=center_vel_xy.copy(),
                assigned_drone_id=target_drone,
            )
        return states

    @staticmethod
    def _compile_drone_actions(dcfg: Dict[str, Any]) -> List[Dict[str, Any]]:
        """
        Compile sequential drone action primitives (`takeoff`, `up`, `down`, `left`, `right`,
        `forward`, `backward`, `hover`, `move_to`, `external_control`, `land`) into timed segments.
        """
        start_pose = dcfg.get("start_pose_xyz_yaw", [0.0, 0.0, 0.0, 0.0])
        curr_xyz = np.array(
            [float(start_pose[0]), float(start_pose[1]), float(start_pose[2])],
            dtype=np.float64,
        )
        curr_yaw = math.radians(float(start_pose[3]))
        curr_t = 0.0

        segments: List[Dict[str, Any]] = []
        for step in dcfg.get("actions", []):
            act = str(step.get("action", "hover")).lower()
            dur = max(0.1, float(step.get("duration_s", 5.0)))
            start_xyz = curr_xyz.copy()
            start_yaw = curr_yaw
            end_xyz = curr_xyz.copy()
            end_yaw = curr_yaw
            phase = "MISSION_SEQUENCE"
            external = False

            if act == "takeoff":
                end_xyz[2] = float(step.get("altitude_m", 2.5))
                phase = "TAKEOFF"
            elif act == "up":
                end_xyz[2] += float(step.get("delta_m", 1.0))
            elif act == "down":
                end_xyz[2] = max(0.2, end_xyz[2] - float(step.get("delta_m", 1.0)))
            elif act == "left":
                # In ENU with yaw, body +Y (left) is [-sin(yaw), cos(yaw), 0]
                delta = float(step.get("delta_m", 1.0))
                end_xyz[0] += -delta * math.sin(curr_yaw)
                end_xyz[1] += delta * math.cos(curr_yaw)
            elif act == "right":
                # Body -Y (right) is [sin(yaw), -cos(yaw), 0]
                delta = float(step.get("delta_m", 1.0))
                end_xyz[0] += delta * math.sin(curr_yaw)
                end_xyz[1] += -delta * math.cos(curr_yaw)
            elif act == "forward":
                delta = float(step.get("delta_m", 1.0))
                end_xyz[0] += delta * math.cos(curr_yaw)
                end_xyz[1] += delta * math.sin(curr_yaw)
            elif act == "backward":
                delta = float(step.get("delta_m", 1.0))
                end_xyz[0] -= delta * math.cos(curr_yaw)
                end_xyz[1] -= delta * math.sin(curr_yaw)
            elif act == "move_to":
                xyz_list = step.get("xyz_m", curr_xyz.tolist())
                end_xyz = np.asarray(xyz_list, dtype=np.float64)
                if "yaw_deg" in step:
                    end_yaw = math.radians(float(step["yaw_deg"]))
            elif act == "external_control":
                phase = "EXTERNAL_CONTROL"
                external = True
            elif act == "land":
                end_xyz[2] = 0.0
                phase = "LANDING"

            segments.append(
                {
                    "t0": curr_t,
                    "t1": curr_t + dur,
                    "action": act,
                    "phase": phase,
                    "start_xyz": start_xyz,
                    "end_xyz": end_xyz,
                    "start_yaw": start_yaw,
                    "end_yaw": end_yaw,
                    "external": external,
                }
            )
            curr_xyz = end_xyz.copy()
            curr_yaw = end_yaw
            curr_t += dur

        return segments

    def get_drone_setpoint(self, drone_id: str, time_s: float) -> DroneSetpointState:
        """Return the desired 3D position, yaw, and flight phase for `drone_id` at `time_s`."""
        segments = self._compiled_timelines.get(drone_id, [])
        if not segments:
            return DroneSetpointState(
                drone_id=drone_id,
                flight_phase="IDLE",
                armed=False,
                target_xyz_m=np.zeros(3, dtype=np.float64),
                target_yaw_rad=0.0,
                accepts_external_setpoints=False,
            )

        if time_s < 0.0:
            s0 = segments[0]
            return DroneSetpointState(
                drone_id=drone_id,
                flight_phase="IDLE",
                armed=False,
                target_xyz_m=s0["start_xyz"].copy(),
                target_yaw_rad=float(s0["start_yaw"]),
                accepts_external_setpoints=False,
            )

        for seg in segments:
            if seg["t0"] <= time_s <= seg["t1"]:
                dt = max(1e-6, seg["t1"] - seg["t0"])
                alpha = float(np.clip((time_s - seg["t0"]) / dt, 0.0, 1.0))
                xyz = seg["start_xyz"] + alpha * (seg["end_xyz"] - seg["start_xyz"])
                dyaw = wrap_angle_pi(seg["end_yaw"] - seg["start_yaw"])
                yaw = wrap_angle_pi(seg["start_yaw"] + alpha * dyaw)
                return DroneSetpointState(
                    drone_id=drone_id,
                    flight_phase=seg["phase"],
                    armed=True,
                    target_xyz_m=xyz,
                    target_yaw_rad=yaw,
                    accepts_external_setpoints=bool(seg["external"]),
                )

        # Past final segment -> LANDED
        s_last = segments[-1]
        return DroneSetpointState(
            drone_id=drone_id,
            flight_phase="LANDED",
            armed=False,
            target_xyz_m=s_last["end_xyz"].copy(),
            target_yaw_rad=float(s_last["end_yaw"]),
            accepts_external_setpoints=False,
        )
