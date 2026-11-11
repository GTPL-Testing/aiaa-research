# Synthetic Visual Measurement from an observer camera (Phone P1..P6 or Drone R1..R2)
# observing a target drone (R1, R2, or R3).

std_msgs/Header header

# Identifier of the observing device (e.g., "p1", "p2", "r1", "r2")
string observer_id

# Identifier of the observed target drone (e.g., "r1", "r2", "r3")
string target_id

# Unit bearing vector [bx, by, bz] in the observer's camera optical frame
# (+Z forward along optical axis, +X right in image, +Y down in image)
geometry_msgs/Vector3 bearing_camera_frame

# Normalized image-plane coordinates [u_norm, v_norm] = [bx/bz, by/bz]
float64[2] uv_normalized

# Whether an apparent-size / range measurement is available
bool has_range

# Estimated Euclidean range [m] from camera optical center to target center
float64 range_m

# 3x3 covariance matrix (row-major) for bearing_camera_frame
float64[9] bearing_cov

# Variance [m^2] of range_m (valid if has_range is true)
float64 range_var

# Extrinsic transform from observer body frame (base_link) to camera_optical_link
geometry_msgs/Transform body_to_camera_extrinsics

# True if observer is a calibrated ground/mobile anchor broadcasting its own pose estimate
bool observer_pose_known
geometry_msgs/PoseWithCovariance observer_pose_world
