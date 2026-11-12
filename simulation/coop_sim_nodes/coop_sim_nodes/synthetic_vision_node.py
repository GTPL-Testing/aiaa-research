"""
ROS 2 Node: synthetic_vision_node

Runs the 30 Hz Synthetic Visual Measurement Pipeline:
  - Checks 3D camera FOV frustums (102x67 deg for Pi Camera Module 3 Wide on R1/R2;
    78x60 deg for Smartphones P1..P6)
  - Checks line-of-sight occlusion against other agents
  - Applies World Script camera blackout schedules (`camera_fault_schedule`) and
    communication channel delays/packet drops (`CommsChannelEmulator`)
  - Publishes `coop_sim_msgs/VisualDetection` messages to `/<target_id>/coop_nav/visual_detections`
    and `/coop_nav/visual_detections`
"""

from __future__ import annotations

import time
from typing import Dict
import numpy as np

import rclpy
from rclpy.node import Node
from nav_msgs.msg import Odometry
from tf2_msgs.msg import TFMessage

from coop_sim_msgs.msg import VisualDetection
from coop_sim_nodes.core.math_utils import quat_to_matrix, yaw_to_quat
from coop_sim_nodes.core.mission_engine import MissionEngine
from coop_sim_nodes.core.vision_model import AgentPose6DoF, SyntheticVisionPipeline
from coop_sim_nodes.core.world_script_engine import WorldScriptEngine


ALL_AGENTS = ["r1", "r2", "r3", "p1", "p2", "p3", "p4", "p5", "p6"]


