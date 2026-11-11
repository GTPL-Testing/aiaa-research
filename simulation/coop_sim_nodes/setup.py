from setuptools import find_packages, setup

package_name = "coop_sim_nodes"

setup(
    name=package_name,
    version="0.1.0",
    packages=find_packages(exclude=["test"]),
    data_files=[
        ("share/ament_index/resource_index/packages", ["resource/" + package_name]),
        ("share/" + package_name, ["package.xml"]),
    ],
    install_requires=["setuptools", "numpy", "PyYAML"],
    zip_safe=True,
    maintainer="Cooperative Navigation Research Team",
    maintainer_email="research@coopnav.org",
    description="ROS 2 nodes and simulation engines for Cooperative Navigation research in Gazebo.",
    license="MIT",
    tests_require=["pytest"],
    entry_points={
        "console_scripts": [
            "world_script_runner = coop_sim_nodes.world_script_runner:main",
            "synthetic_vision_node = coop_sim_nodes.synthetic_vision_node:main",
            "mission_sequencer_node = coop_sim_nodes.mission_sequencer_node:main",
            "phone_mover_node = coop_sim_nodes.phone_mover_node:main",
            "ground_truth_logger = coop_sim_nodes.ground_truth_logger:main",
            "evaluate_trial = coop_sim_nodes.evaluate_trial:main",
        ],
    },
)
