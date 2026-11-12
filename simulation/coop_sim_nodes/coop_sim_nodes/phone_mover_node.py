"""
ROS 2 Node: phone_mover_node

Controls the 6 mobile smartphone ground units (`p1..p6`):
  - Initializes and maintains the circular ring formation (radius r, angle i * 2*pi/n)
  - Executes synchronized ground repositioning (`ring_translation_keyframes`) and
    continuous yaw aiming toward each phone's assigned drone (`r1` or `r2`)
  - Supports external velocity commands (`/<phone_id>/coop_nav/cmd_vel`) from `application/`
"""

from __future__ import annotations

import math
import time
from typing import Dict
import numpy as np

import rclpy
from rclpy.node import Node
from geometry_msgs.msg import Twist
from nav_msgs.msg import Odometry
from tf2_msgs.msg import TFMessage

from coop_sim_nodes.core.math_utils import wrap_angle_pi
from coop_sim_nodes.core.mission_engine import MissionEngine


PHONES = ["p1", "p2", "p3", "p4", "p5", "p6"]
DRONES = ["r1", "r2", "r3"]


class PhoneMoverNode(Node):
    def __init__(self) -> None:
        super().__init__("phone_mover_node")

        self.declare_parameter("mission_script_path", "")
        self.declare_parameter("hardware_specs_path", "")

        mission_path = self.get_parameter("mission_script_path").get_parameter_value().string_value
        self.mission_engine = MissionEngine.from_yaml_file(mission_path)
        self._start_wall_s = time.monotonic()

        # Current ground-truth planar states of phones and drones
        self.phone_xy: Dict[str, np.ndarray] = {}
        self.phone_yaw: Dict[str, float] = {}
        self.drone_xy: Dict[str, np.ndarray] = {}

        init_targets = self.mission_engine.get_phone_targets(0.0)
        for pid, st in init_targets.items():
            self.phone_xy[pid] = st.target_xy_m.copy()
            self.phone_yaw[pid] = st.target_yaw_rad

        for did in DRONES:
            dst = self.mission_engine.get_drone_setpoint(did, 0.0)
            self.drone_xy[did] = dst.target_xyz_m[:2].copy()

        self.external_vel_cmds: Dict[str, Twist] = {}

        self.cmd_vel_pubs = {
            pid: self.create_publisher(Twist, f"/{pid}/cmd_vel", 10) for pid in PHONES
        }

        self.create_subscription(TFMessage, "/sim/ground_truth/poses", self._on_gt_poses, 10)
        for pid in PHONES:
            self.create_subscription(
                Odometry,
                f"/{pid}/odom",
                lambda msg, p=pid: self._on_phone_odom(p, msg),
                10,
            )
            self.create_subscription(
                Twist,
                f"/{pid}/coop_nav/cmd_vel",
                lambda msg, p=pid: self._on_external_vel(p, msg),
                10,
            )
        for did in DRONES:
            self.create_subscription(
                Odometry,
                f"/{did}/odom",
                lambda msg, d=did: self._on_drone_odom(d, msg),
                10,
            )

        self.create_timer(0.05, self._tick_phone_control)
        self.get_logger().info("PhoneMoverNode initialized for mobile smartphone ring p1..p6.")

    def _elapsed_s(self) -> float:
        return (time.monotonic() - self._start_wall_s) % 50.0

    def _on_external_vel(self, phone_id: str, msg: Twist) -> None:
        self.external_vel_cmds[phone_id] = msg

    def _on_phone_odom(self, phone_id: str, msg: Odometry) -> None:
        p = msg.pose.pose.position
        r = msg.pose.pose.orientation
        self.phone_xy[phone_id] = np.array([p.x, p.y], dtype=np.float64)
        siny_cosp = 2.0 * (r.w * r.z + r.x * r.y)
        cosy_cosp = 1.0 - 2.0 * (r.y * r.y + r.z * r.z)
        self.phone_yaw[phone_id] = math.atan2(siny_cosp, cosy_cosp)

    def _on_drone_odom(self, drone_id: str, msg: Odometry) -> None:
        p = msg.pose.pose.position
        self.drone_xy[drone_id] = np.array([p.x, p.y], dtype=np.float64)

    def _on_gt_poses(self, msg: TFMessage) -> None:
        for tf in msg.transforms:
            child = tf.child_frame_id.split("::")[-1].strip("/")
            t = tf.transform.translation
            r = tf.transform.rotation
            if child in PHONES:
                self.phone_xy[child] = np.array([t.x, t.y], dtype=np.float64)
                siny_cosp = 2.0 * (r.w * r.z + r.x * r.y)
                cosy_cosp = 1.0 - 2.0 * (r.y * r.y + r.z * r.z)
                self.phone_yaw[child] = math.atan2(siny_cosp, cosy_cosp)
            elif child in DRONES:
                self.drone_xy[child] = np.array([t.x, t.y], dtype=np.float64)

    def _tick_phone_control(self) -> None:
        t_now = self._elapsed_s()
        targets = self.mission_engine.get_phone_targets(t_now, self.drone_xy)

        kp_pos = 1.5
        kp_yaw = 2.0
        max_v = 2.5
        max_w = 1.8

        for pid in PHONES:
            if pid in self.external_vel_cmds:
                self.cmd_vel_pubs[pid].publish(self.external_vel_cmds[pid])
                continue

            tgt = targets[pid]
            curr_xy = self.phone_xy[pid]
            curr_yaw = self.phone_yaw[pid]

            err_w = tgt.target_xy_m - curr_xy
            v_w = tgt.vel_xy_m_s + kp_pos * err_w
            speed = float(np.linalg.norm(v_w))
            if speed > max_v:
                v_w = v_w * (max_v / speed)

            # Rotate world planar velocity into phone body frame (+X forward, +Y left)
            cy, sy = math.cos(curr_yaw), math.sin(curr_yaw)
            vx_b = cy * float(v_w[0]) + sy * float(v_w[1])
            vy_b = -sy * float(v_w[0]) + cy * float(v_w[1])

            yaw_err = wrap_angle_pi(tgt.target_yaw_rad - curr_yaw)
            wz = float(np.clip(kp_yaw * yaw_err, -max_w, max_w))

            cmd = Twist()
            cmd.linear.x = vx_b
            cmd.linear.y = vy_b
            cmd.angular.z = wz
            self.cmd_vel_pubs[pid].publish(cmd)


def main(args=None) -> None:
    rclpy.init(args=args)
    node = PhoneMoverNode()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == "__main__":
    main()
