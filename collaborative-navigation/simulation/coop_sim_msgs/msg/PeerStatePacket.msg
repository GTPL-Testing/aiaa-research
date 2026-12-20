# Inter-agent communication packet routed through the simulator's Comms Channel Emulator
# (which applies configurable latency, jitter, and packet drop probability).
# Used by application/ nodes for EKF cross-covariance updates, Covariance Intersection,
# or Distributed Factor Graph Optimization (DFGO) message passing.

std_msgs/Header header

# Sending agent ID (e.g., "p1", "r1", "r2", "r3")
string sender_id

# Target recipient ID ("*" for broadcast, or specific agent ID such as "r3")
string recipient_id

# Monotonically increasing sequence number per sender
uint64 sequence_num

# Original transmission timestamp [s] in simulation clock before network delay
float64 source_stamp_sec

# Algorithm-defined message type (e.g., "STATE_COV", "FACTOR_MARGINAL", "CI_PROPOSAL")
string packet_type

# Estimated 6-DoF pose and 6x6 covariance of the subject agent
string subject_agent_id
geometry_msgs/PoseWithCovariance pose_cov
geometry_msgs/TwistWithCovariance twist_cov

# Optional lineage / provenance identifiers for rumor-propagation / data-incest mitigation
string[] lineage_ids

# Flexible numeric payload for factor graph information matrices or custom estimator terms
float64[] custom_payload
