"""
ROS 2 Node: mission_sequencer_node

Executes the drone flight trajectories defined in `config/mission_scripts/*.yaml`
(`takeoff`, `up`, `down`, `left`, `right`, `move_to`, `external_control`, `land`),
drives the drones in Gazebo via `/<drone_id>/cmd_vel` and `/<drone_id>/mavros/setpoint_position/local`,
and bridges `application/`'s cooperative state estimates (`/<drone_id>/coop_nav/pose_cov`)
into ArduPilot's `vision_pose` (`VISION_POSITION_ESTIMATE`) input for closed-loop flight.
"""

from __future__ import annotations

import math
import time
from typing import Dict
import numpy as np

import rclpy
from rclpy.node import Node
from geometry_msgs.msg import PoseStamped, PoseWithCovarianceStamped, Twist
from nav_msgs.msg import Odometry
from tf2_msgs.msg import TFMessage

from coop_sim_nodes.core.math_utils import wrap_angle_pi, yaw_to_quat
from coop_sim_nodes.core.mission_engine import MissionEngine


DRONES = ["r1", "r2", "r3"]


class MissionSequencerNode(Node):
    def __init__(self) -> None:
        super().__init__("mission_sequencer_node")

        self.declare_parameter("mission_script_path", "")
        self.declare_parameter("world_script_path", "")
        self.declare_parameter("loop_mission", True)

        mission_path = self.get_parameter("mission_script_path").get_parameter_value().string_value
        self.loop_mission = self.get_parameter("loop_mission").get_parameter_value().bool_value
        self.mission_engine = MissionEngine.from_yaml_file(mission_path)
        self._start_wall_s = time.monotonic()

        # Current 3D pose of each drone in Gazebo
        self.drone_xyz: Dict[str, np.ndarray] = {}
        self.drone_yaw: Dict[str, float] = {}
        for did in DRONES:
            st0 = self.mission_engine.get_drone_setpoint(did, 0.0)
            self.drone_xyz[did] = st0.target_xyz_m.copy()
            self.drone_yaw[did] = st0.target_yaw_rad

        # Latest external setpoint override from application/ (Phase 2 optimal positioning)
        self.external_setpoints: Dict[str, PoseStamped] = {}

        # Publishers to Gazebo cmd_vel & ArduCopter MAVROS setpoint/vision_pose topics
        self.cmd_vel_pubs = {
            did: self.create_publisher(Twist, f"/{did}/cmd_vel", 10) for did in DRONES
        }
        self.mavros_setpoint_pubs = {
            did: self.create_publisher(PoseStamped, f"/{did}/mavros/setpoint_position/local", 10)
            for did in DRONES
        }
        self.mission_target_pubs = {
            did: self.create_publisher(PoseStamped, f"/{did}/coop_nav/mission_setpoint", 10)
            for did in DRONES
        }
        self.vision_pose_pubs = {
            did: self.create_publisher(
                PoseWithCovarianceStamped, f"/{did}/mavros/vision_pose/pose_cov", 10
            )
            for did in DRONES
        }

        self.create_subscription(TFMessage, "/sim/ground_truth/poses", self._on_gt_poses, 10)

        for did in DRONES:
            self.create_subscription(
                Odometry,
                f"/{did}/odom",
                lambda msg, d=did: self._on_odom(d, msg),
                10,
            )
            self.create_subscription(
                PoseStamped,
                f"/{did}/coop_nav/cmd_pose",
                lambda msg, d=did: self._on_external_cmd(d, msg),
                10,
            )
            self.create_subscription(
                PoseWithCovarianceStamped,
                f"/{did}/coop_nav/pose_cov",
                lambda msg, d=did: self._on_app_pose_estimate(d, msg),
                10,
            )

        self.create_timer(0.05, self._tick_sequencer)
        self.get_logger().info(
            f"MissionSequencerNode started with mission '{self.mission_engine.mission_name}'"
        )

    def _elapsed_s(self) -> float:
        raw_t = time.monotonic() - self._start_wall_s
        if self.loop_mission:
            return raw_t % 50.0
        return raw_t

    def _on_odom(self, drone_id: str, msg: Odometry) -> None:
        p = msg.pose.pose.position
        r = msg.pose.pose.orientation
        self.drone_xyz[drone_id] = np.array([p.x, p.y, p.z], dtype=np.float64)
        siny_cosp = 2.0 * (r.w * r.z + r.x * r.y)
        cosy_cosp = 1.0 - 2.0 * (r.y * r.y + r.z * r.z)
        self.drone_yaw[drone_id] = math.atan2(siny_cosp, cosy_cosp)

    def _on_gt_poses(self, msg: TFMessage) -> None:
        for tf in msg.transforms:
            child = tf.child_frame_id.split("::")[-1].strip("/")
            if child in DRONES:
                t = tf.transform.translation
                r = tf.transform.rotation
                self.drone_xyz[child] = np.array([t.x, t.y, t.z], dtype=np.float64)
                siny_cosp = 2.0 * (r.w * r.z + r.x * r.y)
                cosy_cosp = 1.0 - 2.0 * (r.y * r.y + r.z * r.z)
                self.drone_yaw[child] = math.atan2(siny_cosp, cosy_cosp)

    def _on_external_cmd(self, drone_id: str, msg: PoseStamped) -> None:
        self.external_setpoints[drone_id] = msg

    def _on_app_pose_estimate(self, drone_id: str, msg: PoseWithCovarianceStamped) -> None:
        self.vision_pose_pubs[drone_id].publish(msg)

    def _tick_sequencer(self) -> None:
        t_now = self._elapsed_s()
        now_stamp = self.get_clock().now().to_msg()

        kp_xyz = 2.0
        kp_yaw = 2.0
        max_vel = 2.5
        max_yaw_rate = 1.5

        for did in DRONES:
            state = self.mission_engine.get_drone_setpoint(did, t_now)
            if state.accepts_external_setpoints and did in self.external_setpoints:
                cmd_msg = self.external_setpoints[did]
                p = cmd_msg.pose.position
                r = cmd_msg.pose.orientation
                target_xyz = np.array([p.x, p.y, p.z], dtype=np.float64)
                siny_cosp = 2.0 * (r.w * r.z + r.x * r.y)
                cosy_cosp = 1.0 - 2.0 * (r.y * r.y + r.z * r.z)
                target_yaw = math.atan2(siny_cosp, cosy_cosp)
            else:
                target_xyz = state.target_xyz_m
                target_yaw = state.target_yaw_rad
                cmd_msg = PoseStamped()
                cmd_msg.header.stamp = now_stamp
                cmd_msg.header.frame_id = "world"
                cmd_msg.pose.position.x = float(target_xyz[0])
                cmd_msg.pose.position.y = float(target_xyz[1])
                cmd_msg.pose.position.z = float(target_xyz[2])
                qx, qy, qz, qw = yaw_to_quat(target_yaw)
                cmd_msg.pose.orientation.x = float(qx)
                cmd_msg.pose.orientation.y = float(qy)
                cmd_msg.pose.orientation.z = float(qz)
                cmd_msg.pose.orientation.w = float(qw)

            self.mavros_setpoint_pubs[did].publish(cmd_msg)
            self.mission_target_pubs[did].publish(cmd_msg)

            # Compute body-frame 3D velocity command for Gazebo VelocityControl
            curr_xyz = self.drone_xyz[did]
            curr_yaw = self.drone_yaw[did]
            err_w = target_xyz - curr_xyz
            v_w = kp_xyz * err_w
            speed = float(np.linalg.norm(v_w))
            if speed > max_vel:
                v_w = v_w * (max_vel / speed)

            cy, sy = math.cos(curr_yaw), math.sin(curr_yaw)
            vx_b = cy * float(v_w[0]) + sy * float(v_w[1])
            vy_b = -sy * float(v_w[0]) + cy * float(v_w[1])
            vz_b = float(v_w[2])
            wz = float(np.clip(kp_yaw * wrap_angle_pi(target_yaw - curr_yaw), -max_yaw_rate, max_yaw_rate))

            twist = Twist()
            twist.linear.x = vx_b
            twist.linear.y = vy_b
            twist.linear.z = vz_b
            twist.angular.z = wz
            self.cmd_vel_pubs[did].publish(twist)


def main(args=None) -> None:
    rclpy.init(args=args)
    node = MissionSequencerNode()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == "__main__":
    main()
