# Cooperative Navigation Gazebo Simulator (`simulation/`)

This directory contains the **ROS 2 + Gazebo + ArduPilot SITL** simulation testbed for evaluating cooperative localization, navigation chaining, and factor-graph algorithms developed in [`../application/`](../application/).

> **Strict Architectural Boundary**
> `simulation/` provides only the physical environment, multi-drone ArduCopter SITL integration, hardware-matched sensor models (F450 + MicoAir743 V2 + MTF-02P + Raspberry Pi Camera Module 3 Wide), synthetic camera frustum/bearing measurements, declarative **World Scripts** & **Mission Scripts**, and ground-truth evaluation logging. All cooperative state estimation and optimal positioning algorithms belong in [`../application/`](../application/).

---

## 1. Package Overview

| Package | Description |
| :--- | :--- |
| [`coop_sim_msgs/`](coop_sim_msgs/) | Custom ROS 2 messages shared between `simulation/` and `application/`: [`VisualDetection.msg`](coop_sim_msgs/msg/VisualDetection.msg), [`PeerStatePacket.msg`](coop_sim_msgs/msg/PeerStatePacket.msg), and [`AgentStatus.msg`](coop_sim_msgs/msg/AgentStatus.msg). |
| [`coop_sim_bringup/`](coop_sim_bringup/) | Gazebo world ([`coop_nav_arena.sdf`](coop_sim_bringup/worlds/coop_nav_arena.sdf)), SDF models ([`f450_coop_drone`](coop_sim_bringup/models/f450_coop_drone/model.sdf), [`mobile_phone_agent`](coop_sim_bringup/models/mobile_phone_agent/model.sdf), [`landing_target`](coop_sim_bringup/models/landing_target/model.sdf)), ArduPilot SITL parameter files, **World Scripts**, **Mission Scripts**, and launch files. |
| [`coop_sim_nodes/`](coop_sim_nodes/) | ROS 2 nodes and core simulation engines for executing World Scripts, Mission Scripts, 30 Hz synthetic camera frustum/bearing generation, mobile smartphone ring control, and trial evaluation. |

---

## 2. Scene & Hardware Configuration

- **3 Aerial Drones (`r1`, `r2`, `r3`)**:
  - Modeled from the physical BOM in [`config/hardware_specs.yaml`](coop_sim_bringup/config/hardware_specs.yaml): DJI F450 frame (`1.35 kg`, `450 mm` diagonal wheelbase), 2212 920KV motors, 9450 propellers, 3S 5200mAh LiPo, MicoAir743 V2 flight controller, HGLRC M100-5883 GNSS/compass, and MicoAir MTF-02P downward optical flow + 6m ToF rangefinder.
  - `r1` and `r2` carry the **Raspberry Pi Camera Module 3 Wide** (`120°` diagonal FOV / `102° H x 67° V`) to visually track `r3`.
- **6 Mobile Smartphones / Ground Camera Units (`p1`..`p6`)**:
  - Arranged initially in a circular ring of radius $r = 6.0\text{ m}$ at angles $\theta_i = i \cdot \frac{2\pi}{6}$, facing inward and pitched upward $40^\circ$.
  - `p1, p2, p3` visually track `r1`; `p4, p5, p6` visually track `r2`.
  - Driven via planar velocity commands (`/pX/cmd_vel`) so phones can dynamically reposition along the ground as drones relocate.

---

## 3. Mixing & Matching World Scripts and Mission Scripts

### World Scripts ([`coop_sim_bringup/config/world_scripts/`](coop_sim_bringup/config/world_scripts/))
Control GNSS denial (`constant`, `intermittent` periodic bursts, `timeline` keyframes, or 3D `spatial_zones`), scheduled camera link blackouts, and Wi-Fi communication delays/packet drops:
- [`01_baseline_denied.yaml`](coop_sim_bringup/config/world_scripts/01_baseline_denied.yaml) — Constant GNSS denial on `r1..r3`, all collaborative cameras disabled (onboard IMU + MTF-02P dead-reckoning only).
- [`02_collab_constant_denied.yaml`](coop_sim_bringup/config/world_scripts/02_collab_constant_denied.yaml) — Constant GNSS denial on `r1..r3`, full visual chaining (`P1..3 -> R1`, `P4..6 -> R2`, `R1,R2 -> R3`).
- [`03_intermittent_gnss.yaml`](coop_sim_bringup/config/world_scripts/03_intermittent_gnss.yaml) — `r1` and `r2` receive 2.5-second GNSS bursts every 60 seconds; `r3` stays permanently GNSS-denied.
- [`04_spatial_canyon_zone.yaml`](coop_sim_bringup/config/world_scripts/04_spatial_canyon_zone.yaml) — 3D spatial GNSS denial zones + timeline keyframes.
- [`05_sensor_blackout.yaml`](coop_sim_bringup/config/world_scripts/05_sensor_blackout.yaml) — Temporary mid-flight camera dropouts (`p1->r1`, `p2->r1`, `r1->r3`) and restoration to measure recovery time.
- [`06_comms_delay_and_drops.yaml`](coop_sim_bringup/config/world_scripts/06_comms_delay_and_drops.yaml) — 120 ms mean latency, 35 ms jitter, and 15% packet drop probability.

### Mission Scripts ([`coop_sim_bringup/config/mission_scripts/`](coop_sim_bringup/config/mission_scripts/))
Control phone ring formations/movements and drone flight trajectories:
- [`01_ring_static_up_down_left_right.yaml`](coop_sim_bringup/config/mission_scripts/01_ring_static_up_down_left_right.yaml) — Static 6m smartphone ring; drones take off, perform `up`, `down`, `left`, `right` maneuvers, and land on target pads.
- [`02_mobile_phones_repositioning.yaml`](coop_sim_bringup/config/mission_scripts/02_mobile_phones_repositioning.yaml) — Smartphones actively translate +6m across the arena to maintain visual coverage as the drone swarm relocates.
- [`03_external_optimal_positioning.yaml`](coop_sim_bringup/config/mission_scripts/03_external_optimal_positioning.yaml) — Places `r1`, `r2`, and `p1..p6` into external setpoint mode (`/<ns>/coop_nav/cmd_pose`) after takeoff so `application/` can actively optimize formation geometry (GDOP / Fisher Information) around `r3`.

---

## 4. Building & Running

### Build the ROS 2 Workspace
```bash
cd simulation
colcon build --symlink-install
source install/setup.bash
```

### Launch Gazebo + 3x ArduCopter SITL + ROS-Gazebo Bridge
```bash
ros2 launch coop_sim_bringup sim_testbed.launch.py
```

### Run an Experiment Scenario (Any World Script + Any Mission Script)
```bash
ros2 launch coop_sim_bringup run_scenario.launch.py \
  world_script:=03_intermittent_gnss.yaml \
  mission_script:=01_ring_static_up_down_left_right.yaml
```

### Evaluate Recorded Trial Metrics
```bash
ros2 run coop_sim_nodes evaluate_trial sim_trial_logs/<trial_name>.csv
```

### Run Core Unit Tests (Pure Python / No Gazebo GUI Required)
```bash
pytest coop_sim_nodes/test/test_simulation_core.py
```
