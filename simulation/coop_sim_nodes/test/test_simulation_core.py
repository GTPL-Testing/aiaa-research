"""
Comprehensive unit and integration tests for the Cooperative Navigation Simulator core engines:
  - WorldScriptEngine (constant, intermittent, timeline, spatial_zones GNSS denial, camera blackouts, comms queue)
  - MissionEngine (circular smartphone ring geometry, mobile phone repositioning, drone action sequences)
  - SyntheticVisionPipeline (120-deg PiCam3 Wide & smartphone frustums, LOS occlusion, bearing/range noise)
  - MetricsEvaluator (RMSE, XY/Z error, landing distance, ANEES, recovery time)
"""

from __future__ import annotations

import math
import os
import tempfile
import numpy as np

from coop_sim_nodes.core.math_utils import quat_to_matrix, yaw_to_quat
from coop_sim_nodes.core.metrics_evaluator import TimeStepSample, compute_agent_metrics
from coop_sim_nodes.core.mission_engine import MissionEngine
from coop_sim_nodes.core.vision_model import AgentPose6DoF, SyntheticVisionPipeline
from coop_sim_nodes.core.world_script_engine import (
    GNSS_ACTIVE,
    GNSS_DEGRADED,
    GNSS_DENIED,
    WorldScriptEngine,
)
from coop_sim_nodes.evaluate_trial import evaluate_csv_trial


BRINGUP_CONFIG_DIR = os.path.abspath(
    os.path.join(
        os.path.dirname(__file__),
        "..",
        "..",
        "coop_sim_bringup",
        "config",
    )
)


def test_all_world_scripts_load_and_evaluate() -> None:
    world_scripts_dir = os.path.join(BRINGUP_CONFIG_DIR, "world_scripts")
    expected_files = [
        "01_baseline_denied.yaml",
        "02_collab_constant_denied.yaml",
        "03_intermittent_gnss.yaml",
        "04_spatial_canyon_zone.yaml",
        "05_sensor_blackout.yaml",
        "06_comms_delay_and_drops.yaml",
    ]
    for fname in expected_files:
        fpath = os.path.join(world_scripts_dir, fname)
        assert os.path.exists(fpath), f"Missing world script: {fpath}"
        engine = WorldScriptEngine.from_yaml_file(fpath)
        assert engine.name != ""

    # Verify 01_baseline: all drones denied, vision disabled
    ws01 = WorldScriptEngine.from_yaml_file(
        os.path.join(world_scripts_dir, "01_baseline_denied.yaml")
    )
    assert not ws01.collaborative_vision_enabled
    for did in ["r1", "r2", "r3"]:
        assert ws01.evaluate_gnss(did, 10.0).gnss_state == GNSS_DENIED
    assert not ws01.is_camera_link_active("p1", "r1", 10.0)

    # Verify 02_collab_constant_denied: phones active, drones denied, vision links active
    ws02 = WorldScriptEngine.from_yaml_file(
        os.path.join(world_scripts_dir, "02_collab_constant_denied.yaml")
    )
    assert ws02.collaborative_vision_enabled
    assert ws02.evaluate_gnss("p1", 10.0).gnss_state == GNSS_ACTIVE
    assert ws02.evaluate_gnss("r1", 10.0).gnss_state == GNSS_DENIED
    assert ws02.evaluate_gnss("r3", 10.0).gnss_state == GNSS_DENIED
    assert ws02.is_camera_link_active("p1", "r1", 10.0)
    assert ws02.is_camera_link_active("r1", "r3", 10.0)
    assert ws02.is_camera_link_active("r2", "r3", 10.0)


def test_intermittent_and_spatial_gnss_modes() -> None:
    world_scripts_dir = os.path.join(BRINGUP_CONFIG_DIR, "world_scripts")

    # 03_intermittent_gnss: R1 pulses ON for 2.5s at offset 15s every 60s
    ws03 = WorldScriptEngine.from_yaml_file(
        os.path.join(world_scripts_dir, "03_intermittent_gnss.yaml")
    )
    assert ws03.evaluate_gnss("r1", 10.0).gnss_state == GNSS_DENIED
    assert ws03.evaluate_gnss("r1", 16.0).gnss_state == GNSS_ACTIVE
    assert ws03.evaluate_gnss("r1", 18.0).gnss_state == GNSS_DENIED
    assert ws03.evaluate_gnss("r1", 76.0).gnss_state == GNSS_ACTIVE
    # R3 stays denied even when R1/R2 pulse
    assert ws03.evaluate_gnss("r3", 16.0).gnss_state == GNSS_DENIED
    assert ws03.evaluate_gnss("r3", 46.0).gnss_state == GNSS_DENIED

    # 04_spatial_canyon_zone: inside central cylinder (r<=4.5m) is DENIED, fringe (4.5<r<=5.5m) is DEGRADED
    ws04 = WorldScriptEngine.from_yaml_file(
        os.path.join(world_scripts_dir, "04_spatial_canyon_zone.yaml")
    )
    res_center = ws04.evaluate_gnss("r1", 2.0, pos_xyz=np.array([0.0, 0.0, 2.0]))
    assert res_center.gnss_state == GNSS_DENIED
    assert "spatial_zone" in res_center.mode_source

    res_fringe = ws04.evaluate_gnss("r1", 2.0, pos_xyz=np.array([5.0, 0.0, 2.0]))
    assert res_fringe.gnss_state == GNSS_DEGRADED

    # Outside spatial zone at t=2.0s -> R1 timeline keyframe [0, 5s] is ENABLED
    res_outside_early = ws04.evaluate_gnss("r1", 2.0, pos_xyz=np.array([8.0, 0.0, 2.0]))
    assert res_outside_early.gnss_state == GNSS_ACTIVE
    assert res_outside_early.mode_source == "timeline"


