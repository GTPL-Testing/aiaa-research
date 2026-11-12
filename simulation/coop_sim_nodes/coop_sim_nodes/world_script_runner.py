"""
ROS 2 Node: world_script_runner

Executes declarative World Scripts (`config/world_scripts/*.yaml`) to control:
  1. GNSS availability per agent (`constant`, `intermittent`, `timeline`, `spatial_zones`)
  2. Gated GNSS measurement publishing (`/<agent_id>/gnss/fix_gated`)
  3. Live environmental status broadcasting (`/<agent_id>/coop_nav/status`)
  4. Inter-agent communication channel emulation (`/comms/tx` -> `/<agent_id>/comms/rx`
     with configurable latency, jitter, and packet drop probability)
"""

from __future__ import annotations

import time
from typing import Dict
import numpy as np

import rclpy
from rclpy.node import Node
from geometry_msgs.msg import PoseWithCovarianceStamped
from nav_msgs.msg import Odometry
from tf2_msgs.msg import TFMessage

from coop_sim_msgs.msg import AgentStatus, PeerStatePacket
from coop_sim_nodes.core.world_script_engine import GNSS_DENIED, WorldScriptEngine


ALL_AGENTS = ["r1", "r2", "r3", "p1", "p2", "p3", "p4", "p5", "p6"]


