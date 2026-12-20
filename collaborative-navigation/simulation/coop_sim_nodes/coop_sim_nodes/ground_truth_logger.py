"""
ROS 2 Node: ground_truth_logger

Synchronously logs Gazebo ground-truth 6-DoF trajectories alongside `application/`'s
estimated poses and 3x3 position covariances (`/<drone_id>/coop_nav/pose_cov`) into
a structured CSV + metadata JSON for post-trial evaluation (`evaluate_trial.py`).
"""

from __future__ import annotations

import csv
import json
import os
import time
from typing import Dict
import numpy as np

import rclpy
from rclpy.node import Node
from geometry_msgs.msg import PoseWithCovarianceStamped
from nav_msgs.msg import Odometry
from tf2_msgs.msg import TFMessage

from coop_sim_msgs.msg import AgentStatus
from coop_sim_nodes.core.mission_engine import MissionEngine
from coop_sim_nodes.core.world_script_engine import WorldScriptEngine


DRONES = ["r1", "r2", "r3"]


class GroundTruthLoggerNode(Node):
    def __init__(self) -> None:
        super().__init__("ground_truth_logger")

        self.declare_parameter("mission_script_path", "")
        self.declare_parameter("world_script_path", "")
        self.declare_parameter("log_dir", "sim_trial_logs")

        mission_path = self.get_parameter("mission_script_path").get_parameter_value().string_value
        world_path = self.get_parameter("world_script_path").get_parameter_value().string_value
        log_dir = self.get_parameter("log_dir").get_parameter_value().string_value

        self.mission_engine = MissionEngine.from_yaml_file(mission_path)
        self.world_engine = WorldScriptEngine.from_yaml_file(world_path)

        os.makedirs(log_dir, exist_ok=True)
        stamp_str = time.strftime("%Y%m%d_%H%M%S")
        base_name = f"{self.mission_engine.mission_name}__{self.world_engine.name}__{stamp_str}"
        self.csv_path = os.path.join(log_dir, f"{base_name}.csv")
        self.meta_path = os.path.join(log_dir, f"{base_name}_meta.json")

        self._write_metadata()

        self._csv_file = open(self.csv_path, "w", newline="", encoding="utf-8")
        self._writer = csv.writer(self._csv_file)
        self._writer.writerow(
            [
                "timestamp_s",
                "agent_id",
                "true_x",
                "true_y",
                "true_z",
                "est_x",
                "est_y",
                "est_z",
                "cov_xx",
                "cov_xy",
                "cov_xz",
                "cov_yx",
                "cov_yy",
                "cov_yz",
                "cov_zx",
                "cov_zy",
                "cov_zz",
                "gnss_state",
                "active_cam_links",
            ]
        )

        self._start_wall_s = time.monotonic()
        self.true_xyz: Dict[str, np.ndarray] = {
            did: self.mission_engine.get_drone_setpoint(did, 0.0).target_xyz_m.copy()
            for did in DRONES
        }
        self.est_xyz: Dict[str, np.ndarray] = {
            did: self.true_xyz[did].copy() for did in DRONES
        }
        self.est_cov3: Dict[str, np.ndarray] = {
            did: 0.05 * np.eye(3, dtype=np.float64) for did in DRONES
        }
        self.gnss_state: Dict[str, int] = {did: 0 for did in DRONES}
        self.active_links_count: Dict[str, int] = {did: 0 for did in DRONES}

        self.create_subscription(TFMessage, "/sim/ground_truth/poses", self._on_gt_poses, 10)
        for did in DRONES:
            self.create_subscription(
                Odometry,
                f"/{did}/odom",
                lambda msg, d=did: self._on_odom(d, msg),
                10,
            )
            self.create_subscription(
                PoseWithCovarianceStamped,
                f"/{did}/coop_nav/pose_cov",
                lambda msg, d=did: self._on_est_pose(d, msg),
                10,
            )
            self.create_subscription(
                AgentStatus,
                f"/{did}/coop_nav/status",
                lambda msg, d=did: self._on_status(d, msg),
                10,
            )

        self.create_timer(0.05, self._tick_log)
        self.get_logger().info(f"GroundTruthLogger recording trial to {self.csv_path}")

    def _write_metadata(self) -> None:
        restoration_times = []
        for windows in self.world_engine.camera_blackouts.values():
            for _, end_s in windows:
                restoration_times.append(float(end_s))

        meta = {
            "mission_name": self.mission_engine.mission_name,
            "world_script_name": self.world_engine.name,
            "target_landing_pads": {
                did: xyz.tolist() for did, xyz in self.mission_engine.target_landing_pads.items()
            },
            "landing_pad_radii": self.mission_engine.landing_pad_radii,
            "sensor_restoration_times_s": sorted(set(restoration_times)),
        }
        with open(self.meta_path, "w", encoding="utf-8") as f:
            json.dump(meta, f, indent=2)

    def _on_odom(self, drone_id: str, msg: Odometry) -> None:
        t = msg.pose.pose.position
        self.true_xyz[drone_id] = np.array([t.x, t.y, t.z], dtype=np.float64)

    def _on_gt_poses(self, msg: TFMessage) -> None:
        for tf in msg.transforms:
            child = tf.child_frame_id.split("::")[-1].strip("/")
            if child in DRONES:
                t = tf.transform.translation
                self.true_xyz[child] = np.array([t.x, t.y, t.z], dtype=np.float64)

    def _on_est_pose(self, drone_id: str, msg: PoseWithCovarianceStamped) -> None:
        p = msg.pose.pose.position
        self.est_xyz[drone_id] = np.array([p.x, p.y, p.z], dtype=np.float64)
        cov6 = np.asarray(msg.pose.covariance, dtype=np.float64).reshape(6, 6)
        self.est_cov3[drone_id] = cov6[:3, :3].copy()

    def _on_status(self, drone_id: str, msg: AgentStatus) -> None:
        self.gnss_state[drone_id] = int(msg.gnss_state)
        self.active_links_count[drone_id] = len(msg.enabled_camera_links)

    def _tick_log(self) -> None:
        t_now = time.monotonic() - self._start_wall_s
        for did in DRONES:
            tr = self.true_xyz[did]
            es = self.est_xyz[did]
            c = self.est_cov3[did].flatten()
            self._writer.writerow(
                [
                    f"{t_now:.4f}",
                    did,
                    f"{tr[0]:.5f}",
                    f"{tr[1]:.5f}",
                    f"{tr[2]:.5f}",
                    f"{es[0]:.5f}",
                    f"{es[1]:.5f}",
                    f"{es[2]:.5f}",
                    *[f"{v:.6f}" for v in c],
                    self.gnss_state[did],
                    self.active_links_count[did],
                ]
            )
        self._csv_file.flush()

    def destroy_node(self) -> bool:
        if hasattr(self, "_csv_file") and not self._csv_file.closed:
            self._csv_file.close()
        return super().destroy_node()


def main(args=None) -> None:
    rclpy.init(args=args)
    node = GroundTruthLoggerNode()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == "__main__":
    main()
