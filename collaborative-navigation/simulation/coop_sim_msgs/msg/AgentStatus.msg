# Published by world_script_runner and mission_sequencer to report the ground-truth
# environmental & fault conditions currently applied to an agent.

std_msgs/Header header

string agent_id
string agent_type  # "drone" or "phone"

uint8 GNSS_DENIED=0
uint8 GNSS_ACTIVE=1
uint8 GNSS_DEGRADED=2

# Current GNSS availability state enforced by the active World Script
uint8 gnss_state

# Active world script rule governing this agent ("constant", "intermittent", "timeline", "spatial_zone")
string gnss_mode_source

# Standard deviation [m] of GNSS position noise currently injected (if ACTIVE or DEGRADED)
float64 current_gnss_noise_std_m

# List of target agent IDs whose camera links from this observer are currently enabled (not blacked out)
string[] enabled_camera_links

# Current mission phase ("IDLE", "TAKEOFF", "MISSION_SEQUENCE", "EXTERNAL_CONTROL", "LANDING", "LANDED")
string flight_phase
bool armed