def test_camera_blackout_and_comms_emulator() -> None:
    world_scripts_dir = os.path.join(BRINGUP_CONFIG_DIR, "world_scripts")
    ws05 = WorldScriptEngine.from_yaml_file(
        os.path.join(world_scripts_dir, "05_sensor_blackout.yaml")
    )
    # p1->r1 is disabled in [20.0, 35.0]
    assert ws05.is_camera_link_active("p1", "r1", 15.0)
    assert not ws05.is_camera_link_active("p1", "r1", 25.0)
    assert ws05.is_camera_link_active("p1", "r1", 40.0)
    # p3->r1 remains active throughout
    assert ws05.is_camera_link_active("p3", "r1", 25.0)

    # Comms delay and packet drop test on 06_comms_delay_and_drops
    ws06 = WorldScriptEngine.from_yaml_file(
        os.path.join(world_scripts_dir, "06_comms_delay_and_drops.yaml"), seed=123
    )
    for i in range(100):
        ws06.comms.transmit(0.0, f"pkt_{i}")

    # At t=0.0s, no packets should be delivered yet because mean delay is 120ms
    assert len(ws06.comms.pop_ready(0.0)) == 0
    # At t=1.0s, all non-dropped packets arrive; with 15% drop prob, roughly 75..95 packets arrive
    delivered = ws06.comms.pop_ready(1.0)
    assert 65 <= len(delivered) <= 98
    assert ws06.comms.total_dropped + len(delivered) == 100


def test_mission_scripts_ring_and_trajectories() -> None:
    mission_dir = os.path.join(BRINGUP_CONFIG_DIR, "mission_scripts")
    m01 = MissionEngine.from_yaml_file(
        os.path.join(mission_dir, "01_ring_static_up_down_left_right.yaml")
    )
    phone_targets = m01.get_phone_targets(0.0)
    assert len(phone_targets) == 6
    # p1 at theta=0 -> (6.0, 0.0), facing inward (pi)
    assert np.allclose(phone_targets["p1"].target_xy_m, [6.0, 0.0], atol=1e-4)
    assert math.isclose(abs(phone_targets["p1"].target_yaw_rad), math.pi, abs_tol=1e-4)

    # Verify drone R1 takeoff, maneuvers, and landing phases
    s_takeoff = m01.get_drone_setpoint("r1", 3.0)
    assert s_takeoff.flight_phase == "TAKEOFF"
    assert s_takeoff.armed

    s_end = m01.get_drone_setpoint("r1", 999.0)
    assert s_end.flight_phase == "LANDED"
    assert not s_end.armed
    assert np.allclose(s_end.target_xyz_m, m01.target_landing_pads["r1"], atol=1e-4)

    # Verify mobile phone repositioning in 02_mobile_phones_repositioning.yaml
    m02 = MissionEngine.from_yaml_file(
        os.path.join(mission_dir, "02_mobile_phones_repositioning.yaml")
    )
    p1_start = m02.get_phone_targets(0.0)["p1"]
    p1_mid = m02.get_phone_targets(27.0)["p1"]
    p1_end = m02.get_phone_targets(50.0)["p1"]
    assert np.allclose(p1_start.target_xy_m, [6.0, 0.0], atol=1e-3)
    assert p1_mid.vel_xy_m_s[0] > 0.15  # Moving +X
    assert np.allclose(p1_end.target_xy_m, [12.0, 0.0], atol=1e-3)


