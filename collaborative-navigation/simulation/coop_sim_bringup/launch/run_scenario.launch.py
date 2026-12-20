"""
Launches a Cooperative Navigation experiment trial by pairing:
  - a declarative World Script (config/world_scripts/*.yaml) for GNSS denial, sensor blackouts, and comms emulation
  - a declarative Mission Script (config/mission_scripts/*.yaml) for phone ring layout/movement and drone flight maneuvers
"""

import os
from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument
from launch.substitutions import LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import Node


def generate_launch_description():
    pkg_share = get_package_share_directory("coop_sim_bringup")
    hw_specs_path = os.path.join(pkg_share, "config", "hardware_specs.yaml")

    world_script_arg = DeclareLaunchArgument(
        "world_script",
        default_value="02_collab_constant_denied.yaml",
        description="Filename in config/world_scripts/ defining GNSS denial & fault rules",
    )
    mission_script_arg = DeclareLaunchArgument(
        "mission_script",
        default_value="01_ring_static_up_down_left_right.yaml",
        description="Filename in config/mission_scripts/ defining phone & drone trajectories",
    )
    log_dir_arg = DeclareLaunchArgument(
        "log_dir",
        default_value="sim_trial_logs",
        description="Output directory for ground-truth vs estimate CSV logs and evaluation metrics",
    )
    random_seed_arg = DeclareLaunchArgument(
        "random_seed",
        default_value="42",
        description="Deterministic RNG seed for synthetic vision noise and packet drops",
    )

    world_script_path = PathJoinSubstitution(
        [pkg_share, "config", "world_scripts", LaunchConfiguration("world_script")]
    )
    mission_script_path = PathJoinSubstitution(
        [pkg_share, "config", "mission_scripts", LaunchConfiguration("mission_script")]
    )

    # 1. World Script Runner (GNSS Denial Modes, Camera Blackouts, Comms Delay/Drop Queue)
    world_runner_node = Node(
        package="coop_sim_nodes",
        executable="world_script_runner",
        name="world_script_runner",
        parameters=[
            {
                "world_script_path": world_script_path,
                "hardware_specs_path": hw_specs_path,
                "random_seed": LaunchConfiguration("random_seed"),
            }
        ],
        output="screen",
    )

    # 2. Synthetic Vision Node (30 Hz Frustum, LOS Occlusion, Bearing/Range Noise)
    synthetic_vision_node = Node(
        package="coop_sim_nodes",
        executable="synthetic_vision_node",
        name="synthetic_vision_node",
        parameters=[
            {
                "world_script_path": world_script_path,
                "mission_script_path": mission_script_path,
                "hardware_specs_path": hw_specs_path,
                "random_seed": LaunchConfiguration("random_seed"),
            }
        ],
        output="screen",
    )

    # 3. Mission Sequencer Node (Drone Takeoff, Up/Down/Left/Right Primitives, External Mode, Landing)
    mission_sequencer_node = Node(
        package="coop_sim_nodes",
        executable="mission_sequencer_node",
        name="mission_sequencer_node",
        parameters=[
            {
                "mission_script_path": mission_script_path,
                "world_script_path": world_script_path,
            }
        ],
        output="screen",
    )

    # 4. Phone Mover Node (Circular Ring Setup + Dynamic Ground Repositioning)
    phone_mover_node = Node(
        package="coop_sim_nodes",
        executable="phone_mover_node",
        name="phone_mover_node",
        parameters=[
            {
                "mission_script_path": mission_script_path,
                "hardware_specs_path": hw_specs_path,
            }
        ],
        output="screen",
    )

    # 5. Ground-Truth Logger (Records True Poses vs application/ Estimated Poses & Covariances)
    gt_logger_node = Node(
        package="coop_sim_nodes",
        executable="ground_truth_logger",
        name="ground_truth_logger",
        parameters=[
            {
                "mission_script_path": mission_script_path,
                "world_script_path": world_script_path,
                "log_dir": LaunchConfiguration("log_dir"),
            }
        ],
        output="screen",
    )

    return LaunchDescription(
        [
            world_script_arg,
            mission_script_arg,
            log_dir_arg,
            random_seed_arg,
            world_runner_node,
            synthetic_vision_node,
            mission_sequencer_node,
            phone_mover_node,
            gt_logger_node,
        ]
    )