class SyntheticVisionNode(Node):
    def __init__(self) -> None:
        super().__init__("synthetic_vision_node")

        self.declare_parameter("world_script_path", "")
        self.declare_parameter("mission_script_path", "")
        self.declare_parameter("hardware_specs_path", "")
        self.declare_parameter("random_seed", 42)

        world_path = self.get_parameter("world_script_path").get_parameter_value().string_value
        mission_path = self.get_parameter("mission_script_path").get_parameter_value().string_value
        hw_path = self.get_parameter("hardware_specs_path").get_parameter_value().string_value
        seed = self.get_parameter("random_seed").get_parameter_value().integer_value

        self.world_engine = WorldScriptEngine.from_yaml_file(world_path, seed=seed)
        self.mission_engine = MissionEngine.from_yaml_file(mission_path)
        self.vision_pipeline = SyntheticVisionPipeline.from_yaml_file(hw_path, seed=seed)
        self._start_wall_s = time.monotonic()

        # Initialize agent poses from Mission Script defaults until Gazebo TF arrives
        self.agent_poses: Dict[str, AgentPose6DoF] = {}
        self.agent_quats: Dict[str, np.ndarray] = {}
        self._init_default_poses()

        # Publishers
        self.global_det_pub = self.create_publisher(
            VisualDetection, "/coop_nav/visual_detections", 30
        )
        self.drone_det_pubs = {
            did: self.create_publisher(VisualDetection, f"/{did}/coop_nav/visual_detections", 20)
            for did in ["r1", "r2", "r3"]
        }

        self.create_subscription(TFMessage, "/sim/ground_truth/poses", self._on_gt_poses, 10)
        for aid in ALL_AGENTS:
            self.create_subscription(
                Odometry,
                f"/{aid}/odom",
                lambda msg, a=aid: self._on_odom(a, msg),
                10,
            )

        # 30 Hz camera measurement generation + 100 Hz delayed packet release
        self.create_timer(1.0 / 30.0, self._tick_vision_capture)
        self.create_timer(0.01, self._tick_release_delayed_detections)

        self.get_logger().info(
            f"SyntheticVisionNode initialized at 30 Hz with {len(self.world_engine.visual_links)} configured camera links."
        )

    def _init_default_poses(self) -> None:
        phone_targets = self.mission_engine.get_phone_targets(0.0)
        for pid, pstate in phone_targets.items():
            q = yaw_to_quat(pstate.target_yaw_rad)
            self.agent_quats[pid] = np.array(q, dtype=np.float64)
            self.agent_poses[pid] = AgentPose6DoF(
                agent_id=pid,
                pos_w=np.array([pstate.target_xy_m[0], pstate.target_xy_m[1], 0.08], dtype=np.float64),
                rot_w_b=quat_to_matrix(*q),
            )

        for did in ["r1", "r2", "r3"]:
            dstate = self.mission_engine.get_drone_setpoint(did, 0.0)
            q = yaw_to_quat(dstate.target_yaw_rad)
            self.agent_quats[did] = np.array(q, dtype=np.float64)
            self.agent_poses[did] = AgentPose6DoF(
                agent_id=did,
                pos_w=dstate.target_xyz_m.copy(),
                rot_w_b=quat_to_matrix(*q),
            )

    def _elapsed_s(self) -> float:
        return time.monotonic() - self._start_wall_s

    def _on_odom(self, agent_id: str, msg: Odometry) -> None:
        t = msg.pose.pose.position
        r = msg.pose.pose.orientation
        self.agent_quats[agent_id] = np.array([r.x, r.y, r.z, r.w], dtype=np.float64)
        self.agent_poses[agent_id] = AgentPose6DoF(
            agent_id=agent_id,
            pos_w=np.array([t.x, t.y, t.z], dtype=np.float64),
            rot_w_b=quat_to_matrix(r.x, r.y, r.z, r.w),
        )

    def _on_gt_poses(self, msg: TFMessage) -> None:
        for tf in msg.transforms:
            child = tf.child_frame_id.split("::")[-1].strip("/")
            if child in ALL_AGENTS:
                t = tf.transform.translation
                r = tf.transform.rotation
                self.agent_quats[child] = np.array([r.x, r.y, r.z, r.w], dtype=np.float64)
                self.agent_poses[child] = AgentPose6DoF(
                    agent_id=child,
                    pos_w=np.array([t.x, t.y, t.z], dtype=np.float64),
                    rot_w_b=quat_to_matrix(r.x, r.y, r.z, r.w),
                )

    def _tick_vision_capture(self) -> None:
        t_now = self._elapsed_s()
        if not self.world_engine.collaborative_vision_enabled:
            return

        now_stamp = self.get_clock().now().to_msg()
        for obs_id, tgt_id in self.world_engine.visual_links:
            if not self.world_engine.is_camera_link_active(obs_id, tgt_id, t_now):
                continue
            if obs_id not in self.agent_poses or tgt_id not in self.agent_poses:
                continue

            det = self.vision_pipeline.check_and_generate_detection(
                timestamp_s=t_now,
                observer=self.agent_poses[obs_id],
                target=self.agent_poses[tgt_id],
                all_agents=self.agent_poses,
                add_noise=True,
            )
            if det is None:
                continue

            msg = VisualDetection()
            msg.header.stamp = now_stamp
            msg.header.frame_id = f"{obs_id}/camera_optical_link"
            msg.observer_id = obs_id
            msg.target_id = tgt_id
            msg.bearing_camera_frame.x = float(det.bearing_camera_frame[0])
            msg.bearing_camera_frame.y = float(det.bearing_camera_frame[1])
            msg.bearing_camera_frame.z = float(det.bearing_camera_frame[2])
            msg.uv_normalized = [float(det.uv_normalized[0]), float(det.uv_normalized[1])]
            msg.has_range = bool(det.has_range)
            msg.range_m = float(det.range_m)
            msg.bearing_cov = det.bearing_cov_3x3.flatten().tolist()
            msg.range_var = float(det.range_var)

            msg.body_to_camera_extrinsics.translation.x = float(det.mount_xyz_m[0])
            msg.body_to_camera_extrinsics.translation.y = float(det.mount_xyz_m[1])
            msg.body_to_camera_extrinsics.translation.z = float(det.mount_xyz_m[2])

            is_phone = obs_id.startswith("p")
            msg.observer_pose_known = is_phone
            if is_phone:
                msg.observer_pose_world.pose.position.x = float(det.observer_pos_w[0])
                msg.observer_pose_world.pose.position.y = float(det.observer_pos_w[1])
                msg.observer_pose_world.pose.position.z = float(det.observer_pos_w[2])
                q = self.agent_quats[obs_id]
                msg.observer_pose_world.pose.orientation.x = float(q[0])
                msg.observer_pose_world.pose.orientation.y = float(q[1])
                msg.observer_pose_world.pose.orientation.z = float(q[2])
                msg.observer_pose_world.pose.orientation.w = float(q[3])

            self.world_engine.comms.transmit(t_now, msg)

    def _tick_release_delayed_detections(self) -> None:
        t_now = self._elapsed_s()
        ready = self.world_engine.comms.pop_ready(t_now)
        for msg in ready:
            self.global_det_pub.publish(msg)
            if msg.target_id in self.drone_det_pubs:
                self.drone_det_pubs[msg.target_id].publish(msg)


def main(args=None) -> None:
    rclpy.init(args=args)
    node = SyntheticVisionNode()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == "__main__":
    main()
