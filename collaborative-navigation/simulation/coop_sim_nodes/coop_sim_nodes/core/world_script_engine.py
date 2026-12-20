"""
World Script Engine for the Cooperative Navigation Simulator.

Evaluates time-varying and space-varying environmental conditions defined in
`config/world_scripts/*.yaml`:
  1. Per-agent GNSS availability (`constant`, `intermittent`, `timeline`, and 3D `spatial_zones`)
  2. Scheduled camera sensor link blackouts (`camera_fault_schedule`)
  3. Communication channel emulation (packet delay, jitter, drop probability, out-of-order queue)
"""

from __future__ import annotations

from dataclasses import dataclass, field
import math
from typing import Any, Dict, List, Optional, Tuple
import numpy as np

from coop_sim_nodes.core.yaml_loader import load_yaml_file


GNSS_DENIED = 0
GNSS_ACTIVE = 1
GNSS_DEGRADED = 2

STATE_STR_TO_CODE = {
    "denied": GNSS_DENIED,
    "enabled": GNSS_ACTIVE,
    "active": GNSS_ACTIVE,
    "degraded": GNSS_DEGRADED,
}

CODE_TO_STATE_STR = {
    GNSS_DENIED: "DENIED",
    GNSS_ACTIVE: "ACTIVE",
    GNSS_DEGRADED: "DEGRADED",
}


@dataclass
class GNSSStatusResult:
    agent_id: str
    gnss_state: int  # GNSS_DENIED (0), GNSS_ACTIVE (1), GNSS_DEGRADED (2)
    mode_source: str  # "constant", "intermittent", "timeline", "spatial_zone:<name>"
    noise_std_m: float


@dataclass
class QueuedPacket:
    release_time_s: float
    sequence_id: int
    payload: Any


class CommsChannelEmulator:
    """
    Simulates a wireless communication channel with configurable latency, Gaussian jitter,
    packet drop probability, and optional out-of-order delivery.
    """

    def __init__(
        self,
        mean_delay_ms: float = 0.0,
        jitter_std_ms: float = 0.0,
        packet_drop_prob: float = 0.0,
        allow_out_of_order: bool = True,
        seed: int = 42,
    ) -> None:
        self.mean_delay_s = max(0.0, float(mean_delay_ms) / 1000.0)
        self.jitter_std_s = max(0.0, float(jitter_std_ms) / 1000.0)
        self.packet_drop_prob = float(np.clip(packet_drop_prob, 0.0, 1.0))
        self.allow_out_of_order = bool(allow_out_of_order)
        self._rng = np.random.default_rng(seed)
        self._queue: List[QueuedPacket] = []
        self._seq_counter: int = 0
        self._last_release_time_s: float = 0.0
        self.total_submitted: int = 0
        self.total_dropped: int = 0
        self.total_delivered: int = 0

    def transmit(self, current_time_s: float, payload: Any) -> bool:
        """
        Attempt to transmit a packet at `current_time_s`.
        Returns False if the packet was dropped, True if queued for delivery.
        """
        self.total_submitted += 1
        if self.packet_drop_prob > 0.0 and self._rng.random() < self.packet_drop_prob:
            self.total_dropped += 1
            return False

        delay_s = self.mean_delay_s
        if self.jitter_std_s > 0.0:
            delay_s += float(self._rng.normal(0.0, self.jitter_std_s))
        delay_s = max(0.0, delay_s)

        release_time = float(current_time_s) + delay_s
        if not self.allow_out_of_order:
            release_time = max(release_time, self._last_release_time_s)
        self._last_release_time_s = release_time

        self._seq_counter += 1
        self._queue.append(
            QueuedPacket(
                release_time_s=release_time,
                sequence_id=self._seq_counter,
                payload=payload,
            )
        )
        return True

    def pop_ready(self, current_time_s: float) -> List[Any]:
        """Return all packets whose release timestamp is <= current_time_s."""
        ready: List[QueuedPacket] = []
        remaining: List[QueuedPacket] = []
        for pkt in self._queue:
            if pkt.release_time_s <= current_time_s + 1e-9:
                ready.append(pkt)
            else:
                remaining.append(pkt)
        self._queue = remaining
        ready.sort(key=lambda p: (p.release_time_s, p.sequence_id))
        self.total_delivered += len(ready)
        return [p.payload for p in ready]


