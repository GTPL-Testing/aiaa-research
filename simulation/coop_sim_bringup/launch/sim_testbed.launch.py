"""
Launches the Gazebo Cooperative Navigation Arena, ros_gz_bridge, and 3x ArduCopter SITL
instances (R1: -I0, R2: -I1, R3: -I2) with the F450 + MicoAir743 V2 parameter profile.
"""

import os
from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, ExecuteProcess, SetEnvironmentVariable
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node


def generate_launch_description():
    pkg_share = get_package_share_directory("coop_sim_bringup")
    world_path = os.path.join(pkg_share, "worlds", "coop_nav_arena.sdf")
    models_path = os.path.join(pkg_share, "models")
    bridge_cfg = os.path.join(pkg_share, "config", "ros_gz_bridge.yaml")
    base_parm = os.path.join(pkg_share, "config", "ardupilot", "f450_micoair743_base.parm")

    headless_arg = DeclareLaunchArgument(
        "headless",
        default_value="false",
        description="Run Gazebo server headless (-s) without GUI",
    )
    launch_sitl_arg = DeclareLaunchArgument(
        "launch_sitl",
        default_value="true",
        description="Automatically spawn 3 ArduCopter SITL instances (I0, I1, I2)",
    )
    arducopter_bin_arg = DeclareLaunchArgument(
        "arducopter_bin",
        default_value="arducopter",
        description="Path or binary name for ArduCopter SITL executable",
    )

    gz_resource_env = SetEnvironmentVariable(
        name="GZ_SIM_RESOURCE_PATH",
        value=models_path,
    )

    # Gazebo Simulator
    gz_sim = ExecuteProcess(
        cmd=["gz", "sim", "-r", world_path],
        output="screen",
    )

    # ROS 2 <-> Gazebo Bridge
    ros_gz_bridge = Node(
        package="ros_gz_bridge",
        executable="parameter_bridge",
        name="coop_sim_ros_gz_bridge",
        parameters=[{"config_file": bridge_cfg}],
        output="screen",
    )

    # 3x ArduCopter SITL instances (R1: I0, R2: I1, R3: I2)
    sitl_processes = []
    for idx, drone_name in enumerate(["r1", "r2", "r3"]):
        instance_parm = os.path.join(pkg_share, "config", "ardupilot", f"{drone_name}.parm")
        sitl_proc = ExecuteProcess(
            condition=IfCondition(LaunchConfiguration("launch_sitl")),
            cmd=[
                LaunchConfiguration("arducopter_bin"),
                "-S",
                "--model",
                "JSON",
                f"-I{idx}",
                "--defaults",
                f"{base_parm},{instance_parm}",
            ],
            output="screen",
        )
        sitl_processes.append(sitl_proc)

    return LaunchDescription(
        [
            headless_arg,
            launch_sitl_arg,
            arducopter_bin_arg,
            gz_resource_env,
            gz_sim,
            ros_gz_bridge,
            *sitl_processes,
        ]
    )