class WorldScriptRunnerNode(Node):
    def __init__(self) -> None:
        super().__init__("world_script_runner")

        self.declare_parameter("world_script_path", "")
        self.declare_parameter("hardware_specs_path", "")
        self.declare_parameter("random_seed", 42)

        world_script_path = self.get_parameter("world_script_path").get_parameter_value().string_value
        seed = self.get_parameter("random_seed").get_parameter_value().integer_value

        self.engine = WorldScriptEngine.from_yaml_file(world_script_path, seed=seed)
        self._rng = np.random.default_rng(seed)
        self._start_wall_s = time.monotonic()

        # Latest ground-truth 3D positions from Gazebo
        self.agent_positions: Dict[str, np.ndarray] = {
            aid: np.zeros(3, dtype=np.float64) for aid in ALL_AGENTS
        }
        self.agent_orientations: Dict[str, np.ndarray] = {
            aid: np.array([0.0, 0.0, 0.0, 1.0], dtype=np.float64) for aid in ALL_AGENTS
        }

        # Publishers per agent
        self.gnss_pubs = {
            aid: self.create_publisher(PoseWithCovarianceStamped, f"/{aid}/gnss/fix_gated", 10)
            for aid in ALL_AGENTS
        }
        self.status_pubs = {
            aid: self.create_publisher(AgentStatus, f"/{aid}/coop_nav/status", 10)
            for aid in ALL_AGENTS
        }
        self.comms_rx_pubs = {
            aid: self.create_publisher(PeerStatePacket, f"/{aid}/comms/rx", 20)
            for aid in ALL_AGENTS
        }

        # Subscriptions
        self.create_subscription(TFMessage, "/sim/ground_truth/poses", self._on_gt_poses, 10)
        for aid in ALL_AGENTS:
            self.create_subscription(
                Odometry,
                f"/{aid}/odom",
                lambda msg, a=aid: self._on_odom(a, msg),
                10,
            )
        self.create_subscription(PeerStatePacket, "/comms/tx", self._on_comms_tx, 50)

        # Timers: 10 Hz GNSS & status evaluation, 100 Hz comms delivery queue
        self.create_timer(0.10, self._tick_gnss_and_status)
        self.create_timer(0.01, self._tick_comms_queue)

        self.get_logger().info(
            f"WorldScriptRunner started with script '{self.engine.name}' "
            f"(collab_vision={self.engine.collaborative_vision_enabled}, "
            f"ekf_src={self.engine.ardupilot_ekf_source_set})"
        )

    def _elapsed_s(self) -> float:
        return time.monotonic() - self._start_wall_s

    def _on_odom(self, agent_id: str, msg: Odometry) -> None:
        t = msg.pose.pose.position
        r = msg.pose.pose.orientation
        self.agent_positions[agent_id] = np.array([t.x, t.y, t.z], dtype=np.float64)
        self.agent_orientations[agent_id] = np.array([r.x, r.y, r.z, r.w], dtype=np.float64)

    def _on_gt_poses(self, msg: TFMessage) -> None:
        for tf in msg.transforms:
            child = tf.child_frame_id.split("::")[-1].strip("/")
            if child in self.agent_positions:
                t = tf.transform.translation
                r = tf.transform.rotation
                self.agent_positions[child] = np.array([t.x, t.y, t.z], dtype=np.float64)
                self.agent_orientations[child] = np.array([r.x, r.y, r.z, r.w], dtype=np.float64)

    def _on_comms_tx(self, msg: PeerStatePacket) -> None:
        t_now = self._elapsed_s()
        self.engine.comms.transmit(t_now, msg)

    def _tick_comms_queue(self) -> None:
        t_now = self._elapsed_s()
        ready_packets = self.engine.comms.pop_ready(t_now)
        for pkt in ready_packets:
            recipient = pkt.recipient_id.strip().lower()
            if recipient in ("*", "all", ""):
                for aid, pub in self.comms_rx_pubs.items():
                    if aid != pkt.sender_id.strip().lower():
                        pub.publish(pkt)
            elif recipient in self.comms_rx_pubs:
                self.comms_rx_pubs[recipient].publish(pkt)

    def _tick_gnss_and_status(self) -> None:
        t_now = self._elapsed_s()
        now_stamp = self.get_clock().now().to_msg()

        for aid in ALL_AGENTS:
            pos = self.agent_positions[aid]
            gnss_res = self.engine.evaluate_gnss(aid, t_now, pos)
            active_links = self.engine.get_active_links_for_observer(aid, t_now)

            # Publish AgentStatus
            st_msg = AgentStatus()
            st_msg.header.stamp = now_stamp
            st_msg.header.frame_id = "world"
            st_msg.agent_id = aid
            st_msg.agent_type = "phone" if aid.startswith("p") else "drone"
            st_msg.gnss_state = gnss_res.gnss_state
            st_msg.gnss_mode_source = gnss_res.mode_source
            st_msg.current_gnss_noise_std_m = float(gnss_res.noise_std_m)
            st_msg.enabled_camera_links = active_links
            st_msg.flight_phase = "ACTIVE"
            st_msg.armed = True
            self.status_pubs[aid].publish(st_msg)

            # If GNSS is ACTIVE or DEGRADED, publish gated GNSS pose with noise
            if gnss_res.gnss_state != GNSS_DENIED:
                sigma = max(1e-4, gnss_res.noise_std_m)
                noisy_pos = pos + self._rng.normal(0.0, sigma, size=3)
                quat = self.agent_orientations[aid]

                fix_msg = PoseWithCovarianceStamped()
                fix_msg.header.stamp = now_stamp
                fix_msg.header.frame_id = "world"
                fix_msg.pose.pose.position.x = float(noisy_pos[0])
                fix_msg.pose.pose.position.y = float(noisy_pos[1])
                fix_msg.pose.pose.position.z = float(noisy_pos[2])
                fix_msg.pose.pose.orientation.x = float(quat[0])
                fix_msg.pose.pose.orientation.y = float(quat[1])
                fix_msg.pose.pose.orientation.z = float(quat[2])
                fix_msg.pose.pose.orientation.w = float(quat[3])

                cov = np.zeros((6, 6), dtype=np.float64)
                cov[0, 0] = sigma * sigma
                cov[1, 1] = sigma * sigma
                cov[2, 2] = (1.5 * sigma) ** 2
                cov[3, 3] = 0.01
                cov[4, 4] = 0.01
                cov[5, 5] = 0.01
                fix_msg.pose.covariance = cov.flatten().tolist()
                self.gnss_pubs[aid].publish(fix_msg)


def main(args=None) -> None:
    rclpy.init(args=args)
    node = WorldScriptRunnerNode()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == "__main__":
    main()
