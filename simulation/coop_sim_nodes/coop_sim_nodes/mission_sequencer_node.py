"""
ROS 2 Node: mission_sequencer_node

Executes the drone flight trajectories defined in `config/mission_scripts/*.yaml`
(`takeoff`, `up`, `down`, `left`, `right`, `move_to`, `external_control`, `land`)
and bridges `application/`'s cooperative state estimates (`/<drone_id>/coop_nav/pose_cov`)
into ArduPilot's `vision_pose` (`VISION_POSITION_ESTIMATE`) input for closed-loop flight.
"""

from __future__ import annotations

import time
from typing import Dict

import rclpy
from rclpy.node import Node
from geometry_msgs.msg import PoseStamped, PoseWithCovarianceStamped

from coop_sim_nodes.core.math_utils import yaw_to_quat
from coop_sim_nodes.core.mission_engine import MissionEngine


DRONES = ["r1", "r2", "r3"]


class MissionSequencerNode(Node):
    def __init__(self) -> None:
        super().__init__("mission_sequencer_node")

        self.declare_parameter("mission_script_path", "")
        self.declare_parameter("world_script_path", "")

        mission_path = self.get_parameter("mission_script_path").get_parameter_value().string_value
        self.mission_engine = MissionEngine.from_yaml_file(mission_path)
        self._start_wall_s = time.monotonic()

        # Latest external setpoint override from application/ (Phase 2 optimal positioning)
        self.external_setpoints: Dict[str, PoseStamped] = {}

        # Publishers to ArduCopter MAVROS setpoint & vision_pose topics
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

        # Subscribe to application/ external trajectory setpoints & cooperative state estimates
        for did in DRONES:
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
        return time.monotonic() - self._start_wall_s

    def _on_external_cmd(self, drone_id: str, msg: PoseStamped) -> None:
        self.external_setpoints[drone_id] = msg

    def _on_app_pose_estimate(self, drone_id: str, msg: PoseWithCovarianceStamped) -> None:
        # Forward application/'s cooperative pose estimate directly to ArduPilot EKF3 ExternalNav
        self.vision_pose_pubs[drone_id].publish(msg)

    def _tick_sequencer(self) -> None:
        t_now = self._elapsed_s()
        now_stamp = self.get_clock().now().to_msg()

        for did in DRONES:
            state = self.mission_engine.get_drone_setpoint(did, t_now)
            if state.accepts_external_setpoints and did in self.external_setpoints:
                cmd_msg = self.external_setpoints[did]
            else:
                cmd_msg = PoseStamped()
                cmd_msg.header.stamp = now_stamp
                cmd_msg.header.frame_id = "world"
                cmd_msg.pose.position.x = float(state.target_xyz_m[0])
                cmd_msg.pose.position.y = float(state.target_xyz_m[1])
                cmd_msg.pose.position.z = float(state.target_xyz_m[2])
                qx, qy, qz, qw = yaw_to_quat(state.target_yaw_rad)
                cmd_msg.pose.orientation.x = float(qx)
                cmd_msg.pose.orientation.y = float(qy)
                cmd_msg.pose.orientation.z = float(qz)
                cmd_msg.pose.orientation.w = float(qw)

            self.mavros_setpoint_pubs[did].publish(cmd_msg)
            self.mission_target_pubs[did].publish(cmd_msg)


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