def test_synthetic_vision_frustum_and_occlusion() -> None:
    hw_path = os.path.join(BRINGUP_CONFIG_DIR, "hardware_specs.yaml")
    pipeline = SyntheticVisionPipeline.from_yaml_file(hw_path, seed=42)

    # Place P1 at (6, 0, 0.08) facing inward (yaw = pi) and R1 at (0, 0, 3.5)
    q_p1 = yaw_to_quat(math.pi)
    p1_pose = AgentPose6DoF(
        agent_id="p1",
        pos_w=np.array([6.0, 0.0, 0.08]),
        rot_w_b=quat_to_matrix(*q_p1),
    )
    r1_pose = AgentPose6DoF(
        agent_id="r1",
        pos_w=np.array([0.0, 0.0, 3.5]),
        rot_w_b=np.eye(3),
    )
    r3_pose = AgentPose6DoF(
        agent_id="r3",
        pos_w=np.array([2.5, 0.2, 3.3]),
        rot_w_b=np.eye(3),
    )
    agents = {"p1": p1_pose, "r1": r1_pose, "r3": r3_pose}

    det_p1_r1 = pipeline.check_and_generate_detection(0.0, p1_pose, r1_pose, agents)
    assert det_p1_r1 is not None
    assert math.isclose(float(np.linalg.norm(det_p1_r1.bearing_camera_frame)), 1.0, abs_tol=1e-6)
    assert det_p1_r1.bearing_camera_frame[2] > 0.5  # Forward in optical frame
    assert det_p1_r1.has_range and det_p1_r1.range_m > 5.0

    # R1 (at origin, facing +X with 120-deg PiCam3 Wide) observing R3 at (2.5, 0.2, 3.3)
    det_r1_r3 = pipeline.check_and_generate_detection(0.0, r1_pose, r3_pose, agents)
    assert det_r1_r3 is not None
    assert det_r1_r3.observer_id == "r1" and det_r1_r3.target_id == "r3"

    # Place R2 directly on the line segment between R1's camera and R3 -> should occlude R1->R3
    r2_blocker = AgentPose6DoF(
        agent_id="r2",
        pos_w=np.array([1.3, 0.1, 3.4]),
        rot_w_b=np.eye(3),
    )
    agents_occluded = {"p1": p1_pose, "r1": r1_pose, "r2": r2_blocker, "r3": r3_pose}
    det_blocked = pipeline.check_and_generate_detection(0.0, r1_pose, r3_pose, agents_occluded)
    assert det_blocked is None


def test_metrics_evaluator_and_csv_pipeline() -> None:
    samples = []
    for k in range(50):
        t = k * 0.5
        true_p = np.array([1.5, 0.0, 2.0 - min(2.0, t * 0.1)])
        # Simulate spike in error between t=5s and t=10s, recovering at t=12s after sensor restore at t=10s
        err_mag = 0.8 if 5.0 <= t < 12.0 else 0.10
        est_p = true_p + np.array([err_mag, -0.05, 0.08])
        cov = (0.15 ** 2) * np.eye(3)
        samples.append(TimeStepSample(timestamp_s=t, true_xyz_m=true_p, est_xyz_m=est_p, pos_cov_3x3=cov))

    metrics = compute_agent_metrics(
        agent_id="r3",
        samples=samples,
        target_landing_xyz=np.array([1.5, 0.0, 0.0]),
        landing_pad_radius_m=0.35,
        sensor_restoration_times_s=[10.0],
        recovery_error_threshold_m=0.25,
    )
    assert metrics.num_samples == 50
    assert metrics.rmse_3d_m > 0.0
    assert metrics.landed_within_pad is True
    assert metrics.mean_recovery_time_s is not None
    assert math.isclose(metrics.mean_recovery_time_s, 2.0, abs_tol=1e-4)

    # Test CSV round-trip
    with tempfile.TemporaryDirectory() as tmpdir:
        csv_file = os.path.join(tmpdir, "trial.csv")
        with open(csv_file, "w", encoding="utf-8") as f:
            f.write(
                "timestamp_s,agent_id,true_x,true_y,true_z,est_x,est_y,est_z,"
                "cov_xx,cov_xy,cov_xz,cov_yx,cov_yy,cov_yz,cov_zx,cov_zy,cov_zz,gnss_state,active_cam_links\n"
            )
            f.write("0.0,r3,1.5,0.0,0.0,1.55,-0.02,0.04,0.04,0,0,0,0.04,0,0,0,0.04,0,2\n")
        out = evaluate_csv_trial(csv_file)
        assert "r3" in out
        assert out["r3"]["landed_within_pad"] is True


if __name__ == "__main__":
    tests = [
        test_all_world_scripts_load_and_evaluate,
        test_intermittent_and_spatial_gnss_modes,
        test_camera_blackout_and_comms_emulator,
        test_mission_scripts_ring_and_trajectories,
        test_synthetic_vision_frustum_and_occlusion,
        test_metrics_evaluator_and_csv_pipeline,
    ]
    for fn in tests:
        fn()
        print(f"[PASS] {fn.__name__}")
    print(f"\nAll {len(tests)} simulation core test suites passed successfully.")