class WorldScriptEngine:
    """
    Evaluates a declarative World Script (`config/world_scripts/*.yaml`).
    """

    def __init__(self, config_dict: Dict[str, Any], seed: int = 42) -> None:
        self.config = config_dict
        self.name: str = config_dict.get("world_script_name", "unnamed_world_script")
        self.collaborative_vision_enabled: bool = bool(
            config_dict.get("collaborative_vision_enabled", True)
        )
        self.ardupilot_ekf_source_set: int = int(
            config_dict.get("ardupilot_ekf_source_set", 1)
        )

        # Configured visual topology links [(observer, target), ...]
        self.visual_links: List[Tuple[str, str]] = [
            (str(item["observer"]), str(item["target"]))
            for item in config_dict.get("visual_links", [])
        ]

        # GNSS policies
        gnss_cfg = config_dict.get("gnss_policy", {})
        self.spatial_zones: List[Dict[str, Any]] = gnss_cfg.get("spatial_zones", [])
        self.agent_gnss_rules: Dict[str, Dict[str, Any]] = gnss_cfg.get("agents", {})

        # Camera fault blackout schedule: {"p1->r1": [(20.0, 35.0), ...]}
        self.camera_blackouts: Dict[str, List[Tuple[float, float]]] = {}
        for entry in config_dict.get("camera_fault_schedule", []):
            link_key = str(entry["link"]).strip().lower()
            windows = [(float(w[0]), float(w[1])) for w in entry.get("disable_windows_s", [])]
            self.camera_blackouts[link_key] = windows

        # Comms emulator
        comms_cfg = config_dict.get("comms_profile", {})
        self.comms = CommsChannelEmulator(
            mean_delay_ms=comms_cfg.get("mean_delay_ms", 0.0),
            jitter_std_ms=comms_cfg.get("jitter_std_ms", 0.0),
            packet_drop_prob=comms_cfg.get("packet_drop_prob", 0.0),
            allow_out_of_order=comms_cfg.get("allow_out_of_order", True),
            seed=seed,
        )

    @classmethod
    def from_yaml_file(cls, path: str, seed: int = 42) -> "WorldScriptEngine":
        data = load_yaml_file(path)
        return cls(data, seed=seed)

    @staticmethod
    def _point_in_spatial_zone(pos_xyz: np.ndarray, zone: Dict[str, Any]) -> bool:
        shape = str(zone.get("shape", "box")).lower()
        center = np.asarray(zone.get("center_xyz_m", [0.0, 0.0, 0.0]), dtype=np.float64)
        rel = pos_xyz - center

        if shape == "cylinder":
            radius = float(zone.get("radius_m", 1.0))
            height = float(zone.get("height_m", 10.0))
            horiz_dist = math.hypot(float(rel[0]), float(rel[1]))
            return horiz_dist <= radius and abs(float(rel[2])) <= 0.5 * height
        elif shape == "box":
            half_extents = 0.5 * np.asarray(
                zone.get("size_xyz_m", [2.0, 2.0, 2.0]), dtype=np.float64
            )
            return bool(np.all(np.abs(rel) <= half_extents))
        elif shape == "sphere":
            radius = float(zone.get("radius_m", 1.0))
            return float(np.linalg.norm(rel)) <= radius
        return False

    def evaluate_gnss(
        self,
        agent_id: str,
        time_s: float,
        pos_xyz: Optional[np.ndarray] = None,
        default_noise_std_m: float = 0.60,
    ) -> GNSSStatusResult:
        """
        Evaluate GNSS availability for `agent_id` at `time_s` and 3D world position `pos_xyz`.
        Spatial denial zones are checked first; if the agent is not inside an overriding zone,
        its per-agent rule (`constant`, `intermittent`, or `timeline`) is evaluated.
        """
        # 1. Check 3D spatial zones (in order of definition)
        if pos_xyz is not None and len(self.spatial_zones) > 0:
            p = np.asarray(pos_xyz, dtype=np.float64)
            for zone in self.spatial_zones:
                if self._point_in_spatial_zone(p, zone):
                    z_state_str = str(zone.get("state", "denied")).lower()
                    z_code = STATE_STR_TO_CODE.get(z_state_str, GNSS_DENIED)
                    z_noise = (
                        0.0
                        if z_code == GNSS_DENIED
                        else float(zone.get("noise_std_m", default_noise_std_m))
                    )
                    z_name = str(zone.get("name", "zone"))
                    return GNSSStatusResult(
                        agent_id=agent_id,
                        gnss_state=z_code,
                        mode_source=f"spatial_zone:{z_name}",
                        noise_std_m=z_noise,
                    )

        # 2. Check per-agent rule
        rule = self.agent_gnss_rules.get(agent_id, {"mode": "constant", "state": "denied"})
        mode = str(rule.get("mode", "constant")).lower()

        if mode == "constant":
            state_str = str(rule.get("state", "denied")).lower()
            code = STATE_STR_TO_CODE.get(state_str, GNSS_DENIED)
            noise = (
                0.0
                if code == GNSS_DENIED
                else float(rule.get("noise_std_m", default_noise_std_m))
            )
            return GNSSStatusResult(
                agent_id=agent_id,
                gnss_state=code,
                mode_source="constant",
                noise_std_m=noise,
            )

        if mode == "intermittent":
            period_s = max(1e-3, float(rule.get("period_s", 60.0)))
            pulse_s = max(0.0, float(rule.get("pulse_duration_s", 2.5)))
            offset_s = float(rule.get("phase_offset_s", 0.0))
            rel_t = time_s - offset_s
            in_pulse = False
            if rel_t >= 0.0:
                phase = rel_t % period_s
                in_pulse = phase < pulse_s

            if in_pulse:
                noise = float(rule.get("pulse_noise_std_m", default_noise_std_m))
                return GNSSStatusResult(
                    agent_id=agent_id,
                    gnss_state=GNSS_ACTIVE,
                    mode_source="intermittent",
                    noise_std_m=noise,
                )
            default_str = str(rule.get("default_state", "denied")).lower()
            code = STATE_STR_TO_CODE.get(default_str, GNSS_DENIED)
            noise = (
                0.0
                if code == GNSS_DENIED
                else float(rule.get("noise_std_m", default_noise_std_m))
            )
            return GNSSStatusResult(
                agent_id=agent_id,
                gnss_state=code,
                mode_source="intermittent",
                noise_std_m=noise,
            )

        if mode == "timeline":
            for kf in rule.get("keyframes", []):
                start_s = float(kf.get("start_s", 0.0))
                end_s = float(kf.get("end_s", 0.0))
                if start_s <= time_s <= end_s:
                    st_str = str(kf.get("state", "denied")).lower()
                    code = STATE_STR_TO_CODE.get(st_str, GNSS_DENIED)
                    noise = (
                        0.0
                        if code == GNSS_DENIED
                        else float(kf.get("noise_std_m", default_noise_std_m))
                    )
                    return GNSSStatusResult(
                        agent_id=agent_id,
                        gnss_state=code,
                        mode_source="timeline",
                        noise_std_m=noise,
                    )
            default_str = str(rule.get("default_state", "denied")).lower()
            code = STATE_STR_TO_CODE.get(default_str, GNSS_DENIED)
            return GNSSStatusResult(
                agent_id=agent_id,
                gnss_state=code,
                mode_source="timeline",
                noise_std_m=0.0 if code == GNSS_DENIED else default_noise_std_m,
            )

        return GNSSStatusResult(
            agent_id=agent_id,
            gnss_state=GNSS_DENIED,
            mode_source="unknown",
            noise_std_m=0.0,
        )

    def is_camera_link_active(self, observer_id: str, target_id: str, time_s: float) -> bool:
        """
        Return True if the visual observation link `observer_id -> target_id` is enabled
        at `time_s` (not globally disabled and not in a scheduled sensor blackout window).
        """
        if not self.collaborative_vision_enabled:
            return False

        if (observer_id, target_id) not in self.visual_links:
            return False

        link_key = f"{observer_id}->{target_id}".lower()
        for start_s, end_s in self.camera_blackouts.get(link_key, []):
            if start_s <= time_s <= end_s:
                return False
        return True

    def get_active_links_for_observer(self, observer_id: str, time_s: float) -> List[str]:
        """Return list of target agent IDs currently enabled for `observer_id` at `time_s`."""
        if not self.collaborative_vision_enabled:
            return []
        targets = []
        for obs, tgt in self.visual_links:
            if obs == observer_id and self.is_camera_link_active(obs, tgt, time_s):
                targets.append(tgt)
        return targets
